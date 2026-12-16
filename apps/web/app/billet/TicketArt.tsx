"use client";
import { Layers } from "../Pulse";
import { useEffect, useRef, useState, type CSSProperties } from "react";
import { type ActiveTicket, design } from "./design";
import "./ticket.css";

type OrientationAccess = typeof DeviceOrientationEvent & {
  requestPermission?: () => Promise<string>;
};
const clamp = (v: number) => Math.max(-1, Math.min(1, v));
const fallback =
  "Inclinaison indisponible. Faites glisser le doigt sur le paysage.";

export default function TicketArt({
  enlarge,
  ticket,
  paused,
}: {
  enlarge: () => void;
  ticket: ActiveTicket;
  paused: boolean;
}) {
  const art = useRef<HTMLDivElement>(null);
  const [light, changeLight] = useState(0.5);
  useEffect(() => {
    function refresh() {
      const t = new Date();
      changeLight(
        (1 - Math.cos(((t.getHours() + t.getMinutes() / 60) * Math.PI) / 12)) /
          2,
      );
    }
    refresh();
    const id = setInterval(refresh, 300000);
    return () => clearInterval(id);
  }, []);
  const [visible, setVisible] = useState(true);
  const [enabled, setEnabled] = useState(false);
  const [message, setMessage] = useState("");
  const [reduced, setReduced] = useState(true);
  const d = design(ticket);
  const [portrait, setPortrait] = useState("");
  useEffect(
    () => () => {
      if (portrait) URL.revokeObjectURL(portrait);
    },
    [portrait],
  );
  const [back, setBack] = useState(false);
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
      const quiet =
        media.matches ||
        document.documentElement.classList.contains("echo-lite");
      setReduced(quiet);
      if (quiet) setEnabled(false);
    };
    sync();
    media.addEventListener("change", sync);
    window.addEventListener("echo-motion", sync);
    return () => {
      media.removeEventListener("change", sync);
      window.removeEventListener("echo-motion", sync);
    };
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
      <div className="concert-shell">
        <div
          className="concert"
          data-gold={ticket.foil !== false}
          style={
            {
              "--paper": d.stub,
              "--head": d.highlight,
              "--ice": d.text,
              "--round": d.radius / 6.7 + "cqw",
            } as CSSProperties
          }
        >
          <div ref={art} className="concert-face">
            <div
              className="concert-land"
              style={{
                backgroundImage: 'url("' + d.image + '")',
                backgroundSize: d.stage ? "100% 100%" : "cover",
                backgroundPosition: ticket.cover ? "center" : "right center",
                filter: "hue-rotate(" + (ticket.hue ?? 0) + "deg)",
              }}
            />
            {ticket.foil !== false && active && (
              <div
                className="concert-land lenticular"
                style={{
                  backgroundImage:
                    "url(/landscapes/" +
                    ((Math.max(0, ticket.art ?? 0) + 37) % 300) +
                    ".svg)",
                }}
              />
            )}
            <div
              className="concert-land"
              style={{
                background:
                  "linear-gradient(155deg,rgba(56,44,154," +
                  (1 - light) * 0.27 +
                  "),transparent 50%,rgba(255,195,103," +
                  light * 0.19 +
                  "))",
              }}
            />
            {d.finish > 0 && (
              <div
                className="finish"
                data-finish={d.finish}
                style={
                  {
                    "--paint": "#" + d.paint,
                    "--grain": ticket.look?.texture ?? 0.35,
                    opacity: 0.14 + (ticket.look?.light ?? 0.5) * 0.34,
                  } as CSSProperties
                }
              />
            )}
            {portrait && (
              <img
                className="portrait-photo"
                alt="Portrait local"
                src={portrait}
              />
            )}
            {ticket.foil !== false && (
              <>
                <div className="rays" />
                <div className="dust" />
                <div className="seal" aria-hidden="true">
                  🦅
                </div>
              </>
            )}
            {Array.isArray(ticket.look?.glaze) &&
              ticket.look.glaze.length === 2 &&
              ticket.look.glaze.every((c) => /^[\da-f]{6}$/i.test(c)) && (
                <div
                  aria-hidden
                  style={{
                    position: "absolute",
                    inset: 0,
                    pointerEvents: "none",
                    opacity: 0.42,
                    background:
                      "linear-gradient(45deg,#" +
                      ticket.look.glaze.join(",#") +
                      ")",
                  }}
                />
              )}
            <Layers look={ticket.look} />
            <span className="micro" aria-hidden="true">
              {("EVENTY  ·  " + (ticket.reference || "") + "  ✦  ").repeat(12)}
            </span>
            <div className="concert-type">
              <div className="eyebrow">EVENTY / LIVE {d.year}</div>
              <h1
                style={{
                  fontSize:
                    Math.max(
                      4,
                      Math.min(9.25, 92 / Math.max(1, ticket.event.length)),
                    ) + "cqw",
                }}
              >
                {ticket.event}
              </h1>
              <div className="when">{d.passDate}</div>
              <div className="where">{ticket.venue}</div>
              {ticket.look?.signature && (
                <div className="signed">{ticket.look.signature}</div>
              )}
              <div className="concert-meta">
                <div>
                  <span>INVITÉ</span>
                  <strong>{ticket.name}</strong>
                </div>
                {d.gate && (
                  <div>
                    <span>PORTE</span>
                    <strong>{d.gate}</strong>
                  </div>
                )}
                <div>
                  <span>ACCÈS</span>
                  <strong>{d.access}</strong>
                </div>
              </div>
            </div>
          </div>
          <button
            type="button"
            className="concert-stub"
            onClick={enlarge}
            aria-label="Agrandir le QR du billet"
          >
            <b>
              PASS · {ticket.seats} {ticket.seats > 1 ? "PLACES" : "PLACE"}
            </b>
            <img
              width="512"
              height="512"
              src={ticket.qr}
              alt="QR code personnel à présenter à l’entrée"
            />
            {ticket.reference && <code>N° {ticket.reference}</code>}
            <b>PERSONNEL</b>
          </button>
        </div>
      </div>
      <div className="pass-actions">
        <button type="button" onClick={enlarge}>
          Présenter mon billet
        </button>
        {available && (
          <button type="button" aria-pressed={enabled} onClick={toggle}>
            {enabled ? "Couper la 3D" : "Activer la 3D"}
          </button>
        )}
      </div>
      {message && <p role="status">{message}</p>}
      <button
        className="back"
        type="button"
        aria-expanded={back}
        onClick={() => setBack(!back)}
      >
        {back ? "Masquer les informations" : "Voir les informations"}
      </button>
      {back && (
        <div className="concert-details">
          <strong>{ticket.event}</strong>
          <div>
            {ticket.name} · {d.places}
          </div>
          <div>{d.date} · heure de Paris</div>
          <div>{ticket.venue}</div>
          {ticket.label && <div>{ticket.label}</div>}
          {ticket.practical && <p>{ticket.practical}</p>}
          <label>
            Portrait temporaire sur ce téléphone
            <input
              type="file"
              accept="image/jpeg,image/png,image/webp"
              onChange={(e) => {
                const f = e.currentTarget.files?.[0];
                if (f && f.size < 12000000) setPortrait(URL.createObjectURL(f));
              }}
            />
          </label>
          {portrait && (
            <button type="button" onClick={() => setPortrait("")}>
              Retirer le portrait
            </button>
          )}
        </div>
      )}
    </>
  );
}
