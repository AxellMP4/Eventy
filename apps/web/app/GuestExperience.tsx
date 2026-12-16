"use client";
import { Reminder } from "./Signature";
import { useEffect, useState } from "react";

function localDay(value: number) {
  return new Date(value).toLocaleDateString("fr-FR", {
    timeZone: "Europe/Paris",
  });
}
export function Countdown({
  start,
  end,
  personal = false,
}: {
  start: string;
  end?: string;
  personal?: boolean;
}) {
  const [now, setNow] = useState<number>();
  useEffect(() => {
    let id: number;
    function refresh() {
      clearInterval(id);
      if (!document.hidden) {
        setNow(Date.now());
        id = window.setInterval(() => setNow(Date.now()), 1000);
      }
    }
    refresh();
    document.addEventListener("visibilitychange", refresh);
    return () => {
      clearInterval(id);
      document.removeEventListener("visibilitychange", refresh);
    };
  }, []);
  if (!now) return null;
  const at = Date.parse(start);
  const remaining = Math.max(0, Math.ceil((at - now) / 1000));
  const day = localDay(now) === localDay(at);
  if (end && now >= Date.parse(end))
    return <div className="countdown">Événement terminé</div>;
  if (!remaining || (personal && day))
    return (
      <div className="countdown live">
        <b>{remaining ? "Aujourd’hui" : "En cours"}</b> ·{" "}
        {personal
          ? "Présentez le QR à l’entrée"
          : "Munissez-vous de votre billet personnel"}
      </div>
    );
  const two = (v: number) => (
    <span className="drum">
      <i key={Math.floor(v)}>{String(Math.floor(v)).padStart(2, "0")}</i>
    </span>
  );
  return (
    <div className="countdown" role="timer">
      <span>{day ? "Aujourd’hui" : "Dans"}</span>
      <b>
        {remaining >= 86400 ? Math.floor(remaining / 86400) + " j " : ""}
        {two((remaining / 3600) % 24)} h {two((remaining / 60) % 60)} min{" "}
        {two(remaining % 60)} s
      </b>
    </div>
  );
}

function locationKey(text?: string) {
  let n = 0;
  for (const ch of text || "") n = (Math.imul(n, 31) + ch.charCodeAt(0)) | 0;
  return String(n);
}
export function Program({
  text,
  pin,
  start,
}: {
  text?: string;
  pin?: string;
  start?: string;
}) {
  const [open, setOpen] = useState(false);
  const [stars, star] = useState<string[]>([]);
  const [personal, filter] = useState(false);
  const key = "eventy:program:" + start + ":" + locationKey(text);
  useEffect(() => {
    try {
      const data = JSON.parse(localStorage.getItem(key) || "[]");
      if (Array.isArray(data)) star(data.filter((x) => typeof x === "string"));
    } catch {}
  }, [key]);
  const steps = (text ?? "")
    .split(/\r?\n/)
    .map((x) => x.trim())
    .filter(Boolean);
  const [now, setNow] = useState(0);
  useEffect(() => {
    const tick = () => setNow(Date.now());
    tick();
    const id = setInterval(tick, 30000);
    return () => clearInterval(id);
  }, []);
  const paris = (ms: number) =>
    new Date(ms).toLocaleTimeString("fr-FR", {
      timeZone: "Europe/Paris",
      hour: "2-digit",
      minute: "2-digit",
    });
  let active = -1;
  if (now && start && localDay(now) === localDay(Date.parse(start)))
    steps.forEach((s, i) => {
      const m = /^(\d{1,2})\s*[:h]\s*(\d{2})/.exec(s);
      if (m && m[1].padStart(2, "0") + ":" + m[2] <= paris(now)) active = i;
    });
  const point = pin?.split(",").map(Number);
  const [lat, lon] = point ?? [];
  const valid =
    point?.length === 2 && Math.abs(lat) <= 85 && Math.abs(lon) <= 180;
  const box = [lon - 0.009, lat - 0.006, lon + 0.009, lat + 0.006].join(",");
  if (!steps.length && !valid) return null;
  return (
    <div id="programme" className="guest-program">
      {steps.length > 0 && (
        <details>
          <summary>
            Programme · {steps.length} {steps.length > 1 ? "étapes" : "étape"}
          </summary>
          <button
            type="button"
            className="back"
            aria-pressed={personal}
            onClick={() => filter(!personal)}
          >
            {personal ? "Tout afficher" : "Mon programme · " + stars.length}
          </button>
          {personal && !stars.length && (
            <p>Ajoutez des étapes avec l’étoile dans le programme complet.</p>
          )}
          <ol>
            {steps.map((s, i) => {
              const favorite = stars.includes(String(i));
              if (personal && !favorite) return null;
              const [time, ...title] = s.split("·");
              return (
                <li key={i} aria-current={active === i ? "step" : undefined}>
                  {active === i && <small>En cours</small>}
                  {title.length > 0 && <b>{time.trim()}</b>}
                  <span>{title.length ? title.join("·").trim() : s}</span>
                  <button
                    type="button"
                    className="back"
                    aria-label={
                      (favorite ? "Retirer de" : "Ajouter à") +
                      " mon programme · " +
                      s
                    }
                    aria-pressed={favorite}
                    onClick={() => {
                      const next = favorite
                        ? stars.filter((x) => x !== String(i))
                        : [...stars, String(i)];
                      star(next);
                      try {
                        localStorage.setItem(key, JSON.stringify(next));
                      } catch {}
                    }}
                  >
                    {favorite ? "★" : "☆"}
                  </button>
                  {start && <Reminder start={start} steps={steps} index={i} />}
                </li>
              );
            })}
          </ol>
        </details>
      )}
      {valid && (
        <>
          <button
            type="button"
            aria-expanded={open}
            onClick={() => setOpen(!open)}
          >
            {open ? "Masquer la carte" : "Voir la carte · OpenStreetMap"}
          </button>
          {open && (
            <iframe
              loading="lazy"
              referrerPolicy="no-referrer"
              title="Point de rendez-vous"
              src={
                "https://www.openstreetmap.org/export/embed.html?bbox=" +
                encodeURIComponent(box) +
                "&layer=mapnik&marker=" +
                lat +
                "%2C" +
                lon
              }
            />
          )}
        </>
      )}
    </div>
  );
}
