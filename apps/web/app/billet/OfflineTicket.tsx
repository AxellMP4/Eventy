"use client";

import { useEffect, useRef, useState } from "react";

type Details = {
  status: "active";
  event: string;
  start: string;
  end?: string;
  venue: string;
  seats: number;
  qr: string;
};

async function drawTicket(ticket: Details) {
  const qr = new Image();
  qr.src = ticket.qr;
  await qr.decode();
  const canvas = document.createElement("canvas");
  canvas.width = 900;
  canvas.height = 1400;
  const context = canvas.getContext("2d");
  if (!context) throw Error();
  const ctx = context;
  const wash = ctx.createLinearGradient(0, 0, 800, 1400);
  wash.addColorStop(0, "#152b51");
  wash.addColorStop(0.52, "#0b1325");
  wash.addColorStop(1, "#111627");
  ctx.fillStyle = wash;
  ctx.fillRect(0, 0, 900, 1400);
  const moon = ctx.createRadialGradient(746, 104, 10, 746, 104, 256);
  moon.addColorStop(0, "#c4daff");
  moon.addColorStop(0.18, "#88aff5");
  moon.addColorStop(1, "rgba(66,114,208,0)");
  ctx.fillStyle = moon;
  ctx.fillRect(0, 0, 900, 400);
  ctx.fillStyle = "#fbfcff";
  ctx.beginPath();
  ctx.arc(746, 104, 48, 0, Math.PI * 2);
  ctx.fill();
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
  line(
    "🦅  EVENTY    /    BILLET PERSONNEL",
    64,
    102,
    27,
    "#d1e6ff",
    true,
    585,
  );
  line(ticket.event, 64, 234, 61, "#ffffff", true);
  const date = new Date(ticket.start).toLocaleString("fr-FR", {
    dateStyle: "long",
    timeStyle: "short",
    timeZone: "Europe/Paris",
  });
  line(date + " · heure de Paris", 64, 305, 30, "#c5ddff");
  line(ticket.venue, 64, 358, 34, "#c5ddff");
  ctx.fillStyle = "#fff";
  ctx.beginPath();
  if (typeof ctx.roundRect === "function")
    ctx.roundRect(122, 421, 656, 656, 36);
  else ctx.rect(122, 421, 656, 656);
  ctx.fill();
  // Reprendre à sa taille native le QR fourni par Eventy, marges blanches intactes.
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(qr, 194, 493, 512, 512);
  ctx.textAlign = "center";
  line(
    ticket.seats > 1
      ? ticket.seats + " places · Entrez ensemble"
      : "1 place · Entrée unique",
    450,
    1166,
    42,
    "#a4edd8",
    true,
  );
  ctx.setLineDash([12, 12]);
  ctx.strokeStyle = "#526382";
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(64, 1222);
  ctx.lineTo(836, 1222);
  ctx.stroke();
  line(
    "Copie hors ligne · Validité contrôlée à l’entrée",
    450,
    1290,
    29,
    "#dde8ff",
  );
  line("Gardez ce QR confidentiel.", 450, 1340, 27, "#a9bddb");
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
      const blob = await drawTicket(ticket);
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
        <button type="button" disabled={busy} onClick={prepare}>
          {busy ? "Préparation…" : "Préparer mon billet"}
        </button>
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
