"use client";
import { useEffect, useRef, useState } from "react";
import { Layers } from "./Pulse";
export type Look = {
  echo?: {
    welcome?: string;
    audio?: string;
    questions?: string[];
    surprise?: string;
    dedication?: string;
  };
  glaze?: string[];
  pulse?: {
    opening?: string;
    font: string;
    tint: number;
    sparks: boolean;
    dress: string;
    video: string;
    thanks: string;
    zones: string;
    layers: {
      text: string;
      image?: string;
      ink?: string;
      shade?: number;
      x: number;
      y: number;
      scale: number;
      angle: number;
    }[];
  };
  theme: string;
  material: string;
  typeface: string;
  accent: string;
  logo: string;
  sticker: string;
  signature: string;
  music: string;
  button: string;
  x: number;
  y: number;
  light: number;
  texture: number;
  location: string;
};
export function Atmosphere({
  look,
  image,
  hue,
  photo,
}: {
  look?: Look;
  image: string;
  hue: number;
  photo: boolean;
}) {
  const frame = useRef<HTMLDivElement>(null);
  const [tilt, setTilt] = useState(false);
  const [motion, setMotion] = useState(false);
  useEffect(() => {
    const mq = matchMedia("(prefers-reduced-motion: reduce)");
    function change() {
      setMotion(!mq.matches && !!window.DeviceOrientationEvent);
      if (mq.matches) setTilt(false);
    }
    change();
    mq.addEventListener("change", change);
    return () => mq.removeEventListener("change", change);
  }, []);
  function move(x: number, y: number) {
    if (
      !frame.current ||
      matchMedia("(prefers-reduced-motion: reduce)").matches
    )
      return;
    frame.current.style.setProperty(
      "--dx",
      Math.min(1, Math.max(-1, x)) * 3 + "%",
    );
    frame.current.style.setProperty(
      "--dy",
      Math.min(1, Math.max(-1, y)) * 3 + "%",
    );
  }
  useEffect(() => {
    if (!tilt) return;
    let origin: number | undefined;
    function follow(e: DeviceOrientationEvent) {
      if (document.hidden || e.beta === null || e.gamma === null) return;
      origin ??= e.beta;
      move(e.gamma / 28, (e.beta - origin) / 24);
    }
    window.addEventListener("deviceorientation", follow);
    return () => {
      window.removeEventListener("deviceorientation", follow);
      move(0, 0);
    };
  }, [tilt]);
  async function enable() {
    if (tilt) {
      setTilt(false);
      return;
    }
    const sensor = DeviceOrientationEvent as typeof DeviceOrientationEvent & {
      requestPermission?: () => Promise<string>;
    };
    try {
      if (
        !sensor.requestPermission ||
        (await sensor.requestPermission()) === "granted"
      )
        setTilt(true);
      else setMotion(false);
    } catch {
      setMotion(false);
    }
  }
  return (
    <div
      ref={frame}
      className="depth"
      onPointerMove={(e) => {
        if (tilt) return;
        const b = e.currentTarget.getBoundingClientRect();
        move(
          ((e.clientX - b.left) / b.width) * 2 - 1,
          ((e.clientY - b.top) / b.height) * 2 - 1,
        );
      }}
      onPointerLeave={() => {
        if (!tilt) move(0, 0);
      }}
    >
      <img
        src={image}
        alt=""
        style={{
          filter: "hue-rotate(" + hue + "deg)",
          objectPosition: photo ? "center" : "76% 50%",
        }}
      />
      {Array.isArray(look?.glaze) &&
        look.glaze.length === 2 &&
        look.glaze.every((c) => /^[\da-f]{6}$/i.test(c)) && (
          <div
            aria-hidden
            style={{
              position: "absolute",
              inset: 0,
              pointerEvents: "none",
              opacity: 0.42,
              background:
                "linear-gradient(45deg,#" + look.glaze.join(",#") + ")",
            }}
          />
        )}
      <Layers look={look} />
      {look && (
        <div
          className="insignia"
          style={{ left: look.x * 100 + "%", top: look.y * 100 + "%" }}
        >
          {look.logo && (
            <img src={"data:image/jpeg;base64," + look.logo} alt="" />
          )}
          {look.sticker}
        </div>
      )}
      {motion && (
        <button
          type="button"
          className="tilt"
          aria-pressed={tilt}
          onClick={enable}
        >
          {tilt ? "Arrêter le relief" : "Activer le relief"}
        </button>
      )}
    </div>
  );
}
export function Dock({
  music,
  personal = false,
  program,
  open,
  pin,
}: {
  music?: string;
  personal?: boolean;
  program?: string;
  open?: boolean;
  pin?: string;
}) {
  const [play, setPlay] = useState(false);
  return (
    <>
      <nav
        aria-label="Raccourcis"
        className="dock"
        onClick={(e) => {
          const anchor =
            e.target instanceof Element ? e.target.closest("a") : null;
          if (!anchor || !anchor.hash) return;
          // Le fragment conserve le jeton du billet ou le reçu de suivi.
          e.preventDefault();
          document.getElementById(anchor.hash.slice(1))?.scrollIntoView({
            behavior: matchMedia("(prefers-reduced-motion: reduce)").matches
              ? "instant"
              : "smooth",
            block: "start",
          });
        }}
      >
        {program && (
          <a
            href="#programme"
            onClick={() => {
              const e =
                document.querySelector<HTMLDetailsElement>(
                  "#programme details",
                );
              if (e) e.open = true;
            }}
          >
            Programme
          </a>
        )}
        {pin && <a href="#trajet">Itinéraire</a>}
        {open && (
          <a
            href="#reponse"
            onClick={() =>
              document
                .querySelector<HTMLButtonElement>("#reponse .respond")
                ?.click()
            }
          >
            Répondre
          </a>
        )}
        {personal && <a href="#pass">Billet</a>}
        {music?.startsWith("https://") && (
          <button onClick={() => setPlay(!play)}>
            {play ? "Couper" : "♫ Musique"}
          </button>
        )}
      </nav>
      {play && (
        <audio
          style={{ width: "100%" }}
          src={music}
          controls
          autoPlay
          preload="none"
        />
      )}
    </>
  );
}
