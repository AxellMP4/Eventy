"use client";
import Practical from "../Practical";
import { useEffect, useState } from "react";

type Ticket =
  | {
      status: "active";
      event: string;
      start: string;
      venue: string;
      name: string;
      qr: string;
      seats: number;
    }
  | { status: "revoked" | "invalid" | "used" | "closed" | "unavailable" };
const labels = {
  revoked: "Billet révoqué",
  invalid: "Billet introuvable",
  used: "Billet déjà utilisé",
  closed: "Événement fermé",
  unavailable: "Vérification impossible",
};

export default function TicketPage() {
  const [large, setLarge] = useState(false);
  const [ticket, setTicket] = useState<Ticket>();
  const [attempt, setAttempt] = useState(0);
  useEffect(() => {
    let controller: AbortController | undefined;
    function clear() {
      controller?.abort();
      setLarge(false);
      setTicket(undefined);
    }
    async function refresh() {
      clear();
      const token = location.hash.slice(1);
      if (document.hidden) return;
      if (!token) {
        setTicket({ status: "invalid" });
        return;
      }
      controller = new AbortController();
      const { signal } = controller;
      try {
        const response = await fetch("/api/billet", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(token),
          cache: "no-store",
          signal: AbortSignal.any([signal, AbortSignal.timeout(10000)]),
        });
        const data = await response.json();
        if (!signal.aborted) setTicket(data);
      } catch {
        if (!signal.aborted) setTicket({ status: "unavailable" });
      }
    }
    void refresh();
    function reduceQR(event: KeyboardEvent) {
      if (event.key === "Escape") setLarge(false);
    }
    window.addEventListener("keydown", reduceQR);
    window.addEventListener("hashchange", refresh);
    window.addEventListener("pagehide", clear);
    window.addEventListener("pageshow", refresh);
    document.addEventListener("visibilitychange", refresh);
    return () => {
      controller?.abort();
      window.removeEventListener("keydown", reduceQR);
      window.removeEventListener("hashchange", refresh);
      window.removeEventListener("pagehide", clear);
      window.removeEventListener("pageshow", refresh);
      document.removeEventListener("visibilitychange", refresh);
    };
  }, [attempt]);
  return (
    <section
      className={large ? "ticket expanded" : "ticket"}
      aria-live="polite"
    >
      <header>Eventy · Billet personnel</header>
      {!ticket ? (
        <p>Vérification en cours…</p>
      ) : ticket.status === "active" ? (
        <>
          <h1>{ticket.event}</h1>
          <strong>{ticket.name}</strong>
          <p>
            {new Date(ticket.start).toLocaleString("fr-FR", {
              dateStyle: "long",
              timeStyle: "short",
              timeZone: "Europe/Paris",
            })}{" "}
            · {ticket.venue}
          </p>
          <button
            type="button"
            className="ticket-zoom"
            aria-expanded={large}
            onClick={() => setLarge(!large)}
          >
            <img
              width="320"
              height="320"
              src={ticket.qr}
              alt="QR code personnel à présenter à l’entrée"
            />
            <span>{large ? "Réduire le QR" : "Agrandir le QR"}</span>
          </button>
          <Practical
            title={ticket.event}
            venue={ticket.venue}
            start={ticket.start}
          />
          <p>
            {ticket.seats > 1
              ? "Groupe de " + ticket.seats + " personnes · Entrez ensemble"
              : "Billet actif · Une seule entrée"}
          </p>
          <p className="note">
            Présentez ce code à l’organisateur. Gardez ce lien confidentiel.
          </p>
        </>
      ) : (
        <>
          <h2>{labels[ticket.status]}</h2>
          <p>Vérifiez votre connexion ou contactez l’organisateur.</p>
        </>
      )}
      {ticket && (
        <button className="back" onClick={() => setAttempt((a) => a + 1)}>
          Actualiser
        </button>
      )}
    </section>
  );
}
