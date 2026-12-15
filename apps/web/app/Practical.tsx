"use client";

import Journey from "./Journey";
import { useWords } from "./Locale";
function escapeCalendar(value: string) {
  return value
    .replace(/\\/g, "\\\\")
    .replace(/\r\n|\r|\n/g, "\\n")
    .replace(/[,;]/g, "\\$&");
}

function fold(line: string) {
  let octets = 0,
    output = "";
  for (const char of line) {
    const bytes = new TextEncoder().encode(char).length;
    if (octets + bytes > 75) {
      output += "\r\n ";
      octets = 1;
    }
    output += char;
    octets += bytes;
  }
  return output;
}

function stamp(date: string) {
  return new Date(date).toISOString().replace(/[-:]|\.\d{3}/g, "");
}

export default function Practical({
  pin,
  title,
  venue,
  start,
  end,
}: {
  pin?: string;
  title: string;
  venue: string;
  start: string;
  end?: string;
}) {
  const t = useWords();
  async function calendar() {
    // Pas de lien d'invitation, code, nom d'invité ou autre donnée privée dans le fichier.
    const bytes = new TextEncoder().encode([title, venue, start].join("\n"));
    const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes));
    const id = Array.from(digest.slice(0, 16), (n) =>
      n.toString(16).padStart(2, "0"),
    ).join("");
    const ics = [
      "BEGIN:VCALENDAR",
      "VERSION:2.0",
      "PRODID:-//Eventy//FR",
      "BEGIN:VEVENT",
      "UID:" + id + "@eventy",
      "DTSTAMP:" + stamp(new Date().toISOString()),
      "DTSTART:" + stamp(start),
      ...(end ? ["DTEND:" + stamp(end)] : []),
      "SUMMARY:" + escapeCalendar(title),
      "LOCATION:" + escapeCalendar(venue),
      "DESCRIPTION:Ce rappel ne tient pas lieu de billet.",
      "BEGIN:VALARM",
      "TRIGGER:-PT1H",
      "ACTION:DISPLAY",
      "DESCRIPTION:Événement dans une heure",
      "END:VALARM",
      "END:VEVENT",
      "END:VCALENDAR",
      "",
    ]
      .map(fold)
      .join("\r\n");
    const url = URL.createObjectURL(
      new Blob([ics], { type: "text/calendar;charset=utf-8" }),
    );
    const link = document.createElement("a");
    link.href = url;
    link.download = "Eventy.ics";
    document.body.append(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 60000);
  }
  return (
    <>
      <div className="practical" id="trajet">
        <button type="button" onClick={calendar}>
          {t("calendar")}
        </button>
        <a
          target="_blank"
          rel="noopener noreferrer"
          href={
            "https://www.google.com/maps/dir/?api=1&destination=" +
            encodeURIComponent(pin || venue)
          }
        >
          {t("route")} ↗
        </a>
      </div>
      <Journey start={start} venue={venue} />
    </>
  );
}
