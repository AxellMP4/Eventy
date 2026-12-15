"use client";
import { useWords } from "./Locale";
import { useState, useRef } from "react";
export default function Opening({
  name,
  sticker,
  effect,
}: {
  name: string;
  sticker: string;
  effect?: string;
}) {
  const t = useWords();
  const [open, set] = useState(false);
  const origin = useRef<number | null>(null);
  function finish() {
    set(true);
    origin.current = null;
  }
  return (
    <button
      type="button"
      className="envelope"
      data-opening={effect}
      data-open={open}
      aria-label="Découvrir l’invitation"
      onClick={finish}
      onPointerDown={(e) => {
        origin.current = e.clientY;
        e.currentTarget.setPointerCapture(e.pointerId);
      }}
      onPointerMove={(e) => {
        if (origin.current === null) return;
        const rise = Math.min(88, Math.max(0, origin.current - e.clientY));
        e.currentTarget.style.setProperty("--lift", String(rise) + "px");
        if (rise > 68) finish();
      }}
      onLostPointerCapture={(e) => {
        origin.current = null;
        e.currentTarget.style.removeProperty("--lift");
      }}
      disabled={open}
    >
      <div className="wax">
        <b>{sticker}</b>
      </div>
      <strong>{name}</strong>
      <span>{t("open")}</span>
    </button>
  );
}
