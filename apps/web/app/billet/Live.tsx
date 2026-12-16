"use client";
import { useEffect, useRef, useState } from "react";
type Line = {
  rank?: number;
  minutes?: number;
  open: boolean;
  called: boolean;
  flash?: number;
  clock: number;
};
export function Live() {
  const [line, show] = useState<Line>();
  const [opt, enable] = useState(false),
    [busy, lock] = useState(false),
    [error, warn] = useState(false);
  const [light, shine] = useState(false);
  const request = useRef<AbortController | null>(null),
    offset = useRef(0);
  async function read(op = "status") {
    if (document.hidden || request.current) return;
    const ctrl = new AbortController();
    request.current = ctrl;
    const token = location.hash.slice(1);
    const started = Date.now();
    const limit = setTimeout(() => ctrl.abort(), 8000);
    if (op !== "status") lock(true);
    try {
      const r = await fetch("/api/communaute", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ token, op }),
        cache: "no-store",
        signal: ctrl.signal,
      });
      if (!r.ok) throw Error();
      const next: Line = await r.json();
      if (token !== location.hash.slice(1) || ctrl !== request.current) return;
      offset.current = next.clock - (started + Date.now()) / 2;
      show(next);
      warn(false);
    } catch {
      if (request.current === ctrl) {
        warn(true);
        show(undefined);
      }
    } finally {
      clearTimeout(limit);
      if (request.current === ctrl) {
        request.current = null;
        lock(false);
      }
    }
  }
  useEffect(() => {
    void read();
    const fresh = () => void read();
    document.addEventListener("visibilitychange", fresh);
    return () => {
      document.removeEventListener("visibilitychange", fresh);
      request.current?.abort();
      request.current = null;
    };
  }, []);
  useEffect(() => {
    const poll = setInterval(
      () => void read(),
      opt ? 6000 : line?.rank ? 10000 : line?.open ? 45000 : 120000,
    );
    return () => clearInterval(poll);
  }, [opt, line?.rank, line?.open]);
  useEffect(() => {
    shine(false);
    if (!opt || !line?.flash) return;
    const wait = line.flash - Date.now() - offset.current;
    if (wait < -500 || wait > 22000) return;
    const on = setTimeout(
      () => {
        if (!document.hidden) shine(true);
      },
      Math.max(0, wait),
    );
    const off = setTimeout(() => shine(false), wait + 5500);
    return () => {
      clearTimeout(on);
      clearTimeout(off);
    };
  }, [opt, line?.flash]);
  return (
    <section className="live-turn">
      {error && (
        <button type="button" onClick={() => void read()}>
          Actualiser la file et Flash
        </button>
      )}
      {line?.called ? (
        <p role="status">C’est votre tour · présentez le billet à l’entrée.</p>
      ) : line?.rank ? (
        <>
          <p role="status">
            Position {line.rank} ·{" "}
            {line.minutes
              ? "environ " + line.minutes + " min"
              : "estimation en attente"}
          </p>
          <small>
            Estimation selon les appels des dix dernières minutes. Gardez cette
            page ouverte.
          </small>
          <button disabled={busy} onClick={() => void read("leave")}>
            Quitter la file
          </button>
        </>
      ) : line?.open ? (
        <button disabled={busy} onClick={() => void read("join")}>
          Rejoindre la file virtuelle
        </button>
      ) : null}
      <label>
        <input
          type="checkbox"
          checked={opt}
          onChange={(e) => enable(e.target.checked)}
        />{" "}
        Eventy Flash · participer à la vague lumineuse
      </label>
      {opt && (
        <small>
          Écran ouvert uniquement · lumière douce pendant 5 secondes. Touchez
          pour arrêter.
        </small>
      )}
      {opt && light && (
        <button className="light-wave" onClick={() => enable(false)}>
          ✦<br />
          Arrêter
        </button>
      )}
    </section>
  );
}
