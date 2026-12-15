"use client";

import { useEffect, useRef, useState } from "react";

import { type ActiveTicket, design } from "./design";

async function drawTicket(ticket: ActiveTicket, includeName: boolean) {
  const d = design(ticket);
  const qr = new Image();
  qr.src = ticket.qr;
  await qr.decode();
  const canvas = document.createElement("canvas");
  canvas.width = 900;
  canvas.height = 1480;
  const context = canvas.getContext("2d");
  if (!context) throw Error();
  const ctx = context;
  ctx.beginPath();
  if (typeof ctx.roundRect === "function")
    ctx.roundRect(0, 0, 900, 1480, d.radius * 2.4);
  else ctx.rect(0, 0, 900, 1480);
  ctx.clip();
  ctx.fillStyle = d.base;
  ctx.fillRect(0, 0, 900, 1480);
  ctx.fillStyle = "#101b33";
  ctx.fillRect(0, 0, 900, 300);
  const scene = new Image();
  scene.src = d.image;
  try {
    await scene.decode();
    const scale = Math.max(900 / scene.naturalWidth, 300 / scene.naturalHeight);
    const w = scene.naturalWidth * scale,
      h = scene.naturalHeight * scale;
    ctx.save();
    ctx.beginPath();
    ctx.rect(0, 0, 900, 300);
    ctx.clip();
    ctx.filter = "hue-rotate(" + (ticket.hue ?? 0) + "deg)";
    ctx.drawImage(
      scene,
      (900 - w) / (ticket.cover ? 2 : 1),
      (300 - h) / 2,
      w,
      h,
    );
    ctx.restore();
  } catch {
    // Une illustration manquante ne doit pas bloquer le billet.
  }
  const shade = ctx.createLinearGradient(0, 0, 0, 300);
  shade.addColorStop(0, "#0005");
  shade.addColorStop(1, "#040714e0");
  ctx.fillStyle = shade;
  ctx.fillRect(0, 0, 900, 300);
  if (d.layout === "frame") {
    ctx.strokeStyle = d.accent;
    ctx.lineWidth = 3;
    ctx.strokeRect(22, 22, 856, 256);
  }
  if (ticket.foil !== false) {
    const foil = ctx.createLinearGradient(520, 0, 800, 110);
    foil.addColorStop(0, "#adfaff00");
    foil.addColorStop(0.5, "#dafaff55");
    foil.addColorStop(1, "#ffbfee00");
    ctx.fillStyle = foil;
    ctx.fillRect(0, 0, 900, 300);
  }
  function line(
    text: string,
    x: number,
    y: number,
    size: number,
    color: string,
    bold = false,
    max = 770,
  ) {
    ctx.font =
      (bold ? "700 " : "500 ") +
      size +
      "px -apple-system, system-ui, sans-serif";
    ctx.fillStyle = color;
    const chars = Array.from(text.replace(/\s+/g, " ").trim());
    let label = chars.join("");
    if (ctx.measureText(label).width > max) {
      while (chars.length && ctx.measureText(chars.join("") + "…").width > max)
        chars.pop();
      label = chars.join("") + "…";
    }
    ctx.fillText(label, x, y);
  }
  line("🦅  EVENTY    /    BILLET PERSONNEL", 64, 94, 27, "#ffffff", true, 660);
  line(d.mark, 758, 108, 66, "#ffffff", false, 90);
  line(
    d.layout === "stage" || d.layout === "foil"
      ? ticket.event.toUpperCase()
      : ticket.event,
    64,
    234,
    61,
    "#ffffff",
    true,
  );
  line(ticket.label || "Entrée", 64, 365, 31, d.accent, true);
  line(includeName ? ticket.name : d.places, 64, 429, 44, d.ink, true);
  line(d.date + " · heure de Paris", 64, 492, 31, d.ink);
  line(ticket.venue, 64, 544, 32, d.ink);
  ctx.setLineDash([12, 12]);
  ctx.strokeStyle = d.accent;
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(40, 596);
  ctx.lineTo(860, 596);
  ctx.stroke();
  ctx.save();
  ctx.globalCompositeOperation = "destination-out";
  for (const x of [0, 900]) {
    ctx.beginPath();
    ctx.arc(x, 596, 24, 0, 2 * Math.PI);
    ctx.fill();
  }
  ctx.restore();
  ctx.fillStyle = "#fff";
  ctx.beginPath();
  if (typeof ctx.roundRect === "function")
    ctx.roundRect(144, 636, 612, 612, 36);
  else ctx.rect(144, 636, 612, 612);
  ctx.fill();
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(qr, 194, 686, 512, 512);
  ctx.textAlign = "center";
  line(
    includeName ? d.places : "Billet personnel",
    450,
    1326,
    40,
    d.accent,
    true,
  );
  line(
    "Copie hors ligne · Validité contrôlée à l’entrée",
    450,
    1383,
    29,
    d.ink,
  );
  line("Gardez ce QR confidentiel.", 450, 1428, 27, d.ink);
  return new Promise<Blob>((resolve, reject) =>
    canvas.toBlob(
      (blob) => (blob ? resolve(blob) : reject(Error())),
      "image/png",
    ),
  );
}

