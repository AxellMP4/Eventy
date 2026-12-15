"use client";
import { useState } from "react";
export default function Journey({
  start,
  venue,
}: {
  start: string;
  venue: string;
}) {
  const [travel, set] = useState(30),
    [buffer, margin] = useState(10),
    [place, choose] = useState(""),
    [note, show] = useState("");
  const departure = new Date(Date.parse(start) - (travel + buffer) * 60000);
  if (!Number.isFinite(+departure)) return null;
  const text =
    "Rendez-vous · " +
    (place.trim() || venue) +
    " · " +
    departure.toLocaleString("fr-FR", {
      timeZone: "Europe/Paris",
      dateStyle: "short",
      timeStyle: "short",
    });
  return (
    <details className="journey">
      <summary>Préparer le départ ensemble</summary>
      <p>
        Pour arriver à l’heure, partez le{" "}
        <strong>
          {departure.toLocaleString("fr-FR", {
            timeZone: "Europe/Paris",
            dateStyle: "short",
            timeStyle: "short",
          })}
        </strong>
        .
      </p>
      <label>
        Trajet estimé · {travel} min
        <input
          type="range"
          min="0"
          max="240"
          step="5"
          value={travel}
          onChange={(e) => set(+e.target.value)}
        />
      </label>
      <label>
        Marge · {buffer} min
        <input
          type="range"
          min="0"
          max="60"
          step="5"
          value={buffer}
          onChange={(e) => margin(+e.target.value)}
        />
      </label>
      <label>
        Point de rencontre
        <input
          placeholder="Sortie du métro, côté place"
          value={place}
          maxLength={100}
          onChange={(e) => choose(e.target.value)}
        />
      </label>
      <p>{text}</p>
      <button
        type="button"
        onClick={async () => {
          try {
            if (navigator.share) await navigator.share({ text });
            else {
              await navigator.clipboard.writeText(text);
              show("Rendez-vous copié.");
            }
          } catch {
            show("Partage annulé ou indisponible.");
          }
        }}
      >
        Partager ce rendez-vous sans billet
      </button>
      <small>
        {note} Aucune position partagée. Durées saisies manuellement.
      </small>
    </details>
  );
}
