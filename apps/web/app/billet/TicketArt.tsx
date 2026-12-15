"use client";
import { useEffect, useRef, useState, type CSSProperties } from "react";
import { type ActiveTicket, design } from "./design";
import "./ticket.css";

type OrientationAccess = typeof DeviceOrientationEvent & {
  requestPermission?: () => Promise<string>;
};
const clamp = (v: number) => Math.max(-1, Math.min(1, v));
const fallback =
  "Inclinaison indisponible. Faites glisser le doigt sur le paysage.";

function Artwork({
  ticket,
  paused,
}: {
  ticket: ActiveTicket;
  paused: boolean;
}) {
  const art = useRef<HTMLDivElement>(null);
  const [visible, setVisible] = useState(true);
  const [enabled, setEnabled] = useState(false);
  const [message, setMessage] = useState("");
  const [reduced, setReduced] = useState(true);
  const d = design(ticket);
  const level = ticket.tilt ?? 2;
  const available = !reduced && level > 0;
  const active = available && visible && !paused;
  useEffect(() => {
    const node = art.current;
    if (!node || !("IntersectionObserver" in window)) return;
    const observer = new IntersectionObserver(([entry]) =>
      setVisible(entry.isIntersecting),
    );
    observer.observe(node);
    return () => observer.disconnect();
  }, []);
  useEffect(() => {
    const media = matchMedia("(prefers-reduced-motion: reduce)");
    const sync = () => {
      setReduced(media.matches);
      if (media.matches) setEnabled(false);
    };
    sync();
    media.addEventListener("change", sync);
    return () => media.removeEventListener("change", sync);
  }, []);
  async function toggle() {
    setMessage("");
    if (enabled) {
      setEnabled(false);
      return;
    }
    try {
      const sensor = window.DeviceOrientationEvent as
        OrientationAccess | undefined;
      if (
        !sensor ||
        (sensor.requestPermission &&
          (await sensor.requestPermission()) !== "granted")
      ) {
        setMessage(fallback);
        return;
      }
      setEnabled(true);
    } catch {
      setMessage(fallback);
    }
  }

  useEffect(() => {
    const node = art.current;
    if (!active || !node) return;
    let frame = 0,
      x = 0,
      y = 0,
      dx = 0,
      dy = 0,
      pointing = false;
    let origin: { pitch: number; roll: number; angle: number } | undefined;
    let timeout: number | undefined;
    let previous = 0;
    function paint(now: number) {
      frame = 0;
      const ease =
        1 - Math.exp(-Math.min(40, previous ? now - previous : 16) / 125);
      previous = now;
      x += (dx - x) * ease;
      y += (dy - y) * ease;
      node!.style.setProperty("--x", String((x * level) / 2));
      node!.style.setProperty("--y", String((y * level) / 2));
      if (Math.abs(x - dx) + Math.abs(y - dy) > 0.002)
        frame = requestAnimationFrame(paint);
    }
    function move(a: number, b: number) {
      dx = clamp(a);
      dy = clamp(b);
      if (!frame) frame = requestAnimationFrame(paint);
    }
    function sensor(e: DeviceOrientationEvent) {
      if (e.beta === null || e.gamma === null || document.hidden) return;
      clearTimeout(timeout);
      if (pointing) return;
      const angle = window.screen.orientation?.angle ?? 0;
      const rad = (angle * Math.PI) / 180;
      // Inclinaison relative à la posture au premier échantillon, recalée en paysage.
      if (!origin || origin.angle !== angle)
        origin = { pitch: e.beta, roll: e.gamma, angle };
      const a = (e.gamma - origin.roll) / 22,
        b = (((e.beta - origin.pitch + 540) % 360) - 180) / 22;
      move(
        a * Math.cos(rad) + b * Math.sin(rad),
        b * Math.cos(rad) - a * Math.sin(rad),
      );
    }
    function pointer(e: PointerEvent) {
      if (e.pointerType === "mouse" && enabled && !e.buttons) return;
      pointing = true;
      const box = node!.getBoundingClientRect();
      move(
        (2 * (e.clientX - box.left)) / box.width - 1,
        (2 * (e.clientY - box.top)) / box.height - 1,
      );
    }
    function reset() {
      pointing = false;
      move(0, 0);
    }
    node.addEventListener("pointermove", pointer);
    node.addEventListener("pointerdown", pointer);
    const end = ["pointerleave", "pointerup", "pointercancel"];
    end.forEach((type) => node.addEventListener(type, reset));
    if (enabled) {
      window.addEventListener("deviceorientation", sensor);
      timeout = window.setTimeout(() => {
        setEnabled(false);
        setMessage(fallback);
      }, 3500);
    }
    return () => {
      clearTimeout(timeout);
      cancelAnimationFrame(frame);
      window.removeEventListener("deviceorientation", sensor);
      node.removeEventListener("pointermove", pointer);
      node.removeEventListener("pointerdown", pointer);
      end.forEach((type) => node.removeEventListener(type, reset));
      node.style.removeProperty("--x");
      node.style.removeProperty("--y");
    };
  }, [active, enabled, level]);

  return (
    <>
      <div className="art-window" ref={art}>
        <div className="ticket-land">
          <div
            aria-hidden="true"
            className="ticket-scene"
            style={{
              backgroundImage: 'url("' + d.image + '")',
              backgroundPosition: ticket.cover ? "center" : "right center",
              filter: "hue-rotate(" + (ticket.hue ?? 0) + "deg)",
            }}
          />
          <div aria-hidden="true" className="ticket-ornament" />
          {ticket.foil !== false && (
            <div aria-hidden="true" className="ticket-foil" />
          )}
          <div className="ticket-title">
            {ticket.foil !== false && (
              <div className="microfoil" aria-hidden="true" />
            )}
            <header>
              Eventy{" "}
              <b
                className={ticket.foil !== false ? "eagle-seal" : ""}
                aria-hidden="true"
              >
                {ticket.foil !== false ? "🦅" : d.mark}
              </b>
            </header>
            <h1>{ticket.event}</h1>
          </div>
        </div>
      </div>
      {available && (
        <div className="motion-switch">
          <button type="button" aria-pressed={enabled} onClick={toggle}>
            {enabled ? "Couper la 3D" : "Activer la 3D"}
          </button>
          <small role="status">
            {message ||
              (enabled ? "Inclinez le téléphone" : "Ou glissez sur le paysage")}
          </small>
        </div>
      )}
    </>
  );
}

