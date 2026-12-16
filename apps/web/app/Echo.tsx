"use client";
import { useEffect, useRef, useState } from "react";
import type { Look } from "./Atmosphere";
import type { MemoryTicket } from "./billet/Souvenir";
import "./echo.css";

export function Welcome({ echo }: { echo?: Look["echo"] }) {
  const [play, setPlay] = useState(false);
  if (!echo) return null;
  const audio =
    typeof echo.audio === "string" && /^https:\/\/[^\s]+$/i.test(echo.audio)
      ? echo.audio
      : "";
  return (
    <>
      {typeof echo.welcome === "string" && echo.welcome && (
        <p className="echo-note">{echo.welcome}</p>
      )}
      {audio &&
        (play ? (
          <audio controls autoPlay src={audio} />
        ) : (
          <button className="back" onClick={() => setPlay(true)}>
            Écouter le mot de l’hôte ↗
          </button>
        ))}
    </>
  );
}

export function Scratch({ message }: { message: string }) {
  const [open, reveal] = useState(false);
  const stripes = useRef(new Set<number>());
  if (typeof message !== "string") return null;
  return (
    <button
      className="echo-scratch"
      type="button"
      aria-label={open ? message : "Révéler la surprise"}
      onClick={() => reveal(true)}
      onPointerDown={(e) => e.currentTarget.setPointerCapture(e.pointerId)}
      onPointerMove={(e) => {
        const b = e.currentTarget;
        if (open || !b.hasPointerCapture(e.pointerId)) return;
        const r = b.getBoundingClientRect(),
          at = Math.floor((30 * (e.clientX - r.left)) / r.width);
        for (let i = at - 2; i <= at + 2; i++) {
          const s = b.querySelectorAll("i")[i];
          if (s) {
            s.style.opacity = "0";
            stripes.current.add(i);
          }
        }
        if (stripes.current.size >= 17) reveal(true);
      }}
    >
      <span>{message}</span>
      {!open && (
        <strong aria-hidden="true">
          {Array.from({ length: 30 }, (_, i) => (
            <i key={i} />
          ))}
          <b>✧ Gratter la surprise</b>
        </strong>
      )}
    </button>
  );
}

export function Postcard({ ticket }: { ticket: MemoryTicket }) {
  const [back, turn] = useState(false);
  const art = ticket.art ?? -1;
  return (
    <button
      type="button"
      onClick={() => turn(!back)}
      className="echo-card"
      aria-pressed={back}
    >
      <small>ÉCHO　/　{ticket.edition || "EVENTY"}　✦</small>
      {back ? (
        <em>{ticket.dedication || "Merci d’avoir partagé cette soirée."}</em>
      ) : (
        <>
          <img
            src={
              art === 39
                ? "/landscapes/live.svg"
                : art >= 0 && art < 300
                  ? "/landscapes/" + art + ".svg"
                  : "/nuit.svg"
            }
            alt=""
          />
          <em>{ticket.event}</em>
        </>
      )}
      <small>↻　Retourner la carte</small>
    </button>
  );
}

export function Energy({ start }: { start: string }) {
  const [lite, set] = useState(false);
  const [live, arrive] = useState(false);
  useEffect(() => {
    try {
      set(
        localStorage.getItem("eventy:lite") === "1" ||
          matchMedia("(prefers-reduced-motion: reduce)").matches,
      );
    } catch {}
    const tick = () => arrive(Date.now() >= Date.parse(start) - 3600000);
    tick();
    const timer = setInterval(tick, 60000);
    return () => clearInterval(timer);
  }, [start]);
  useEffect(() => {
    const root = document.documentElement;
    root.classList.toggle("echo-lite", lite);
    window.dispatchEvent(new Event("echo-motion"));
    root.classList.toggle("echo-night", live);
    return () => {
      root.classList.remove("echo-lite", "echo-night");
      window.dispatchEvent(new Event("echo-motion"));
    };
  }, [lite, live]);
  return (
    <button
      type="button"
      className="echo-mode"
      aria-pressed={lite}
      onClick={() => {
        set(!lite);
        try {
          localStorage.setItem("eventy:lite", lite ? "0" : "1");
        } catch {}
      }}
    >
      {live ? "Sur place" : "Préparatifs"}　·　
      {lite ? "Effets réduits" : "Réduire les effets"}
    </button>
  );
}

