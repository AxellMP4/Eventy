"use client";
import { useState } from "react";
export default function Opening({
  name,
  sticker,
  effect,
}: {
  name: string;
  sticker: string;
  effect?: string;
}) {
  const [open, set] = useState(false);
  return (
    <button
      type="button"
      className="envelope"
      data-opening={effect}
      data-open={open}
      aria-label="Découvrir l’invitation"
      onClick={() => set(true)}
      disabled={open}
    >
      <div>{sticker}</div>
      <strong>{name}</strong>
      <span>Découvrir l’invitation ↓</span>
    </button>
  );
}
