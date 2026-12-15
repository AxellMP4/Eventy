"use client";
import { useEffect, useState } from "react";
import type { MemoryTicket } from "./billet/Souvenir";
const key = "eventy-collection-31";
type Keepsake = Pick<MemoryTicket, "stamp" | "event" | "art" | "style" | "hue">;
export default function Collection({ ticket }: { ticket?: MemoryTicket }) {
  const [items, set] = useState<Keepsake[]>([]),
    [message, notify] = useState("");
  useEffect(() => {
    if ("serviceWorker" in navigator)
      navigator.serviceWorker.register("/sw.js").catch(() => {});
    try {
      const values = JSON.parse(localStorage.getItem(key) || "[]");
      if (Array.isArray(values))
        set(
          values.filter(
            (x) =>
              x && typeof x.event === "string" && typeof x.stamp === "string",
          ),
        );
    } catch {}
  }, []);
  function save(next: Keepsake[]) {
    try {
      localStorage.setItem(key, JSON.stringify(next));
      set(next);
      notify("Collection mise à jour sur cet appareil.");
    } catch {
      notify("Stockage indisponible.");
    }
  }
  const exists = items.some(
    (x) => x.stamp === ticket?.stamp && x.event === ticket?.event,
  );
  return (
    <div className="local-memory">
      {ticket?.stamp && ticket.event && !exists && (
        <button
          onClick={() =>
            save([
              {
                event: ticket.event,
                stamp: ticket.stamp,
                art: ticket.art,
                style: ticket.style,
                hue: ticket.hue,
              },
              ...items,
            ])
          }
        >
          Conserver ici le titre, le décor et l’heure, sans QR
        </button>
      )}
      <small role="status">{message}</small>
      {items.length > 0 && (
        <details>
          <summary>Ma collection locale · {items.length}</summary>
          {items.map((m, i) => (
            <article
              key={i}
              style={{
                padding: 18,
                marginTop: 10,
                borderRadius: 18,
                background:
                  "linear-gradient(90deg,#090620ee,#09062066),url(" +
                  (Number.isInteger(m.art) &&
                  Number(m.art) >= 0 &&
                  Number(m.art) < 300
                    ? "/landscapes/" + m.art + ".svg"
                    : "/nuit.svg") +
                  ") center/cover",
                color: "white",
              }}
            >
              <strong>{m.event}</strong>
              <p>{new Date(m.stamp!).toLocaleString("fr-FR")}</p>
              <button
                onClick={() => save(items.filter((_, index) => index !== i))}
              >
                Oublier ce souvenir
              </button>
            </article>
          ))}
        </details>
      )}
    </div>
  );
}
