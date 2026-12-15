"use client";
import { useState } from "react";
import "./signature.css";
export function ZoneMap({ text }: { text: string }) {
  const [active, select] = useState(0);
  const points = text
    .split("\n")
    .filter((x) => x.trim())
    .map((line, i) => {
      const parts = line.match(/\s*@(\d{1,3}),(\d{1,3})\s*$/);
      const label = line.replace(/\s*@\d{1,3},\d{1,3}\s*$/, "");
      const pos = (n: number) => Math.min(91, Math.max(9, n)) + "%";
      return {
        label,
        x: pos(parts ? +parts[1] : 16 + (i % 3) * 34),
        y: pos(parts ? +parts[2] : 14 + Math.floor(i / 3) * 26),
      };
    });
  if (!points.length) return null;
  return (
    <section className="zones">
      <h3>Plan schématique</h3>
      <div className="floor">
        {points.map((p, i) => (
          <button
            type="button"
            aria-label={p.label}
            aria-pressed={i === active}
            key={i}
            style={{ left: p.x, top: p.y }}
            onClick={() => select(i)}
          >
            {i + 1}
          </button>
        ))}
      </div>
      <select
        aria-label="Explorer les zones"
        value={active}
        onChange={(e) => select(+e.target.value)}
      >
        {points.map((p, i) => (
          <option key={i} value={i}>
            {i + 1} · {p.label.split("·")[0]}
          </option>
        ))}
      </select>
      <p aria-live="polite">{points[active]?.label}</p>
    </section>
  );
}
export function Concierge({
  entries,
}: {
  entries: [string, string | undefined][];
}) {
  const [q, set] = useState("");
  const norm = (s: string) =>
    s.toLowerCase().normalize("NFD").replace(/\p{M}/gu, "");
  const terms = norm(q)
    .split(/\W+/)
    .filter((x) => x.length > 2 || x === "ou");
  const results = entries.filter(
    ([a, b]) => b && terms.some((t) => norm(a + " " + b).includes(t)),
  );
  return (
    <details className="concierge">
      <summary>Concierge · Une question ?</summary>
      <input
        type="search"
        aria-label="Rechercher dans l’invitation"
        placeholder="Où, quelle tenue, horaires…"
        value={q}
        onChange={(e) => set(e.target.value)}
      />
      <div aria-live="polite">
        {!q
          ? entries
              .filter((e) => e[1])
              .map(([a]) => (
                <button
                  type="button"
                  key={a}
                  onClick={() => set(a.split(" · ")[0])}
                >
                  {a.split(" · ")[0]}
                </button>
              ))
          : results.length
            ? results.map(([a, b]) => (
                <p key={a}>
                  <b>{a}</b>
                  <br />
                  {b}
                </p>
              ))
            : "Aucune précision dans cette invitation."}
      </div>
    </details>
  );
}
export function Reminder({
  start,
  steps,
  index,
}: {
  start: string;
  steps: string[];
  index: number;
}) {
  const clock = (s: string) => {
    const m = /^(\d{1,2})\s*[:h]\s*(\d{2})/.exec(s);
    return m && +m[1] < 24 && +m[2] < 60 ? m[1].padStart(2, "0") + m[2] : null;
  };
  const time = clock(steps[index]);
  if (!time) return null;
  const day = new Date(
    new Intl.DateTimeFormat("sv-SE", { timeZone: "Europe/Paris" }).format(
      new Date(start),
    ) + "T12:00Z",
  );
  let last = "";
  for (const line of steps.slice(0, index + 1)) {
    const t = clock(line);
    if (!t) continue;
    if (t < last) day.setUTCDate(day.getUTCDate() + 1);
    last = t;
  }
  const date = day.toISOString().slice(0, 10).replaceAll("-", "");
  const title = steps[index].replace(/[\\,;]/g, "\\$&").replace(/[\r\n]/g, " ");
  const ics = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//Eventy//Signature//FR",
    "BEGIN:VEVENT",
    "UID:" +
      date +
      time +
      "-" +
      index +
      "-" +
      encodeURIComponent(title.slice(0, 28)) +
      "@eventy",
    "DTSTAMP:" +
      new Date(start).toISOString().replace(/[-:]/g, "").split(".")[0] +
      "Z",
    "DTSTART;TZID=Europe/Paris:" + date + "T" + time + "00",
    "SUMMARY:" + title,
    "BEGIN:VALARM",
    "TRIGGER:-PT10M",
    "ACTION:DISPLAY",
    "DESCRIPTION:" + title,
    "END:VALARM",
    "END:VEVENT",
    "END:VCALENDAR",
    "",
  ].join("\r\n");
  return (
    <a
      download={"eventy-" + time + ".ics"}
      href={"data:text/calendar;charset=utf-8," + encodeURIComponent(ics)}
    >
      Rappel · 10 min avant
    </a>
  );
}
