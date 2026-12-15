"use client";
import { useEffect, useState } from "react";
import QRCode from "qrcode";
import "./tv.css";
type Screen = {
  mode: string;
  title?: string;
  inside?: number;
  entry?: { image?: string; body: string; kind: string; yes: number };
};
const hex = (bytes: Uint8Array) =>
  Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
export default function Screen() {
  const [scene, set] = useState<Screen | null>(null);
  const [qr, show] = useState("");
  const [error, warn] = useState("");
  const [pairing, pair] = useState(0);
  useEffect(() => {
    let active = true;
    let timer: number;
    const secret = hex(crypto.getRandomValues(new Uint8Array(32)));
    let linked = false;
    const start = Date.now();
    async function load() {
      if (!active) return;
      if (document.hidden) {
        timer = window.setTimeout(load, 15000);
        return;
      }
      if (!linked && Date.now() - start > 300000) {
        show("");
        warn("Association expirée.");
        return;
      }
      try {
        const res = await fetch("/api/tv", {
          method: "POST",
          body: JSON.stringify({ secret, kind: "tv" }),
          headers: { "Content-Type": "application/json" },
          cache: "no-store",
          signal: AbortSignal.timeout(7000),
        });
        if (!res.ok) throw Error();
        const value: Screen | null = await res.json();
        if (!active) return;
        set(value);
        warn("");
        if (value) {
          linked = true;
          show("");
        } else if (linked) {
          warn("Écran déconnecté.");
          return;
        }
      } catch {
        if (active) {
          set(null);
          warn("Connexion indisponible. Nouvelle tentative…");
        }
      }
      if (active) timer = window.setTimeout(load, linked ? 6500 : 3500);
    }
    void (async () => {
      try {
        const digest = hex(
          new Uint8Array(
            await crypto.subtle.digest(
              "SHA-256",
              new TextEncoder().encode(secret),
            ),
          ),
        );
        const image = await QRCode.toDataURL("eventy-tv:" + digest, {
          margin: 4,
          width: 600,
        });
        if (active) {
          show(image);
          void load();
        }
      } catch {
        if (active)
          warn("Impossible de créer le code. Ouvrez cette page en HTTPS.");
      }
    })();
    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [pairing]);
  if (scene?.mode === "pause") return <div className="ev-tv paused">🦅</div>;
  const item = scene?.entry;
  return (
    <div className="ev-tv">
      <header>🦅 EVENTY / TV</header>
      {scene ? (
        <section key={item?.body || scene.mode}>
          {item?.image && (
            <img
              className="tv-picture"
              src={"data:image/jpeg;base64," + item.image}
              alt=""
            />
          )}
          <div>
            <small>{scene.title}</small>
            <h1>
              {item?.body ||
                (scene.mode === "count" || scene.mode === "mix"
                  ? scene.inside
                  : "En attente")}
            </h1>
            {item && ["award", "poll"].includes(item.kind) ? (
              <p>★ {item.yes} votes favorables</p>
            ) : (
              !item && (
                <p>
                  {scene.mode === "count" || scene.mode === "mix"
                    ? "personnes sur place"
                    : "La prochaine publication apparaîtra ici"}
                </p>
              )
            )}
          </div>
        </section>
      ) : (
        <section>
          <div>
            <h1>Associer cet écran</h1>
            <p>
              Ouvrez Activité → Pulse → Eventy TV sur votre iPhone, puis scannez
              ce code.
            </p>
            {error && <p role="status">{error}</p>}
            {!qr && error && (
              <button
                onClick={() => {
                  warn("");
                  pair((n) => n + 1);
                }}
              >
                Nouveau code
              </button>
            )}
          </div>
          {qr && <img src={qr} alt="Code d’association à usage temporaire" />}
        </section>
      )}
      <button
        className="full"
        onClick={() =>
          document.fullscreenElement
            ? document.exitFullscreen()
            : document.documentElement.requestFullscreen?.()
        }
      >
        Plein écran
      </button>
    </div>
  );
}
