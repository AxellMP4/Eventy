"use client";
import { Scratch, Postcard, Energy, Handoff, Letter } from "../Echo";
import { Visit } from "../Pulse";
import { Dock } from "../Atmosphere";
import { Countdown, Program } from "../GuestExperience";
import "../guest.css";
import OfflineTicket from "./OfflineTicket";
import Practical from "../Practical";
import { useEffect, useState, useRef } from "react";

import TicketArt from "./TicketArt";
import Wallet from "./Wallet";
import { Community } from "./Community";
import Souvenir, { type MemoryTicket } from "./Souvenir";
import type { ActiveTicket } from "./design";

type Ticket =
  | ActiveTicket
  | MemoryTicket
  | { status: "revoked" | "invalid" | "closed" | "unavailable" };
const labels = {
  revoked: "Billet révoqué",
  invalid: "Billet introuvable",
  used: "Billet déjà utilisé",
  closed: "Événement fermé",
  unavailable: "Vérification impossible",
};

export default function TicketPage() {
  const [large, setLarge] = useState(false);
  const largeQR = useRef(false);
  useEffect(() => {
    largeQR.current = large;
    if (large) window.dispatchEvent(new Event("eventy:zoom"));
  }, [large]);
  const [torn, tear] = useState(false);
  const [ticket, setTicket] = useState<Ticket>();
  const [attempt, setAttempt] = useState(0);
  useEffect(() => {
    let current: AbortController | undefined;
    let timer: ReturnType<typeof setTimeout>;
    let expiry: ReturnType<typeof setTimeout>;
    let previous: ActiveTicket | undefined;
    function cancel() {
      current?.abort();
      current = undefined;
      clearTimeout(timer);
      clearTimeout(expiry);
    }
    function clear() {
      previous = undefined;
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
          headers: {
            "Content-Type": "application/json",
            ...(largeQR.current && previous
              ? { "X-Eventy-Status": "only" }
              : {}),
          },
          body: JSON.stringify(token),
          cache: "no-store",
          signal: request.signal,
        });
        const result = await response.json();
        if (
          request !== current ||
          document.hidden ||
          token !== location.hash.slice(1)
        )
          return;
        const data: Ticket =
          result?.status === "active" && result.summary === true && previous
            ? {
                ...previous,
                seats: result.seats ?? previous.seats,
                end: result.end,
              }
            : result;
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
          if (
            previous &&
            data.status === "used" &&
            !matchMedia("(prefers-reduced-motion: reduce)").matches
          ) {
            tear(true);
            try {
              navigator.vibrate?.([18, 30, 26]);
            } catch {
              /* retour facultatif */
            }
          }
          clear();
          setTicket(data);
          if (data.status === "used") timer = setTimeout(verify, 45000);
          return;
        }
        tear(false);
        previous = data;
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
        timer = setTimeout(verify, largeQR.current ? 5000 : 45000);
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
    function accelerate() {
      if (!current) {
        clearTimeout(timer);
        void verify();
      }
    }
    window.addEventListener("eventy:zoom", accelerate);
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
      window.removeEventListener("eventy:zoom", accelerate);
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
      id="pass"
      className={
        large
          ? "ticket expanded"
          : ticket?.status === "active"
            ? "ticket personal"
            : "ticket"
      }
      aria-live="polite"
    >
      {ticket?.status !== "active" && (
        <header>Eventy · Billet personnel</header>
      )}
      {!ticket ? (
        <p>Vérification en cours…</p>
      ) : ticket.status === "active" ? (
        <>
          <Energy start={ticket.start} />
          <p>Bienvenue, {ticket.name}</p>
          {!large && (
            <Dock personal program={ticket.program} pin={ticket.venue} />
          )}
          <Countdown start={ticket.start} end={ticket.end} personal />
          <TicketArt
            ticket={ticket}
            paused={large}
            enlarge={() => setLarge(true)}
          />
          {large && (
            <button
              autoFocus
              type="button"
              className="ticket-zoom"
              aria-expanded="true"
              onClick={() => setLarge(false)}
            >
              <img
                width="512"
                height="512"
                src={ticket.qr}
                alt="QR code personnel à présenter à l’entrée"
              />
              <span>Réduire le QR</span>
            </button>
          )}
          {!large && (
            <Visit
              look={ticket.look}
              start={ticket.start}
              venue={ticket.venue}
              pin={ticket.map_pin}
            />
          )}
          {!large && ticket.look?.echo?.surprise && (
            <Scratch message={ticket.look.echo.surprise} />
          )}
          {!large && ticket.seats === 1 && ticket.single && <Handoff />}
          {!large && <Community title={ticket.event} />}
          <OfflineTicket
            key={[
              ticket.event,
              ticket.start,
              ticket.end,
              ticket.venue,
              ticket.seats,
              ticket.style,
              ticket.name,
              ticket.tint,
              ticket.art,
              ticket.hue,
              ticket.radius,
              ticket.foil,
              ticket.label,
              ticket.cover,
              ticket.qr,
            ].join("|")}
            onInactive={() => {
              setLarge(false);
              setTicket(undefined);
              setAttempt((a) => a + 1);
            }}
          />
          <Program
            start={ticket.start}
            text={ticket.program}
            pin={ticket.map_pin}
          />
          <Practical
            pin={ticket.map_pin}
            title={ticket.event}
            venue={ticket.venue}
            start={ticket.start}
            end={ticket.end}
          />
          <p className="note">
            Présentez ce code à l’organisateur. Gardez ce lien confidentiel. Le
            billet se met à jour toutes les 45 secondes et toutes les 5 secondes
            en plein écran.
          </p>
        </>
      ) : ticket.status === "used" ? (
        <>
          <div className={torn ? "tear-now" : ""}>
            <Souvenir ticket={ticket} />
          </div>
          <Postcard ticket={ticket} />
          {ticket.edition && (
            <Letter key={ticket.edition} edition={ticket.edition} />
          )}
          <Community used title={ticket.event ?? "Eventy"} />
        </>
      ) : (
        <>
          <h2>{labels[ticket.status]}</h2>
          {ticket.status === "closed" && <Community title="Eventy" ended />}
          <p>
            {ticket.status === "unavailable"
              ? "Connexion interrompue. Le QR reste masqué jusqu’à une nouvelle vérification."
              : "Ce billet ne permet pas d’entrer. Contactez l’organisateur."}
          </p>
        </>
      )}
      {!large && ticket && (
        <Wallet current={ticket.status === "used" ? ticket : undefined} />
      )}
      {ticket && (
        <button className="back" onClick={() => setAttempt((a) => a + 1)}>
          Actualiser
        </button>
      )}
    </section>
  );
}
