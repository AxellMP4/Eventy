"use client";
import { useVisiblePanel } from "./useVisiblePanel";
import { useEffect, useRef, useState } from "react";
import "./aura.css";
type Entry = {
  id: string;
  kind: string;
  body: string;
  done: boolean;
  approved: boolean;
  mine: boolean;
  created: number;
  starts?: number;
  format?: string;
  media?: string;
  parent?: string;
  total?: number;
  capacity?: number;
};
type Hub = { items: Entry[]; live: boolean; clock: number };
const labels: Record<string, string> = {
  stamp: "✦ Visa",
  reply: "Organisateur",
  message: "Message privé",
  wall: "Livre d’or",
  moment: "Moment · 24 h",
  capsule: "Capsule",
  room: "Salle",
  trip: "Navette",
  menu: "Menu",
  secret: "Lieu dévoilé",
  rule: "En direct",
  countdown: "Compte à rebours",
  match: "Rencontres",
};
const pages = [
  ["Agenda", "countdown", "secret", "rule", "room", "trip", "menu"],
  ["Passeport", "stamp", "message", "reply"],
  ["Souvenirs", "moment", "capsule", "wall"],
  ["Rencontres", "match"],
];
async function request(op: string, data: object): Promise<Hub> {
  const token = location.hash.slice(1);
  const r = await fetch("/api/espace", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ token, op, ...data }),
  });
  if (!r.ok || token !== location.hash.slice(1)) throw Error();
  return r.json();
}
function Media({ item }: { item: Entry }) {
  const [src, set] = useState(""),
    [failed, fail] = useState(false);
  if (!src)
    return (
      <button
        type="button"
        onClick={async () => {
          try {
            const file = (await request("media", { id: item.id })).items[0];
            if (!file?.media) throw Error();
            set("data:" + file.format + ";base64," + file.media);
          } catch {
            fail(true);
          }
        }}
      >
        {failed ? "Réessayer" : "Ouvrir le média"}
      </button>
    );
  return (
    <>
      {item.format === "image/jpeg" ? (
        <img src={src} alt={item.body} />
      ) : item.format?.startsWith("video") ? (
        <video controls playsInline src={src} />
      ) : (
        <audio controls src={src} />
      )}
      {item.approved && (
        <a
          download={"Eventy-" + item.id + "." + item.format?.split("/")[1]}
          href={src}
        >
          Télécharger le souvenir
        </a>
      )}
    </>
  );
}
function timer(seconds: number) {
  const n = Math.max(0, Math.ceil(seconds));
  return n
    ? [Math.floor(n / 3600), Math.floor(n / 60) % 60, n % 60]
        .map((x) => String(x).padStart(2, "0"))
        .join(":")
    : "C’est parti !";
}
export default function AuraSpace({
  compress,
}: {
  compress: (file: File) => Promise<string>;
}) {
  const { panel, visible } = useVisiblePanel();
  const [hub, set] = useState<Hub>(),
    [page, show] = useState(0),
    [kind, choose] = useState("moment"),
    [note, say] = useState(""),
    [busy, wait] = useState(false),
    [now, tick] = useState(0);
  const clock = useRef(0),
    version = useRef(0),
    locked = useRef(false);
  async function refresh(op = "read", data: object = {}) {
    if (locked.current) return false;
    const seq = ++version.current;
    if (op !== "read") {
      locked.current = true;
      wait(true);
      say("");
    }
    try {
      const next = await request(op, data);
      if (seq !== version.current) return false;
      clock.current = next.clock - performance.now() / 1000;
      tick(next.clock);
      set(next);
      if (op !== "read")
        say(
          op === "reserve"
            ? "Réservation confirmée."
            : op === "remove"
              ? "Retiré."
              : "Enregistré.",
        );
      else if (!hub)
        say((prev) => (prev === "Espace indisponible." ? "" : prev));
      return true;
    } catch {
      if (seq === version.current) {
        if (op === "read") {
          set(undefined);
          say("Espace indisponible.");
        } else
          say(
            "Action refusée. Vérifie la disponibilité, la date et les limites de publication.",
          );
      }
      return false;
    } finally {
      if (op !== "read") {
        locked.current = false;
        wait(false);
      }
    }
  }
  useEffect(() => {
    void refresh();
    const poll = setInterval(() => {
      if (!document.hidden && visible.current) void refresh();
    }, 30000);
    const step = setInterval(() => {
      if (!document.hidden && visible.current)
        tick(clock.current + performance.now() / 1000);
    }, 1000);
    const reset = () => {
      version.current++;
      set(undefined);
      void refresh();
    };
    window.addEventListener("hashchange", reset);
    return () => {
      version.current++;
      clearInterval(poll);
      clearInterval(step);
      window.removeEventListener("hashchange", reset);
    };
  }, []);
  const items = hub?.items ?? [],
    selected = pages[page];
  const entries = items.filter(
    (x) =>
      selected.includes(x.kind) &&
      (x.kind !== "moment" || x.created + 86400 > now),
  );
  const submitKind =
    page === 1 ? "message" : page === 3 ? "match" : hub?.live ? kind : "wall";
  async function submit(form: HTMLFormElement) {
    const data = new FormData(form),
      file = data.get("file"),
      token = location.hash;
    let media, format;
    try {
      if (file instanceof File && file.size) {
        format = file.type;
        if (format.startsWith("image/")) {
          media = await compress(file);
          format = "image/jpeg";
        } else {
          if (format === "audio/x-m4a") format = "audio/mp4";
          if (
            !["video/mp4", "audio/mp4", "video/webm", "audio/webm"].includes(
              format,
            ) ||
            file.size > 315000
          )
            throw Error();
          const bytes = new Uint8Array(await file.arrayBuffer());
          let raw = "";
          for (const x of bytes) raw += String.fromCharCode(x);
          media = btoa(raw);
        }
      }
    } catch {
      say(
        "Choisis une photo de 15 Mo maximum ou un extrait MP4 ou WebM de 315 ko maximum.",
      );
      return;
    }
    if (location.hash !== token || !form.isConnected) return;
    const body =
      (submitKind === "match" ? data.get("topic") + " · " : "") +
      String(data.get("body")).trim();
    if (
      await refresh("add", {
        kind: submitKind,
        body,
        media,
        format,
        consent: data.has("consent"),
        starts: data.get("date")
          ? Date.parse(String(data.get("date"))) / 1000
          : undefined,
      })
    )
      form.reset();
  }
  return (
    <div ref={panel} className="aura-hub">
      <div className="ah-title">
        <h2>Mon espace</h2>
        <button
          type="button"
          disabled={busy}
          onClick={() => void refresh()}
          aria-label="Actualiser mon espace"
        >
          ↻
        </button>
      </div>
      <div className="ah-tabs">
        {pages.map(([name], i) => (
          <button
            type="button"
            key={name}
            onClick={() => {
              show(i);
              say("");
            }}
            aria-pressed={i === page}
          >
            {name}
          </button>
        ))}
      </div>
      {hub && (
        <>
          {!entries.length && (
            <p>
              {
                [
                  "Les annonces et les réservations apparaîtront ici.",
                  "Tes visas et tes échanges privés avec l’organisateur apparaîtront ici.",
                  "Ajoute le premier souvenir.",
                  "Choisis un intérêt commun pour découvrir les autres profils volontaires.",
                ][page]
              }
            </p>
          )}
          {entries.map((x) => {
            const booking = items.find((b) => b.parent === x.id && b.mine);
            const closed =
              !hub.live ||
              x.done ||
              !!(x.starts && x.starts <= now) ||
              !!(x.capacity && x.capacity <= (x.total ?? 0));
            return (
              <article key={x.id} data-kind={x.kind}>
                <small>
                  {labels[x.kind]}
                  {x.mine && !x.approved && x.kind !== "message"
                    ? " · En modération"
                    : ""}
                </small>
                <strong>{x.body}</strong>
                {x.starts && (
                  <time>
                    {x.kind === "countdown"
                      ? timer(x.starts - now)
                      : new Date(x.starts * 1000).toLocaleString("fr-FR")}
                  </time>
                )}
                {x.format && <Media item={x} />}
                {x.total !== undefined && (
                  <>
                    <span>
                      {x.total}
                      {x.capacity ? " / " + x.capacity : ""} réservation(s)
                    </span>
                    <button
                      type="button"
                      disabled={busy || (!booking && closed)}
                      onClick={() => {
                        if (booking) {
                          if (confirm("Annuler cette réservation ?"))
                            void refresh("remove", { id: booking.id });
                        } else if (
                          x.kind !== "menu" ||
                          confirm(
                            "Ce menu remplacera ton choix précédent. Continuer ?",
                          )
                        )
                          void refresh("reserve", { id: x.id });
                      }}
                    >
                      {booking
                        ? "Réservé · Annuler"
                        : closed
                          ? "Fermé"
                          : "Réserver"}
                    </button>
                  </>
                )}
                {x.mine &&
                  ["message", "capsule", "moment", "wall", "match"].includes(
                    x.kind,
                  ) && (
                    <button
                      type="button"
                      disabled={busy}
                      onClick={() => {
                        if (confirm("Retirer cette contribution ?"))
                          void refresh("remove", { id: x.id });
                      }}
                    >
                      Retirer
                    </button>
                  )}
              </article>
            );
          })}
          {page !== 0 && (page !== 3 || hub.live) && (
            <form
              key={submitKind}
              onSubmit={(e) => {
                e.preventDefault();
                void submit(e.currentTarget);
              }}
            >
              {page === 2 && hub.live && (
                <select
                  value={kind}
                  aria-label="Type de souvenir"
                  onChange={(e) => choose(e.target.value)}
                >
                  {["moment", "capsule", "wall"].map((k) => (
                    <option key={k} value={k}>
                      {labels[k]}
                    </option>
                  ))}
                </select>
              )}
              {submitKind === "match" && (
                <>
                  <p>
                    Ton profil remplace le précédent. Après modération, seuls
                    les participants inscrits au même thème pourront le voir.
                  </p>
                  <select aria-label="Centre d’intérêt" name="topic">
                    {[
                      "Musique",
                      "Voyage",
                      "Cinéma",
                      "Sport",
                      "Cuisine",
                      "Photo",
                    ].map((t) => (
                      <option key={t}>{t}</option>
                    ))}
                  </select>
                </>
              )}
              {submitKind === "capsule" && (
                <label>
                  Ouverture avant J + 30 (heure locale)
                  <input type="datetime-local" name="date" required />
                </label>
              )}
              <textarea
                name="body"
                aria-label={labels[submitKind]}
                required
                maxLength={400}
                placeholder={
                  page === 1
                    ? "Écrire à l’organisateur"
                    : page === 3
                      ? "Pseudo et présentation, sans coordonnées"
                      : "Un mot pour la soirée…"
                }
              />
              {page === 2 && (
                <label>
                  Photo ou extrait MP4 / WebM (315 ko)
                  <input
                    type="file"
                    name="file"
                    accept="image/*,video/mp4,audio/mp4,audio/x-m4a,video/webm,audio/webm"
                  />
                </label>
              )}
              <label>
                <input type="checkbox" required name="consent" />{" "}
                {page === 1
                  ? "J’accepte de transmettre ce message au propriétaire de l’événement."
                  : "J’accepte la modération par l’équipe et le partage avec les invités concernés. J’ai l’accord des personnes identifiables."}
              </label>
              <button disabled={busy} type="submit">
                {page === 1 ? "Envoyer en privé" : "Proposer à l’équipe"}
              </button>
            </form>
          )}
        </>
      )}
      <div role="status">{note}</div>
    </div>
  );
}
