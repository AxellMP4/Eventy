"use client";

import { useEffect, useRef, useState } from "react";

import { type ActiveTicket, design } from "./design";

async function drawTicket(ticket: ActiveTicket, includeName: boolean) {
  const d = design(ticket);
  const qr = new Image();
  qr.src = ticket.qr;
  await qr.decode();
  const canvas = document.createElement("canvas");
  // Coordonnées du même billet horizontal que le recto, à 4× pour le QR.
  canvas.width = 2680;
  canvas.height = 1152;
  const context = canvas.getContext("2d");
  if (!context) throw Error();
  const ctx = context;
  ctx.scale(4, 4);
  const split = 496;
  ctx.beginPath();
  ctx.roundRect(0, 0, 670, 288, d.radius);
  ctx.clip();
  const stub = ctx.createLinearGradient(496, 0, 635, 275);
  stub.addColorStop(0, d.highlight);
  stub.addColorStop(1, d.stub);
  ctx.fillStyle = stub;
  ctx.fillRect(0, 0, 670, 288);
  ctx.save();
  ctx.beginPath();
  ctx.rect(0, 0, split, 288);
  ctx.clip();
  const scene = new Image();
  scene.src = d.image;
  try {
    await scene.decode();
    const scale = Math.max(
      split / scene.naturalWidth,
      288 / scene.naturalHeight,
    );
    const w = d.stage ? split : scene.naturalWidth * scale,
      h = d.stage ? 288 : scene.naturalHeight * scale;
    ctx.filter = "hue-rotate(" + (ticket.hue ?? 0) + "deg)";
    ctx.drawImage(
      scene,
      (split - w) / (ticket.cover ? 2 : 1),
      (288 - h) / 2,
      w,
      h,
    );
    ctx.filter = "none";
  } catch {
    /* Le QR doit aussi être disponible si le décor manque. */
  }
  const shade = ctx.createLinearGradient(0, 0, 400, 0);
  shade.addColorStop(0, "#09021e92");
  shade.addColorStop(1, "transparent");
  ctx.fillStyle = shade;
  ctx.fillRect(0, 0, split, 288);
  const floor = ctx.createLinearGradient(0, 148, 0, 288);
  floor.addColorStop(0, "transparent");
  floor.addColorStop(1, d.stub + "ec");
  ctx.fillStyle = floor;
  ctx.fillRect(0, 0, split, 288);
  if (d.finish > 0) {
    ctx.fillStyle = "#" + d.paint + "38";
    ctx.fillRect(0, 0, split, 288);
  }
  if (ticket.foil !== false) {
    const glow = ctx.createLinearGradient(45, 0, 250, 86);
    glow.addColorStop(0, "transparent");
    glow.addColorStop(0.4, "#9dfff432");
    glow.addColorStop(0.52, "#ffcfef4d");
    glow.addColorStop(0.67, "#ffe7b227");
    glow.addColorStop(1, "transparent");
    ctx.fillStyle = glow;
    ctx.fillRect(0, 0, split, 288);
    ctx.beginPath();
    ctx.lineWidth = 0.5;
    ctx.strokeStyle = "#ffffff21";
    for (let i = 0; i < 710; i += 4) {
      ctx.moveTo(i, 0);
      ctx.lineTo(i - 192, 288);
    }
    ctx.stroke();
    ctx.fillStyle =
      typeof ctx.createConicGradient === "function" ? seal(ctx) : "#bddeff";
    ctx.beginPath();
    ctx.arc(437, 60, 33, 0, 2 * Math.PI);
    ctx.fill();
    ctx.strokeStyle = "#43307f4d";
    for (let r = 31; r > 12; r -= 2) {
      ctx.beginPath();
      ctx.arc(437, 60, r, 0, 2 * Math.PI);
      ctx.stroke();
    }
    ctx.textAlign = "center";
    ctx.font = "31px system-ui";
    ctx.fillStyle = "#101129";
    ctx.fillText("🦅", 437, 71);
  }
  ctx.restore();
  function seal(c: CanvasRenderingContext2D) {
    const fill = c.createConicGradient(-1, 437, 60);
    ["#c6fbff", "#ffb9f1", "#ffffc7", "#7edfff", "#e0bdff", "#c6fbff"].forEach(
      (col, i) => fill.addColorStop(i / 5, col),
    );
    return fill;
  }
  function line(
    text: string,
    x: number,
    y: number,
    size: number,
    width: number,
    spacing = 0,
    ink = "#fff",
    weight = 650,
  ) {
    ctx.font = weight + " " + size + "px -apple-system,system-ui,sans-serif";
    ctx.fillStyle = ink;
    ctx.letterSpacing = spacing + "px";
    const chars = Array.from(text.trim().replace(/\s+/g, " "));
    if (ctx.measureText(chars.join("")).width > width * 1.6) {
      while (
        chars.length &&
        ctx.measureText(chars.join("") + "…").width > width * 1.6
      )
        chars.pop();
      chars.push("…");
    }
    ctx.fillText(chars.join(""), x, y, width);
  }
  line("EVENTY / LIVE " + d.year, 26, 38, 12, 350, 2, d.text);
  line(ticket.event.toUpperCase(), 24, 101, 61, 340, -3, "#fff", 850);
  line(d.passDate, 26, 134, 18, 430, -0.35);
  line(ticket.venue, 26, 160, 14, 430, 0, "#fff", 500);
  if (ticket.look?.signature) line(ticket.look.signature, 26, 197, 14, 350);
  line(includeName ? "INVITÉ" : "BILLET", 26, 229, 11, 190, 1.3, d.text);
  line(
    includeName ? ticket.name : "Personnel",
    26,
    257,
    16,
    d.gate ? 212 : 284,
  );
  if (d.gate) {
    line("PORTE", 255, 229, 11, 84, 1.3, d.text);
    line(d.gate, 255, 257, 16, 85);
  }
  ctx.textAlign = "right";
  line("ACCÈS", 470, 229, 11, 102, 1.3, d.text);
  line(d.access, 470, 257, 16, d.gate ? 116 : 148);
  ctx.lineWidth = 1;
  ctx.strokeStyle = "#ffffff99";
  ctx.setLineDash([5, 5]);
  ctx.beginPath();
  ctx.moveTo(split, 10);
  ctx.lineTo(split, 278);
  ctx.stroke();
  ctx.save();
  ctx.globalCompositeOperation = "destination-out";
  for (const y of [0, 288]) {
    ctx.beginPath();
    ctx.arc(split, y, 7.5, 0, 2 * Math.PI);
    ctx.fill();
  }
  ctx.restore();
  ctx.textAlign = "center";
  line(
    "PASS · " + ticket.seats + (ticket.seats === 1 ? " PLACE" : " PLACES"),
    583,
    45,
    11,
    147,
    1.6,
  );
  ctx.fillStyle = "white";
  ctx.beginPath();
  ctx.roundRect(516, 62, 134, 134, 8);
  ctx.fill();
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(qr, 519, 65, 128, 128);
  if (ticket.reference) line("N° " + ticket.reference, 583, 221, 13, 134, 1.6);
  line("HORS LIGNE", 583, 250, 11, 145, 1.3);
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
