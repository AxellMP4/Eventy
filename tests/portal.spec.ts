import { test, expect } from "@playwright/test";
import pg from "pg";
import { randomUUID } from "node:crypto";

for (const width of [375, 1280]) {
  test("Invitation de démonstration à " + width + " px", async ({ page }) => {
    await page.setViewportSize({ width, height: 830 });
    await page.goto("/");
    if (process.env.CAPTURE)
      await page.screenshot({
        path: "docs/invitation-" + width + ".png",
        fullPage: true,
      });
    await expect(
      page.getByRole("heading", { name: "Nuit Bleue" }),
    ).toBeVisible();
    await page.getByText("Répondre à l’invitation").click();
    expect(
      await page.evaluate(() => document.documentElement.scrollWidth),
    ).toBeLessThanOrEqual(width);
    await page.getByText("Simuler la demande").click();
    await expect(page.getByRole("status")).toContainText("en attente");
    await page.getByText("Revoir l’invitation").click();
    await expect(page.getByText("Répondre à l’invitation")).toBeVisible();
  });
}

test("Demande réelle sur base de test, sans billet", async ({ page }) => {
  test.skip(
    !process.env.TEST_DATABASE_URL || !process.env.PORTAL_DATABASE_URL,
    "Base de test requise",
  );
  const db = new pg.Client({ connectionString: process.env.TEST_DATABASE_URL });
  await db.connect();
  try {
    expect((await db.query("select current_database() as db")).rows[0].db).toBe(
      "evenements_test",
    );
    const owner = randomUUID();
    await db.query("insert into auth.users values($1)", [owner]);
    const {
      rows: [event],
    } = await db.query(
      `insert into events(owner_id,name,venue,starts_at,ends_at,published,registration_open)
      values($1,'Essai','Paris',now()+interval '1 day',now()+interval '2 days',true,true) returning *`,
      [owner],
    );
    await page.goto("/i/" + event.slug);
    await page.getByText("Répondre à l’invitation").click();
    await expect(page.getByText(/30 jours après la fin/)).toBeVisible();
    await page.getByLabel("Prénom").fill("Éloïse");
    await page.getByLabel("Nom", { exact: true }).fill("Martin");
    await page.getByLabel("Téléphone").fill("12345678");
    await page.getByText("Envoyer ma demande").click();
    await expect(page.getByRole("main").getByRole("alert")).toContainText(
      "indicatif",
    );
    await page.getByLabel("Téléphone").fill("06 39 98 00 01");
    await page.getByText("Envoyer ma demande").click();
    await expect(page.getByRole("status")).toContainText("Demande reçue");
    const result = await db.query(
      `select g.status,g.phone,t.id as ticket from guests g
      left join tickets t on t.guest_id=g.id where g.event_id=$1`,
      [event.id],
    );
    expect(result.rows).toEqual([
      { status: "pending", phone: "+33639980001", ticket: null },
    ]);
  } finally {
    await db.end();
  }
});

test("Billet personnel, présentation puis révocation", async ({ page }) => {
  test.skip(
    !process.env.TEST_DATABASE_URL || !process.env.PORTAL_DATABASE_URL,
    "Base de test requise",
  );
  const db = new pg.Client({ connectionString: process.env.TEST_DATABASE_URL });
  await db.connect();
  try {
    expect((await db.query("select current_database() as db")).rows[0].db).toBe(
      "evenements_test",
    );
    const {
      rows: [{ user_id }],
    } = await db.query("select user_id from eventy_private.organizer");
    await db.query("select set_config('request.jwt.claim.sub',$1,false)", [
      user_id,
    ]);
    const {
      rows: [e],
    } = await db.query(
      `insert into events(owner_id,name,venue,starts_at,ends_at,published,registration_open)
      values($1,'Essai','Paris',now()+interval '1 day',now()+interval '2 days',true,true) returning *`,
      [user_id],
    );
    const {
      rows: [g],
    } = await db.query(
      "select save_guest($1,null,'Lina','Martin','+33639980002') as id",
      [e.id],
    );
    const {
      rows: [{ token }],
    } = await db.query("select decide($1,'accepted')->>'token' token", [g.id]);
    const requests: string[] = [];
    page.on("request", (r) => requests.push(r.url()));
    await page.goto("/billet#" + token);
    await expect(page.getByText("Lina Martin")).toBeVisible();
    await expect(page.getByRole("img")).toBeVisible();
    expect(requests.some((url) => url.includes(token))).toBe(false);
    await db.query("select decide($1,'revoked')", [g.id]);
    await page.getByText("Actualiser").click();
    await expect(page.getByText("Billet révoqué")).toBeVisible();
    await expect(page.getByRole("img")).toHaveCount(0);
  } finally {
    await db.end();
  }
});