export default function OfflineTicket({
  onInactive,
}: {
  onInactive: () => void;
}) {
  const [includeName, setIncludeName] = useState(false);
  const [busy, setBusy] = useState(false);
  const [file, setFile] = useState<File>();
  const [error, setError] = useState("");
  const loading = useRef<AbortController | null>(null);
  useEffect(
    () => () => {
      loading.current?.abort();
    },
    [],
  );
  async function prepare() {
    if (loading.current) return;
    const token = location.hash.slice(1);
    const controller = new AbortController();
    loading.current = controller;
    setError("");
    setBusy(true);
    const timeout = setTimeout(() => {
      controller.abort();
      setError("Délai dépassé. Rouvrez la rubrique pour réessayer.");
    }, 12000);
    try {
      const response = await fetch("/api/billet", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(token),
        cache: "no-store",
        signal: controller.signal,
      });
      const ticket = await response.json();
      if (controller.signal.aborted || token !== location.hash.slice(1)) return;
      if (ticket.status !== "active" || !response.ok) {
        onInactive();
        return;
      }
      const blob = await drawTicket(ticket, includeName);
      if (
        controller.signal.aborted ||
        token !== location.hash.slice(1) ||
        document.hidden
      )
        return;
      if (ticket.end && Date.parse(ticket.end) <= Date.now()) {
        onInactive();
        return;
      }
      setFile(new File([blob], "Billet-Eventy.png", { type: "image/png" }));
    } catch {
      if (!controller.signal.aborted)
        setError(
          "Création impossible. Vérifiez le réseau ou utilisez le QR à l’écran.",
        );
    } finally {
      clearTimeout(timeout);
      loading.current = null;
      setBusy(false);
    }
  }
  function download(image: File) {
    const url = URL.createObjectURL(image);
    const link = document.createElement("a");
    link.href = url;
    link.download = image.name;
    document.body.append(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 60000);
  }
  return (
    <details
      className="offline-copy"
      onToggle={(e) => {
        if (!e.currentTarget.open) {
          loading.current?.abort();
          setFile(undefined);
          setError("");
        }
      }}
    >
      <summary>Garder mon billet hors ligne</summary>
      <p className="note">
        La copie contient le QR personnel, la date et le lieu. Elle reste sur
        votre appareil après une révocation. Seul le contrôle à l’entrée fait
        foi.
      </p>
      {!file ? (
        <>
          <label className="print-name">
            <input
              type="checkbox"
              checked={includeName}
              disabled={busy}
              onChange={(e) => setIncludeName(e.currentTarget.checked)}
            />
            Afficher mon nom sur la copie
          </label>
          <button type="button" disabled={busy} onClick={prepare}>
            {busy ? "Préparation…" : "Préparer mon billet"}
          </button>
        </>
      ) : (
        <div>
          <button type="button" onClick={() => download(file)}>
            Télécharger le billet PNG
          </button>
          {navigator.canShare?.({ files: [file] }) && (
            <button
              className="back"
              type="button"
              onClick={async () => {
                try {
                  await navigator.share({ files: [file] });
                } catch (e) {
                  if (!(e instanceof DOMException && e.name === "AbortError"))
                    setError(
                      "Partage indisponible. Utilisez le téléchargement.",
                    );
                }
              }}
            >
              Enregistrer ou partager…
            </button>
          )}
        </div>
      )}
      {error && <p role="alert">{error}</p>}
    </details>
  );
}