export default function TicketArt({
  ticket,
  paused,
  enlarge,
}: {
  ticket: ActiveTicket;
  paused: boolean;
  enlarge: () => void;
}) {
  const d = design(ticket);
  const [back, setBack] = useState(false);
  return (
    <>
      <div
        className={back ? "souvenir reverse" : "souvenir"}
        data-theme={d.layout}
        style={
          {
            "--paper": d.base,
            "--ink": d.ink,
            "--accent": d.accent,
            "--radius": d.radius + "px",
          } as CSSProperties
        }
      >
        <Artwork ticket={ticket} paused={paused} />
        <div className="ticket-info">
          <small>{ticket.label || "Billet personnel"}</small>
          <strong>{ticket.name}</strong>
          <div>{d.date}</div>
          <div>{ticket.venue}</div>
          <b>{d.places}</b>
        </div>
        <div className="perforation" aria-hidden="true" />
        {back ? (
          <div className="ticket-reverse">
            <strong>Infos pratiques</strong>
            <div>Horaires indiqués en heure de Paris.</div>
            {ticket.practical && <div>{ticket.practical}</div>}
            <div>
              Présentez votre QR à l’entrée. Gardez ce billet confidentiel.
            </div>
          </div>
        ) : (
          <button
            type="button"
            className="ticket-zoom"
            aria-expanded={false}
            onClick={enlarge}
          >
            <img
              width="320"
              height="320"
              src={ticket.qr}
              alt="QR code personnel à présenter à l’entrée"
            />
            <span>Agrandir le QR</span>
          </button>
        )}
      </div>
      {d.layout === "foil" && !back && (
        <button type="button" className="present" onClick={enlarge}>
          Présenter mon billet
        </button>
      )}
      <button
        type="button"
        className="back flip-ticket"
        aria-pressed={back}
        onClick={() => setBack(!back)}
      >
        {back ? "Voir le recto et le QR" : "Voir le verso · Infos pratiques"}
      </button>
    </>
  );
}