test("Deux sites distincts à 320 px, inscriptions et absence visibles dans l’app", async ({
  page,
}) => {
  test.skip(
    !process.env.TEST_DATABASE_URL || !process.env.PORTAL_DATABASE_URL,
    "Base de test requise",
  );
  const db = new pg.Client({ connectionString: process.env.TEST_DATABASE_URL });
  await db.connect();
  try {
    expect((await db.query("select current_database() as db")).rows[0].db).toBe(
      "evenements_test",
    );
    await db.query(
      "select set_config('request.jwt.claim.sub',user_id::text,false) from eventy_private.organizer",
    );
    await page.setViewportSize({ width: 320, height: 780 });
    const ids: string[] = [];
    for (const name of ["Soirée jazz", "Brunch du dimanche"]) {
      const {
        rows: [e],
      } = await db.query(
        `insert into events(owner_id,name,venue,starts_at,ends_at,published,registration_open,question,ask_email,max_extra,rsvp,intro,practical)
     select user_id,$1,'Paris',now()+interval '1 day',now()+interval '2 days',true,true,'Votre chanson ?',true,2,true,'Bienvenue','Entrée B' from eventy_private.organizer returning *`,
        [name],
      );
      ids.push(e.id);
      await db.query("update events set art=$1, hue=35, motion=2 where id=$2", [
        17 + ids.length,
        e.id,
      ]);
      await page.goto("/i/" + e.slug);
      await expect(page.getByRole("heading", { name })).toBeVisible();
      const art = page.locator(".cover img");
      await expect(art).toHaveAttribute(
        "src",
        "/landscapes/" + (17 + ids.length) + ".svg",
      );
      await expect
        .poll(() => art.evaluate((img: HTMLImageElement) => img.naturalWidth))
        .toBeGreaterThan(0);
      await expect(art).toHaveCSS("filter", "hue-rotate(35deg)");
      await page.emulateMedia({ reducedMotion: "reduce" });
      expect(
        await page
          .locator(".cover")
          .evaluate((el) => getComputedStyle(el, "::after").animationName),
      ).toBe("none");
      await page.emulateMedia({ reducedMotion: "no-preference" });
      expect(
        await page
          .locator(".cover")
          .evaluate((el) => getComputedStyle(el, "::after").animationName),
      ).toBe("float");
      await expect(page.getByText("Entrée B")).toBeVisible();
      await page.getByText("Répondre à l’invitation").click();
      await page.getByLabel("Prénom").fill("Lina");
      await page.getByLabel("Nom", { exact: true }).fill("Essai");
      await page.getByLabel("Téléphone").fill("06 39 98 00 04");
      await page.getByLabel("Adresse e-mail").fill("lina@example.org");
      await page.getByLabel("Votre chanson").fill("Jazz");
      if (ids.length === 1)
        await page.getByLabel("Accompagnants").selectOption("2");
      else await page.getByLabel("Votre réponse").selectOption("no");
      expect(
        await page.evaluate(() => document.documentElement.scrollWidth),
      ).toBeLessThanOrEqual(320);
      await page
        .getByText(
          ids.length === 1 ? "Envoyer ma demande" : "Signaler mon absence",
        )
        .click();
      await expect(page.getByRole("status")).toContainText(name);
      await expect(page.getByRole("img")).toHaveCount(0);
    }
    const {
      rows: [{ snapshot }],
    } = await db.query("select public.eventy_snapshot() snapshot");
    const people = snapshot.guests.filter((g: { event_id: string }) =>
      ids.includes(g.event_id),
    );
    expect(people).toHaveLength(2);
    expect(people).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          event_id: ids[0],
          status: "pending",
          companions: 2,
          answer: "Jazz",
          ticket_id: null,
        }),
        expect.objectContaining({
          event_id: ids[1],
          absent: true,
          companions: 0,
          ticket_id: null,
        }),
      ]),
    );
  } finally {
    await db.end();
  }
});

test("Suivi des 22 points repris, filtres et affichage mobile", async ({
  page,
}) => {
  const { pathToFileURL } = await import("node:url");
  for (const width of [320, 375, 1280]) {
    await page.setViewportSize({ width, height: 800 });
    await page.goto(pathToFileURL(process.cwd() + "/docs/suivi.html").href);
    const rows = page.locator("#items .row");
    await expect(rows).toHaveCount(42);
    await page.getByLabel("Suivre les 15 derniers points").check();
    await expect(rows).toHaveCount(15);
    await expect(
      page.getByRole("heading", { name: "Raccourcis et vibrations" }),
    ).toBeVisible();
    await expect(page.locator("#items .s0")).not.toHaveCount(0);
    await page.getByLabel("Suivre uniquement les 22 points repris").check();
    await expect(rows).toHaveCount(22);
    expect(
      await page.evaluate(() => document.documentElement.scrollWidth),
    ).toBeLessThanOrEqual(width);
    await page.getByRole("button", { name: /^Fait/ }).click();
    await expect(page.locator("#items .s1, #items .s2")).toHaveCount(0);
    await page.locator("#phase").selectOption("2");
    await expect(
      page.getByRole("heading", { name: "Formulaire personnalisable" }),
    ).toBeVisible();
    await page.getByRole("button", { name: /^Tout/ }).click();
    await expect(
      page.getByRole("heading", { name: "Lien d’invitation" }),
    ).toHaveCount(0);
  }
});
