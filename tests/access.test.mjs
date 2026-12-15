import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { readFile } from "node:fs/promises";
import pg from "pg";

// PostgreSQL jetable, hors Supabase. Ne jamais utiliser un compte de production.
if (!process.env.TEST_DATABASE_URL)
  throw Error("Définir TEST_DATABASE_URL (base Postgres vide evenements_test)");
const pool = new pg.Pool({ connectionString: process.env.TEST_DATABASE_URL });
const owner = randomUUID();
const outsider = randomUUID();
const migration = new URL(
  "../supabase/migrations/20260101000000_socle.sql",
  import.meta.url,
);
const row = async (q, args) => (await pool.query(q, args)).rows[0];
before(async () => {
  assert.equal(
    (await row("select current_database() as db")).db,
    "evenements_test",
  );
  await pool.query(`
    create role anon;
    create role authenticated;
    create schema auth;
    create table auth.users(id uuid primary key);
    create function auth.uid() returns uuid language sql stable as $$
      select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
    $$;
    grant usage on schema auth to authenticated;
    insert into auth.users values ('${owner}'), ('${outsider}');
  `);
  await pool.query(await readFile(migration, "utf8"));
});
after(() => pool.end());

async function as(role, sql, args = [], user = owner) {
  const c = await pool.connect();
  try {
    await c.query("begin");
    await c.query("set local role " + role);
    if (role === "authenticated")
      await c.query("select set_config('request.jwt.claim.sub',$1,true)", [
        user,
      ]);
    const result = await c.query(sql, args);
    await c.query("commit");
    return result.rows;
  } catch (e) {
    await c.query("rollback");
    throw e;
  } finally {
    c.release();
  }
}
const event = () =>
  row(
    `insert into events(owner_id,name,venue,starts_at,ends_at,published,registration_open,capacity)
  values($1,'Nuit Bleue','Paris',now()+interval '1 day',now()+interval '2 days',true,true,1) returning *`,
    [owner],
  );
async function request(e, phone = "+33600000000") {
  await as(
    "invitation_portal",
    "select request_seat($1,'Camille','Martin',$2)",
    [e.slug, phone],
  );
  return row("select * from guests where event_id=$1 and phone=$2", [
    e.id,
    phone,
  ]);
}
const decide = async (g, decision, user) =>
  (
    await as(
      "authenticated",
      "select review_guest($1,$2) as token",
      [g.id, decision],
      user,
    )
  )[0].token;
const scan = async (e, token, user) =>
  (
    await as(
      "authenticated",
      "select scan_ticket($1,$2) as result",
      [e.id, token],
      user,
    )
  )[0].result;

test("Le portail ne lit que les champs publics et ne décide jamais", async () => {
  const e = await event();
  const [detail] = await as(
    "invitation_portal",
    "select * from invitation($1)",
    [e.slug],
  );
  assert.deepEqual(Object.keys(detail), [
    "name",
    "venue",
    "starts_at",
    "is_open",
  ]);
  for (const role of ["anon", "invitation_portal"]) {
    await assert.rejects(as(role, "select * from guests"), /permission denied/);
    await assert.rejects(
      as(role, "select review_guest($1,'accepted')", [randomUUID()]),
      /permission denied/,
    );
    await assert.rejects(
      as(role, "select scan_ticket($1,'x')", [e.id]),
      /permission denied/,
    );
  }
});
test("Demande en attente, doublon discret, aucun billet", async () => {
  const e = await event();
  const g = await request(e);
  assert.equal(g.status, "pending");
  assert.equal((await request(e)).id, g.id);
  assert.equal(
    await row("select id from tickets where guest_id=$1", [g.id]),
    undefined,
  );
  await assert.rejects(request(e, "123"), /check constraint/);
});
test("Fermeture immédiate et brouillon invisible", async () => {
  const e = await event();
  await pool.query("update events set registration_open=false where id=$1", [
    e.id,
  ]);
  await assert.rejects(request(e), /registration_closed/);
  await pool.query(
    "update events set registration_open=true,published=false where id=$1",
    [e.id],
  );
  assert.deepEqual(
    await as("invitation_portal", "select * from invitation($1)", [e.slug]),
    [],
  );
  await assert.rejects(request(e), /registration_closed/);
});
test("RLS et contrôle du propriétaire, refus définitif", async () => {
  const e = await event(),
    g = await request(e);
  assert.equal(
    (await as("authenticated", "select * from guests where id=$1", [g.id]))
      .length,
    1,
  );
  assert.deepEqual(
    await as("authenticated", "select * from guests", [], outsider),
    [],
  );
  await assert.rejects(decide(g, "accepted", outsider), /forbidden/);
  await assert.rejects(
    as("authenticated", "update guests set status='accepted'"),
    /permission denied/,
  );
  assert.equal(await decide(g, "declined"), null);
  await assert.rejects(decide(g, "accepted"), /invalid_transition/);
});
test("Deux décisions concurrentes pour la dernière place", async () => {
  const e = await event(),
    a = await request(e),
    b = await request(e, "+33600000001");
  const results = await Promise.allSettled([
    decide(a, "accepted"),
    decide(b, "accepted"),
  ]);
  assert.equal(results.filter((r) => r.status === "fulfilled").length, 1);
  assert.equal(
    results.find((r) => r.status === "rejected").reason.message,
    "full",
  );
  assert.equal(
    (
      await row("select count(*)::int as n from tickets where event_id=$1", [
        e.id,
      ])
    ).n,
    1,
  );
});
test("Jeton inconnu, mauvais événement et révocation", async () => {
  const e = await event(),
    g = await request(e),
    token = await decide(g, "accepted");
  assert.equal(await scan(e, "faux"), "invalid");
  await assert.rejects(scan(e, token, outsider), /forbidden/);
  assert.equal(await scan(await event(), token), "wrong_event");
  assert.equal(await decide(g, "revoked"), null);
  assert.equal(await scan(e, token), "revoked");
});
test("Deux scans concurrents, une seule entrée et deux traces", async () => {
  const e = await event(),
    g = await request(e),
    token = await decide(g, "accepted");
  await assert.rejects(decide(g, "accepted"), /invalid_transition/);
  assert.deepEqual(
    (await Promise.all([scan(e, token), scan(e, token)])).sort(),
    ["already_used", "valid"],
  );
  const log = await as(
    "authenticated",
    "select action from activity where event_id=$1 and action like 'scan_%'",
    [e.id],
  );
  assert.deepEqual(log.map((r) => r.action).sort(), [
    "scan_already_used",
    "scan_valid",
  ]);
});
