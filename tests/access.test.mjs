import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { readFile, readdir } from "node:fs/promises";
import pg from "pg";

// PostgreSQL jetable, hors Supabase. Ne jamais utiliser un compte de production.
if (!process.env.TEST_DATABASE_URL)
  throw Error("Définir TEST_DATABASE_URL (base Postgres vide evenements_test)");
const pool = new pg.Pool({ connectionString: process.env.TEST_DATABASE_URL });
const owner = randomUUID();
const outsider = randomUUID();
const migrations = new URL("../supabase/migrations/", import.meta.url);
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
  for (const file of (await readdir(migrations))
    .filter((f) => f.endsWith(".sql"))
    .sort()) {
    await pool.query(await readFile(new URL(file, migrations), "utf8"));
  }
  await pool.query(
    "insert into eventy_private.organizer(user_id) values ($1)",
    [owner],
  );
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
      "select decide($1,$2)->>'token' as token",
      [g.id, decision],
      user,
    )
  )[0].token;
const scan = async (e, token, user) =>
  (
    await as(
      "authenticated",
      "select check_entry($1,$2)->>'result' as result",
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

test("Espace privé, création, modification et suppression", async () => {
  const data = {
    name: "Concert",
    venue: "Lyon",
    starts_at: "2035-09-10T18:00Z",
    ends_at: "2035-09-10T22:00Z",
    published: true,
    registration_open: true,
  };
  await assert.rejects(
    as("authenticated", "select save_event($1)", [data], outsider),
    /forbidden/,
  );
  await assert.rejects(
    as("authenticated", "select eventy_snapshot()", [], outsider),
    /forbidden/,
  );
  for (const role of ["anon", "invitation_portal"]) {
    for (const sql of [
      "select eventy_snapshot()",
      "select decide(null,'accepted')",
      "select check_entry(null,'x')",
      "select save_event('{}')",
    ])
      await assert.rejects(as(role, sql), /permission denied/);
  }
  const [{ id }] = await as("authenticated", "select save_event($1) id", [
    data,
  ]);
  const [{ guest }] = await as(
    "authenticated",
    "select save_guest($1,null,'Lina','Martin','+33600000002') guest",
    [id],
  );
  const [{ snapshot }] = await as(
    "authenticated",
    "select eventy_snapshot() snapshot",
  );
  assert.equal(snapshot.events.find((e) => e.id === id).venue, "Lyon");
  assert.equal(snapshot.guests.find((g) => g.id === guest).status, "pending");
  assert.equal(JSON.stringify(snapshot).includes("token_hash"), false);
  await as(
    "authenticated",
    "select save_guest($1,$2,'Laura','Martin','+33600000002')",
    [id, guest],
  );
  await as("authenticated", "select remove_guest($1,$2)", [id, guest]);
  await as("authenticated", "select remove_event($1)", [id]);
  assert.equal(await row("select id from events where id=$1", [id]), undefined);
});
test("Renouvellement, billet web et contrôles du scanner", async () => {
  const e = await event(),
    g = await request(e),
    initial = await decide(g, "accepted");
  const ticket = async (token) =>
    (await as("invitation_portal", "select personal_ticket($1) t", [token]))[0]
      .t;
  assert.equal(await ticket("faux"), null);
  assert.equal((await ticket(initial)).status, "active");
  const token = await decide(g, "renew");
  assert.notEqual(initial, token);
  assert.equal((await ticket(initial)).status, "revoked");
  assert.equal(await scan(e, initial), "revoked");
  const [{ entry }] = await as(
    "authenticated",
    "select check_entry($1,$2) entry",
    [e.id, token],
  );
  assert.equal(entry.name, "Camille Martin");
  assert.ok(entry.used_at);
  assert.equal((await ticket(token)).status, "used");
  await assert.rejects(decide(g, "renew"), /invalid_transition/);
});
test("Un événement archivé ferme le lien et le scanner", async () => {
  const e = await event(),
    token = await decide(await request(e), "accepted");
  await as("authenticated", "select save_event($1)", [
    { ...e, archived: true },
  ]);
  await assert.rejects(request(e), /registration_closed/);
  await assert.rejects(scan(e, token), /event_closed/);
  await assert.rejects(
    as("authenticated", "select scan_ticket($1,$2)", [e.id, token]),
    /permission denied/,
  );
});

test("Limites du portail concurrentes, isolées et temporaires", async () => {
  const a = await event(),
    b = await event();
  const key = "a".repeat(64);
  const submit = (e, source = key) =>
    as(
      "invitation_portal",
      "select request_seat($1,'Marie','Test','+33600000001',$2)",
      [e.slug, source],
    );
  const attempts = await Promise.allSettled(
    Array.from({ length: 16 }, () => submit(a)),
  );
  assert.equal(attempts.filter((r) => r.status === "fulfilled").length, 15);
  assert.match(
    attempts.find((r) => r.status === "rejected").reason.message,
    /rate_limited/,
  );
  await submit(b);
  await submit(a, "b".repeat(64));
  await assert.rejects(submit(a, "incorrect"), /invalid_source/);
  await assert.rejects(
    as("invitation_portal", "select * from eventy_private.request_windows"),
    /permission denied/,
  );
  await assert.rejects(
    as(
      "invitation_portal",
      "select eventy_private.request_seat($1,'Marie','Test','+33600000001')",
      [a.slug],
    ),
    /permission denied/,
  );
  await pool.query(
    "update eventy_private.request_windows set attempts=120 where event_id=$1 and bucket='event'",
    [a.id],
  );
  await assert.rejects(request(a), /rate_limited/);
  await pool.query(
    "update eventy_private.request_windows set opened_at=now()-interval '61 seconds' where event_id=$1",
    [a.id],
  );
  await submit(a);
  assert.equal(
    (
      await row("select count(*)::int as n from guests where event_id=$1", [
        a.id,
      ])
    ).n,
    1,
  );
});

test("Le compte web hérite uniquement des opérations du portail", async () => {
  const result = await row(`
    select has_function_privilege('eventy_web','public.invitation(uuid)','execute') as invite,
      has_function_privilege('eventy_web','public.personal_ticket(text)','execute') as ticket,
      has_function_privilege('eventy_web','public.request_seat(uuid,text,text,text,text)','execute') as request,
      has_function_privilege('eventy_web','public.check_entry(uuid,text)','execute') as scan,
      has_function_privilege('eventy_web','public.decide(uuid,text)','execute') as decide,
      has_table_privilege('eventy_web','public.guests','SELECT,INSERT,UPDATE,DELETE') as guests,
      has_table_privilege('eventy_web','eventy_private.request_windows','SELECT,INSERT,UPDATE,DELETE') as limits
  `);
  assert.deepEqual(result, {
    invite: true,
    ticket: true,
    request: true,
    scan: false,
    decide: false,
    guests: false,
    limits: false,
  });
});

const respond = (e, fields = {}, phone = "+33600000003") =>
  as(
    "invitation_portal",
    "select respond_to_site($1,'Marie','Martin',$2,null,$3)",
    [e.slug, phone, fields],
  );
test("Sites séparés, même numéro, options et historique de la question", async () => {
  const a = await event(),
    b = await event();
  await as("authenticated", "select save_event($1)", [
    {
      ...a,
      question: "Votre chanson ?",
      ask_email: true,
      practical: "Entrée B",
      intro: "Bonsoir",
      rsvp: true,
    },
  ]);
  const [site] = await as(
    "invitation_portal",
    "select * from invitation_site($1)",
    [a.slug],
  );
  assert.equal(site.practical, "Entrée B");
  assert.equal(site.question, "Votre chanson ?");
  assert.equal(site.owner_id, undefined);
  await assert.rejects(
    respond(a, { answer: "A", prompt: "X", absent: false }),
    /invalid_fields/,
  );
  await respond(a, {
    answer: "A",
    prompt: site.question,
    email: "ABC@example.org",
    absent: false,
  });
  await respond(a, { answer: "B", prompt: site.question, absent: false });
  await respond(b);
  await as("authenticated", "select save_event($1)", [
    { ...a, question: "Autre question" },
  ]);
  const [{ snapshot }] = await as(
    "authenticated",
    "select eventy_snapshot() snapshot",
  );
  const matches = snapshot.guests.filter((g) =>
    [a.id, b.id].includes(g.event_id),
  );
  assert.equal(matches.length, 2);
  const g = matches.find((g) => g.event_id === a.id);
  assert.equal(g.prompt, site.question);
  assert.equal(g.email, "abc@example.org");
  assert.equal(g.answer, "A");
  assert.equal(g.status, "pending");
  assert.equal(matches.find((g) => g.event_id === b.id).answer, null);
  assert.equal(snapshot.events.find((e) => e.id === a.id).slug, a.slug);
  for (const role of ["anon", "authenticated"])
    await assert.rejects(
      as(role, "select * from invitation_site($1)", [a.slug]),
      /permission denied/,
    );
  await assert.rejects(
    as("authenticated", "select eventy_api.save_core($1)", [a]),
    /permission denied/,
  );
});
test("Groupe, dernière place, baisse de capacité et billet unique", async () => {
  const e = await event();
  await as("authenticated", "select save_event($1)", [
    { ...e, capacity: 3, max_extra: 2 },
  ]);
  await assert.rejects(respond(e, { companions: 3 }), /invalid_fields/);
  await respond(e, { companions: 2 });
  const g = await row("select * from guests where event_id=$1", [e.id]);
  const t = await decide(g, "accepted");
  await assert.rejects(decide(await request(e), "accepted"), /full/);
  await assert.rejects(
    as("authenticated", "select save_event($1)", [{ ...e, capacity: 2 }]),
    /full/,
  );
  assert.equal(await scan(e, t), "valid");
  assert.equal(await scan(e, t), "already_used");
});
test("Une absence déclarée ne donne jamais accès", async () => {
  const e = await event();
  for (const fields of [
    { absent: true },
    { companions: 1 },
    { email: "a@b.fr" },
    { answer: "non" },
  ])
    await assert.rejects(respond(e, fields), /invalid_fields/);
  await as("authenticated", "select save_event($1)", [{ ...e, rsvp: true }]);
  await respond(e, { absent: true });
  const g = await row("select * from guests where event_id=$1", [e.id]);
  assert.ok(g.absent);
  await assert.rejects(decide(g, "accepted"), /invalid_transition/);
  await assert.rejects(decide(g, "reissue"), /invalid_transition/);
});
test("Réémission après révocation uniquement sans passage et historique sans jeton", async () => {
  const e = await event(),
    g = await request(e);
  const first = await decide(g, "accepted");
  await decide(g, "revoked");
  const next = await decide(g, "reissue");
  assert.notEqual(first, next);
  assert.equal(await scan(e, first), "revoked");
  assert.equal(await scan(e, next), "valid");
  await decide(g, "revoked");
  await assert.rejects(decide(g, "reissue"), /invalid_transition/);
  const [{ snapshot }] = await as(
    "authenticated",
    "select eventy_snapshot() snapshot",
  );
  const history = snapshot.guests.find((x) => x.id === g.id).previous_tickets;
  assert.equal(history.length, 2);
  assert.ok(history.some((t) => t.used_at));
  assert.equal(JSON.stringify(history).includes("token"), false);
});

test("Badge privé, contrôle du propriétaire et transaction sans billet", async () => {
  const a = await event(),
    b = await event();
  const query =
    "select save_profile($1,$2,'Ari','Démo','+33639980003',$3,4,true) id";
  const create = [a.id, null, "VIP"];
  for (const role of ["anon", "invitation_portal"])
    await assert.rejects(as(role, query, create), /permission denied/);
  await assert.rejects(
    as("authenticated", query, create, outsider),
    /forbidden/,
  );
  const [{ id }] = await as("authenticated", query, create);
  await assert.rejects(
    as("authenticated", query, [b.id, id, "Équipe"]),
    /forbidden/,
  );
  await assert.rejects(as("authenticated", query, [a.id, id, "A".repeat(25)]));
  const g = await row("select * from guests where id=$1", [id]);
  assert.equal(g.badge, "VIP");
  assert.equal(g.tint, 4);
  assert.equal(g.status, "pending");
  assert.equal(
    await row("select id from tickets where guest_id=$1", [id]),
    undefined,
  );
  const token = await decide(g, "accepted");
  await as("authenticated", query, [a.id, id, "Équipe"]);
  const [{ ticket }] = await as(
    "invitation_portal",
    "select personal_ticket($1) ticket",
    [token],
  );
  assert.equal(ticket.status, "active");
  assert.equal(ticket.badge, undefined);
  assert.equal(JSON.stringify(ticket).includes("Équipe"), false);
});
test("Les 72 paysages sont publics uniquement sur le bon lien publié", async () => {
  const e = await event();
  for (let n = 0; n < 72; n++) {
    await as("authenticated", "select save_event($1)", [
      { ...e, art: n, hue: 155, motion: n % 4 },
    ]);
    assert.deepEqual(
      await as("invitation_portal", "select * from site_art($1)", [e.slug]),
      [{ art: n, hue: 155, motion: n % 4 }],
    );
  }
  for (const change of [{ art: 72 }, { motion: 4 }, { hue: -181 }])
    await assert.rejects(
      as("authenticated", "select save_event($1)", [{ ...e, ...change }]),
    );
  await as("authenticated", "select save_event($1)", [
    { ...e, published: false },
  ]);
  assert.deepEqual(
    await as("invitation_portal", "select * from site_art($1)", [e.slug]),
    [],
  );
});
test("Actualisation légère, expiration du cache sur réponse et suppression, isolation", async () => {
  const e = await event();
  const sql = "select eventy_changes($1) state";
  const read = async (version) =>
    (await as("authenticated", sql, [version]))[0].state;
  await as("authenticated", "select save_event($1)", [
    { ...e, cover: "/9j/" + "a".repeat(150000) },
  ]);
  const first = await read("");
  assert.ok(JSON.stringify(first).length > 150000);
  await assert.rejects(
    as("authenticated", sql, [first.version], outsider),
    /forbidden/,
  );
  await assert.rejects(
    as("invitation_portal", sql, [first.version]),
    /permission denied/,
  );
  const second = await read(first.version);
  assert.ok(JSON.stringify(second).length < 60);
  assert.equal(second.snapshot, undefined);
  await request(e);
  const third = await read(second.version);
  assert.ok(third.snapshot.guests.some((g) => g.event_id === e.id));
  await as("authenticated", "select remove_event($1)", [e.id]);
  assert.ok(
    !(await read(third.version)).snapshot.events.some(
      (item) => item.id === e.id,
    ),
  );
});

test("Restauration isolée des quatre tables, le billet déjà utilisé reste bloqué", async () => {
  const e = await event();
  const g = await request(e);
  const token = await decide(g, "accepted");
  assert.equal(await scan(e, token), "valid");
  // Base jetable contrôlée dans before(). Aucune donnée ni sauvegarde sur disque.
  const tables = ["events", "guests", "tickets", "activity"];
  const snapshot = async () =>
    Promise.all(
      tables.map(async (t) => {
        const col = t === "events" ? "id" : "event_id";
        return (
          await row(
            "select json_agg(r order by r.id)::text as data from " +
              t +
              " r where " +
              col +
              "=$1",
            [e.id],
          )
        ).data;
      }),
    );
  const saved = await snapshot();
  assert.ok(saved.every((data) => data && !data.includes(token)));
  await pool.query("delete from events where id=$1", [e.id]);
  assert.deepEqual(await snapshot(), [null, null, null, null]);
  const c = await pool.connect();
  try {
    await c.query("begin");
    for (const [index, t] of tables.entries()) {
      await c.query(
        "insert into " +
          t +
          " select * from json_populate_recordset(null::" +
          t +
          ",$1::json)",
        [saved[index]],
      );
    }
    await c.query("commit");
  } catch (e) {
    await c.query("rollback");
    throw e;
  } finally {
    c.release();
  }
  assert.deepEqual(await snapshot(), saved);
  assert.equal(await scan(e, token), "already_used");
  await assert.rejects(
    as("invitation_portal", "select * from tickets"),
    /permission denied/,
  );
});
