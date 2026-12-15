"use client";
import { useEffect, useRef, useState } from "react";
export function Scene({ start, end }: { start: string; end?: string }) {
  const ref = useRef<HTMLDivElement>(null);
  const [phase, set] = useState(0);
  useEffect(() => {
    const refresh = () =>
      set(
        Date.now() < Date.parse(start)
          ? 0
          : end && Date.now() >= Date.parse(end)
            ? 2
            : 1,
      );
    refresh();
    const t = setInterval(refresh, 30000);
    const host = ref.current?.closest(".cover");
    const reduced = matchMedia("(prefers-reduced-motion: reduce)");
    let id = 0;
    const move = () => {
      if (id || reduced.matches) return;
      id = requestAnimationFrame(() => {
        id = 0;
        if (!host || !ref.current) return;
        const d = host.getBoundingClientRect();
        if (d.bottom > 0 && d.top < innerHeight)
          ref.current.style.transform =
            "translateY(" + Math.min(38, Math.max(-24, -d.top * 0.15)) + "px)";
      });
    };
    window.addEventListener("scroll", move, { passive: true });
    return () => {
      clearInterval(t);
      window.removeEventListener("scroll", move);
      cancelAnimationFrame(id);
    };
  }, [start, end]);
  return (
    <>
      <div className="e-sky" data-phase={phase} ref={ref} aria-hidden="true">
        <i />
        <i />
        <i />
      </div>
      <span className="e-phase">
        {["À venir", "En direct", "Terminé"][phase]}
      </span>
    </>
  );
}
export function Trailer({ src }: { src?: string }) {
  const [show, set] = useState(false);
  if (!src || !/^https:\/\/[^\s]+\.(mp4|mov|webm)([?#].*)?$/i.test(src))
    return null;
  return (
    <div className="trailer">
      <button onClick={() => set(!show)}>
        {show ? "Fermer la vidéo" : "▶ Le mot de l’organisateur"}
      </button>
      {show && <video controls playsInline autoPlay src={src} />}
    </div>
  );
}
