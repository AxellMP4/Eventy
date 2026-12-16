"use client";
import { useEffect, useState } from "react";
import { Letter } from "../Echo";
import Souvenir, { type MemoryTicket } from "./Souvenir";
const key = "eventy:collection:v1";
export default function Wallet({ current }: { current?: MemoryTicket }) {
  const [saved, store] = useState<MemoryTicket[]>([]);
  const [error, setError] = useState(false);
  useEffect(() => {
    try {
      const data = JSON.parse(localStorage.getItem(key) ?? "[]");
      if (Array.isArray(data))
        store(
          data.filter(
            (t) =>
              t &&
              t.status === "used" &&
              typeof t.event === "string" &&
              typeof t.stamp === "string",
          ),
        );
    } catch {
      setError(true);
    }
  }, []);
  function update(items: MemoryTicket[]) {
    try {
      localStorage.setItem(key, JSON.stringify(items));
      store(items);
      setError(false);
    } catch {
      setError(true);
    }
  }
  function save(t: MemoryTicket) {
    const { event, stamp, art, hue, style, tint, edition, dedication } = t;
    update(
      [
        {
          status: "used" as const,
          event,
          stamp,
          art,
          hue,
          style,
          tint,
          edition,
          dedication,
        },
        ...saved,
      ].slice(0, 40),
    );
  }
  return (
    <details className="collection">
      <summary>Passeport Eventy · {saved.length} tampons</summary>
      <p className="note">
        Sur ce navigateur uniquement. Jusqu’à 40 souvenirs sans noms d’invités,
        liens ni QR. Sur un appareil partagé, les autres utilisateurs pourront
        les voir.
      </p>
      {current?.stamp &&
        !saved.some(
          (t) => t.stamp === current.stamp && t.event === current.event,
        ) && <button onClick={() => save(current)}>Garder ce souvenir</button>}
      {error && <p>Enregistrement local indisponible.</p>}
      <div className="folio">
        {saved.map((t, i) => (
          <div key={t.stamp + "-" + i}>
            <p>
              🦅 · COLLECTION {String(saved.length - i).padStart(2, "0")} ·{" "}
              {new Date(t.stamp!).toLocaleDateString("fr-FR")}
            </p>
            <Souvenir ticket={t} />
            {t.edition && t.edition !== current?.edition && (
              <Letter edition={t.edition} />
            )}
            <button
              className="back"
              onClick={() => update(saved.filter((_, n) => n !== i))}
            >
              Retirer de ma collection
            </button>
          </div>
        ))}
      </div>
    </details>
  );
}