export function ReceiptCode({ receipt }: { receipt: string }) {
  const [code, set] = useState("");
  return (
    <div>
      <button
        type="button"
        className="back"
        onClick={async () => {
          try {
            const hash = new Uint8Array(
              await crypto.subtle.digest(
                "SHA-256",
                new TextEncoder().encode(receipt),
              ),
            );
            set(
              Array.from(hash.slice(0, 8), (n) =>
                n.toString(16).padStart(2, "0"),
              ).join(""),
            );
          } catch {
            set("Code indisponible");
          }
        }}
      >
        Recevoir un transfert
      </button>
      {code && (
        <p>
          Pour une demande individuelle en attente, donnez uniquement ce code à
          la personne qui cède sa place. <code>{code}</code>
        </p>
      )}
    </div>
  );
}
export function Handoff() {
  const [code, set] = useState(""),
    [status, say] = useState(""),
    [busy, wait] = useState(false);
  async function send(body: string) {
    const token = location.hash.slice(1);
    wait(true);
    try {
      const r = await fetch("/api/espace", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ token, op: "echo.request", body }),
        cache: "no-store",
      });
      if (!r.ok || !(await r.json()).ok || location.hash.slice(1) !== token)
        throw Error();
      say(
        body === "cancel"
          ? "Demande retirée."
          : "Demande transmise pour 24 h. Votre billet reste valable jusqu’à l’accord de l’organisateur.",
      );
    } catch {
      say(
        "Opération non confirmée. Vérifiez le code, la demande et le billet.",
      );
    } finally {
      wait(false);
    }
  }
  return (
    <details className="echo-box">
      <summary>Céder ma place</summary>
      <p>
        Pour un billet individuel non utilisé. Le destinataire doit faire une
        demande individuelle, puis choisir « Recevoir un transfert » dans son
        suivi. Une fois le transfert accepté, votre billet sera révoqué et
        l’organisateur lui remettra le nouveau.
      </p>
      <input
        aria-label="Code de réception"
        maxLength={16}
        placeholder="Code de réception"
        value={code}
        onChange={(e) => set(e.target.value.trim().toLowerCase())}
      />
      <button
        disabled={busy || !/^[a-f0-9]{16}$/.test(code)}
        onClick={() => send(code)}
      >
        Demander le transfert
      </button>
      <button className="back" disabled={busy} onClick={() => send("cancel")}>
        Retirer la demande
      </button>
      <p role="status">{status}</p>
    </details>
  );
}

export function Letter({ edition }: { edition: string }) {
  const key = "eventy:echo:letter:" + edition;
  const [draft, set] = useState(""),
    [agree, consent] = useState(false),
    [error, fail] = useState(false);
  const [saved, store] = useState<{ opens: number; text: string } | null>(null);
  useEffect(() => {
    try {
      const item = JSON.parse(localStorage.getItem(key) || "null");
      if (item && Number.isFinite(item.opens) && typeof item.text === "string")
        store(item);
    } catch {
      fail(true);
    }
  }, [key]);
  return (
    <details className="echo-box">
      <summary>Lettre à moi-même · dans six mois</summary>
      <p>
        Capsule personnelle conservée uniquement dans ce navigateur jusqu’à
        votre suppression. L’effacement des données du navigateur la détruit.
        Gardez aussi le souvenir dans le passeport pour retrouver votre lettre
        après le nettoyage des fiches. Le délai est symbolique, sans
        chiffrement.
      </p>
      {saved ? (
        <>
          {Date.now() >= saved.opens ? (
            <p>{saved.text}</p>
          ) : (
            <p>
              À retrouver ici le{" "}
              {new Date(saved.opens).toLocaleDateString("fr-FR")}, avec ce même
              navigateur.
            </p>
          )}
          <button
            type="button"
            className="back"
            onClick={() => {
              try {
                localStorage.removeItem(key);
                store(null);
                consent(false);
              } catch {
                fail(true);
              }
            }}
          >
            Effacer la lettre
          </button>
        </>
      ) : (
        <>
          <textarea
            placeholder="Un mot pour plus tard…"
            aria-label="Ma lettre"
            value={draft}
            onChange={(e) => set(e.target.value)}
            maxLength={2000}
          />
          <label>
            <input
              type="checkbox"
              checked={agree}
              onChange={(e) => consent(e.target.checked)}
            />{" "}
            Je choisis la conservation locale au-delà de 30 jours.
          </label>
          <button
            disabled={!agree || !draft.trim()}
            onClick={() => {
              const date = new Date();
              date.setMonth(date.getMonth() + 6);
              const item = { opens: date.getTime(), text: draft };
              try {
                localStorage.setItem(key, JSON.stringify(item));
                store(item);
                set("");
                fail(false);
              } catch {
                fail(true);
              }
            }}
          >
            Sceller ma lettre
          </button>
        </>
      )}
      {error && <p>Stockage local indisponible.</p>}
    </details>
  );
}
