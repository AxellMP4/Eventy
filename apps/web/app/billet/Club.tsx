"use client";
import { useVisiblePanel } from "./useVisiblePanel";
import { useEffect, useRef, useState } from "react";
type Entry = {
  id: string;
  kind: string;
  body: string;
  mine: boolean;
  paired: boolean;
  approved: boolean;
  code?: string;
  total: number;
  done: boolean;
};
async function decode(file: File) {
  if (file.size > 12000000) throw Error();
  const { default: read } = await import("jsqr");
  const photo = await createImageBitmap(file);
  const canvas = document.createElement("canvas");
  const scale = Math.min(1, 1280 / Math.max(photo.width, photo.height));
  const w = (canvas.width = Math.round(photo.width * scale)),
    h = (canvas.height = Math.round(photo.height * scale));
  const c = canvas.getContext("2d");
  if (!c) throw Error();
  c.drawImage(photo, 0, 0, w, h);
  photo.close();
  const value = read(c.getImageData(0, 0, w, h).data, w, h)?.data;
  if (!value || !/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(value))
    throw Error();
  return value;
}
function ExchangeCode({ code }: { code: string }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    let on = true;
    import("qrcode")
      .then((q) => {
        if (on && ref.current)
          return q.toCanvas(ref.current, code, { width: 188, margin: 4 });
      })
      .catch(() => {});
    return () => {
      on = false;
    };
  }, [code]);
  return (
    <>
      <canvas ref={ref} aria-label="QR privé de contact" />
      <code style={{ overflowWrap: "anywhere" }}>{code}</code>
    </>
  );
}
function Reader({
  title,
  value,
  set,
}: {
  title: string;
  value: string;
  set: (s: string) => void;
}) {
  const [fail, error] = useState(false);
  return (
    <>
      <label>
        {title}
        <input
          type="file"
          accept="image/*"
          capture="environment"
          onChange={async (e) => {
            const file = e.target.files?.[0];
            e.target.value = "";
            if (!file) return;
            set("");
            try {
              set(await decode(file));
              error(false);
            } catch {
              error(true);
            }
          }}
        />
      </label>
      {fail && (
        <p role="alert">
          QR non reconnu. Recopiez le code de l’étape ou du contact.
        </p>
      )}
      <input
        aria-label={title + " · code"}
        placeholder="Ou coller le code"
        value={value}
        maxLength={36}
        onChange={(e) => set(e.target.value.trim())}
      />
    </>
  );
}
export default function Club({ ended }: { ended: boolean }) {
  const { panel, visible } = useVisiblePanel();
  const [meeting, plan] = useState(""),
    [invite, enter] = useState("");
  const [items, update] = useState<Entry[]>([]),
    [busy, lock] = useState(false),
    [message, notify] = useState("");
  const [song, write] = useState(""),
    [handle, edit] = useState(""),
    [join, pair] = useState(""),
    [zone, point] = useState("");
  const [alerts, toggle] = useState(false),
    [joining, mode] = useState(false);
  const alertsOn = useRef(false),
    last = useRef(""),
    pending = useRef(false),
    life = useRef(0);
  async function run(op = "read", id?: string, body?: string) {
    if (pending.current || document.hidden) return;
    const token = location.hash.slice(1),
      rev = life.current;
    if (!token) return;
    pending.current = true;
    if (op !== "read") lock(true);
    try {
      const r = await fetch("/api/espace", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          token,
          op: "club." + op,
          id,
          body,
          consent: !!body,
        }),
        signal: AbortSignal.timeout(12000),
        cache: "no-store",
      });
      if (!r.ok) throw Error();
      const data: Entry[] = await r.json();
      if (token !== location.hash.slice(1) || rev !== life.current) return;
      update(data);
      const cue = data.find((x) => x.kind === "cue");
      if (
        cue &&
        alertsOn.current &&
        last.current !== cue.id &&
        "serviceWorker" in navigator
      )
        navigator.serviceWorker.ready
          .then((worker) =>
            worker.showNotification("Eventy", {
              body: "Une annonce vous attend sur votre billet.",
              tag: "eventy-live",
            }),
          )
          .catch(() => notify("Notifications indisponibles."));
      last.current = cue?.id || "";
      if (op !== "read") {
        notify(
          op === "sing"
            ? "Proposition envoyée pour validation."
            : op === "stamp"
              ? "Étape validée."
              : "Enregistré.",
        );
        if (op === "sing") write("");
        if (op === "meet") plan("");
        if (op === "agree") enter("");
        if (op === "share" || op === "join") {
          edit("");
          pair("");
        }
        if (op === "stamp") point("");
      }
    } catch {
      if (rev === life.current && op !== "read")
        notify(
          "Action indisponible. Actualisez le billet et vérifiez le code ou la disponibilité.",
        );
    } finally {
      pending.current = false;
      if (rev === life.current) lock(false);
    }
  }
  useEffect(() => {
    function reset() {
      plan("");
      enter("");
      life.current++;
      update([]);
      lock(false);
      edit("");
      point("");
      pair("");
      write("");
      notify("");
      last.current = "";
      toggle(false);
      alertsOn.current = false;
    }
    window.addEventListener("hashchange", reset);
    const timer = setInterval(() => {
      if (!ended && (visible.current || alertsOn.current)) void run();
    }, 30000);
    const initial = setTimeout(() => run(), 0);
    return () => {
      life.current++;
      clearTimeout(initial);
      clearInterval(timer);
      window.removeEventListener("hashchange", reset);
    };
  }, [ended]);
  const group = (kind: string) => items.filter((x) => x.kind === kind);
  const songs = group("song").filter((x) => !x.done),
    next = songs.find((x) => x.approved);
  return (
    <div ref={panel} className="club">
      {group("cue").map((x) => (
        <p key={x.id} role="status" className="spotlight">
          ✦ {x.body}
        </p>
      ))}
      {group("winner").length > 0 && (
        <strong className="spotlight">
          Vous avez gagné le tirage ! Retrouvez l’équipe.
        </strong>
      )}
      {!ended && (
        <details>
          <summary>Sur place · jeux et rencontres</summary>
          <fieldset disabled={busy}>
            <details>
              <summary>Venir ensemble · rendez-vous privé</summary>
              <p>
                Indiquez un lieu et une heure. Transmettez le code à une seule
                personne munie de son billet. La première confirmation réserve
                ce rendez-vous.
              </p>
              {group("meeting").map((m) => (
                <div key={m.id}>
                  <strong>{m.body}</strong>
                  {m.code ? (
                    <>
                      <p>En attente</p>
                      <code style={{ overflowWrap: "anywhere" }}>{m.code}</code>
                      <button
                        onClick={async () => {
                          try {
                            const text =
                              m.body +
                              " · Dans votre billet Eventy, ouvrez Venir ensemble et confirmez avec ce code " +
                              m.code;
                            if (navigator.share)
                              await navigator.share({ text });
                            else {
                              await navigator.clipboard.writeText(text);
                              notify("Invitation copiée.");
                            }
                          } catch {
                            notify("Partage annulé ou indisponible.");
                          }
                        }}
                      >
                        Partager le rendez-vous
                      </button>
                    </>
                  ) : (
                    <p>✓ Rendez-vous confirmé</p>
                  )}
                  <button onClick={() => run("cancel", m.id)}>
                    Annuler pour les deux
                  </button>
                </div>
              ))}
              <input
                maxLength={160}
                value={meeting}
                onChange={(e) => plan(e.target.value)}
                aria-label="Heure et lieu"
                placeholder="19 h 30 · Place d’Italie, sortie 2"
              />
              <button
                disabled={!meeting.trim()}
                onClick={() => run("meet", undefined, meeting)}
              >
                Créer le rendez-vous
              </button>
              <input
                maxLength={36}
                value={invite}
                onChange={(e) => enter(e.target.value.trim())}
                aria-label="Code de rendez-vous"
                placeholder="Code reçu"
              />
              <button
                disabled={invite.length !== 36}
                onClick={() => run("agree", invite)}
              >
                Confirmer le rendez-vous reçu
              </button>
            </details>
            <button onClick={() => run()}>Actualiser</button>
            <button
              onClick={async () => {
                try {
                  if (alerts) {
                    toggle(false);
                    alertsOn.current = false;
                    return;
                  }
                  if (
                    !("Notification" in window) ||
                    !("serviceWorker" in navigator) ||
                    (await Notification.requestPermission()) !== "granted"
                  )
                    throw Error();
                  await navigator.serviceWorker.register("/sw.js");
                  alertsOn.current = true;
                  toggle(true);
                } catch {
                  notify(
                    "Notifications indisponibles. Sur iPhone, ouvrez le site depuis l’écran d’accueil si votre appareil le permet.",
                  );
                }
              }}
            >
              {alerts
                ? "Désactiver les alertes"
                : "Alertes d’annonce · page ouverte"}
            </button>
            <div role="status">{message}</div>
            {group("zone").length > 0 && (
              <details>
                <summary>
                  Mon parcours · {group("zone").filter((z) => z.mine).length}/
                  {group("zone").length}
                </summary>
                {group("zone").map((z) => (
                  <p key={z.id}>
                    {z.mine ? "✓" : "○"} {z.body}
                  </p>
                ))}
                <p>
                  Votre dernière étape alimente le compteur de zone. Photo
                  décodée ici, sans envoi.
                </p>
                <Reader
                  title="Photographier le QR de l’étape"
                  value={zone}
                  set={point}
                />
                <button
                  disabled={zone.length !== 36}
                  onClick={() => run("stamp", zone)}
                >
                  Valider cette étape
                </button>
              </details>
            )}
            {group("gift").length > 0 && (
              <details>
                <summary>Liste de cadeaux</summary>
                {group("gift").map((g) => (
                  <div key={g.id}>
                    <p>{g.body}</p>
                    <button
                      disabled={!!g.total && !g.mine}
                      onClick={() => run(g.mine ? "release" : "claim", g.id)}
                    >
                      {g.mine
                        ? "Libérer mon choix"
                        : g.total
                          ? "Déjà réservé"
                          : "Réserver anonymement"}
                    </button>
                  </div>
                ))}
              </details>
            )}
            <details>
              <summary>Karaoké</summary>
              {songs.map((s) => (
                <p key={s.id}>
                  {s.id === next?.id
                    ? "♫ En tête · "
                    : s.approved
                      ? "À suivre · "
                      : "En attente · "}
                  {s.body}{" "}
                  {s.mine && (
                    <button onClick={() => run("withdraw", s.id)}>
                      Retirer
                    </button>
                  )}
                </p>
              ))}
              <input
                aria-label="Chanson et artiste"
                placeholder="Chanson · artiste"
                maxLength={120}
                value={song}
                onChange={(e) => write(e.target.value)}
              />
              <button
                disabled={!song.trim()}
                onClick={() => run("sing", undefined, song)}
              >
                Proposer à la file publique
              </button>
            </details>
            <details>
              <summary>Échange privé de contacts</summary>
              <p>
                Seul le pseudo saisi sera partagé après double accord. Échangez
                le QR en personne et confirmez ensemble. Vous pouvez retirer le
                partage à tout moment.
              </p>
              {group("duet").map((d) => (
                <div key={d.id}>
                  {d.code ? (
                    <ExchangeCode code={d.code} />
                  ) : d.approved ? (
                    <strong>{d.body}</strong>
                  ) : d.mine ? (
                    <button onClick={() => run("confirm", d.id)}>
                      Confirmer l’échange avec la personne présente
                    </button>
                  ) : (
                    <p>En attente de son accord</p>
                  )}
                  <button onClick={() => run("withdraw", d.id)}>
                    Retirer le partage
                  </button>
                </div>
              ))}
              <label>
                <input
                  type="checkbox"
                  checked={joining}
                  onChange={(e) => mode(e.target.checked)}
                />{" "}
                J’ai reçu un QR de contact
              </label>
              {joining && (
                <Reader
                  title="Photographier le QR privé"
                  value={join}
                  set={pair}
                />
              )}
              <input
                aria-label="Pseudo à partager"
                placeholder="@monpseudo"
                maxLength={64}
                value={handle}
                onChange={(e) => edit(e.target.value)}
              />
              <button
                disabled={
                  !handle.trim() ||
                  (joining
                    ? join.length !== 36
                    : group("duet").some((d) => d.code))
                }
                onClick={() =>
                  run(
                    joining ? "join" : "share",
                    joining ? join : undefined,
                    handle,
                  )
                }
              >
                {joining ? "Accepter l’échange" : "Créer mon QR privé"}
              </button>
            </details>
          </fieldset>
        </details>
      )}
      {group("highlight").length > 0 && (
        <details>
          <summary>Moments choisis</summary>
          {group("highlight").map((x) => (
            <p key={x.id}>✦ {x.body}</p>
          ))}
        </details>
      )}
    </div>
  );
}
