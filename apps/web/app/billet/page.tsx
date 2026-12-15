"use client";
import OfflineTicket from "./OfflineTicket";
import Practical from "../Practical";
import { useEffect, useState } from "react";

type Ticket =
  | {
      status: "active";
      event: string;
      start: string;
      end?: string;
      practical?: string;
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
    let current: AbortController | undefined;
    let timer: ReturnType<typeof setTimeout>;
    let expiry: ReturnType<typeof setTimeout>;
    function cancel() {
      current?.abort();
      current = undefined;
      clearTimeout(timer);
      clearTimeout(expiry);
    }
    function clear() {
      cancel();
      setLarge(false);
      setTicket(undefined);
    }
    function unavailable() {
      clear();
      setTicket({ status: "unavailable" });
    }
    async function verify() {
      if (document.hidden || current) return;
      const token = location.hash.slice(1);
      if (!token) {
        setTicket({ status: "invalid" });
        return;
      }
      if (!navigator.onLine) {
        unavailable();
        return;
      }
      const request = new AbortController();
      current = request;
      const timeout = setTimeout(() => request.abort(), 10000);
      try {
        const response = await fetch("/api/billet", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(token),
          cache: "no-store",
          signal: request.signal,
        });
        const data: Ticket = await response.json();
        if (
          !data ||
          !("status" in data) ||
          (data.status !== "active" && !Object.hasOwn(labels, data.status))
        )
          throw new Error();
        if (data.status === "active" && (!data.qr || !response.ok))
          throw new Error();
        if (request !== current || document.hidden) return;
        if (data.status !== "active") {
          clear();
          setTicket(data);
          return;
        }
        clearTimeout(expiry);
        const remaining = data.end
          ? Date.parse(data.end) - Date.now()
          : Infinity;
        if (remaining <= 0) {
          clear();
          setTicket({ status: "closed" });
          return;
        }
        setTicket(data);
        if (remaining < 60000) {
          expiry = setTimeout(() => {
            clear();
            setTicket({ status: "closed" });
          }, remaining);
        }
        timer = setTimeout(verify, 45000);
      } catch {
        if (request === current) unavailable();
      } finally {
        clearTimeout(timeout);
        if (current === request) current = undefined;
      }
    }
    function refresh() {
      clear();
      void verify();
    }
    function restore(event: PageTransitionEvent) {
      if (event.persisted) refresh();
    }
    function reduceQR(event: KeyboardEvent) {
      if (event.key === "Escape") setLarge(false);
    }
    refresh();
    window.addEventListener("keydown", reduceQR);
    window.addEventListener("hashchange", refresh);
    window.addEventListener("pagehide", clear);
    window.addEventListener("pageshow", restore);
    window.addEventListener("offline", unavailable);
    window.addEventListener("online", refresh);
    document.addEventListener("visibilitychange", refresh);
    return () => {
      cancel();
      window.removeEventListener("keydown", reduceQR);
      window.removeEventListener("hashchange", refresh);
      window.removeEventListener("pagehide", clear);
      window.removeEventListener("pageshow", restore);
      window.removeEventListener("offline", unavailable);
      window.removeEventListener("online", refresh);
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
          <OfflineTicket
            key={[
              ticket.event,
              ticket.start,
              ticket.end,
              ticket.venue,
              ticket.seats,
              ticket.qr,
            ].join("|")}
            onInactive={() => {
              setLarge(false);
              setTicket(undefined);
              setAttempt((a) => a + 1);
            }}
          />
          <Practical
            title={ticket.event}
            venue={ticket.venue}
            start={ticket.start}
            end={ticket.end}
          />
          {ticket.practical && (
            <details className="instructions">
              <summary>Consignes de l’organisateur</summary>
              <p className="details">{ticket.practical}</p>
            </details>
          )}
          <p>
            {ticket.seats > 1
              ? "Groupe de " + ticket.seats + " personnes · Entrez ensemble"
              : "Billet actif · Une seule entrée"}
          </p>
          <p className="note">
            Présentez ce code à l’organisateur. Gardez ce lien confidentiel. Le
            billet se met à jour toutes les 45 secondes.
          </p>
        </>
      ) : (
        <>
          <h2>{labels[ticket.status]}</h2>
          <p>
            {ticket.status === "used"
              ? "Ce billet a déjà servi pour une entrée."
              : ticket.status === "unavailable"
                ? "Connexion interrompue. Le QR reste masqué jusqu’à une nouvelle vérification."
                : "Ce billet ne permet pas d’entrer. Contactez l’organisateur."}
          </p>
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
