"use client";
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
  const two = (v: number) => String(Math.floor(v)).padStart(2, "0");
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

export function Program({ text, pin }: { text?: string; pin?: string }) {
  const [open, setOpen] = useState(false);
  const steps = (text ?? "")
    .split(/\r?\n/)
    .map((x) => x.trim())
    .filter(Boolean);
  const point = pin?.split(",").map(Number);
  const [lat, lon] = point ?? [];
  const valid =
    point?.length === 2 && Math.abs(lat) <= 85 && Math.abs(lon) <= 180;
  const box = [lon - 0.009, lat - 0.006, lon + 0.009, lat + 0.006].join(",");
  if (!steps.length && !valid) return null;
  return (
    <div className="guest-program">
      {steps.length > 0 && (
        <details>
          <summary>
            Programme · {steps.length} {steps.length > 1 ? "étapes" : "étape"}
          </summary>
          <ol>
            {steps.map((s, i) => {
              const [time, ...title] = s.split("·");
              return (
                <li key={i}>
                  {title.length > 0 && <b>{time.trim()}</b>}
                  <span>{title.length ? title.join("·").trim() : s}</span>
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
