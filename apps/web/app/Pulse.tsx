"use client";
import { useState, useEffect, useRef } from "react";
import { ZoneMap } from "./Signature";
import type { Look } from "./Atmosphere";
import "./pulse.css";

export function Layers({ look }: { look?: Look }) {
  const ref = useRef<HTMLDivElement>(null);
  const pulse = look?.pulse;
  useEffect(() => {
    if (
      !pulse?.font ||
      pulse.font.length > 90000 ||
      !/^[A-Za-z0-9+/=]+$/.test(pulse.font)
    )
      return;
    const face = new FontFace(
      "EventyCustom",
      "url(data:font/ttf;base64," + pulse.font + ")",
    );
    let active = true;
    face
      .load()
      .then((f) => {
        if (active) {
          document.fonts.add(f);
          ref.current?.style.setProperty("font-family", "EventyCustom");
        }
      })
      .catch(() => {});
    return () => {
      active = false;
      document.fonts.delete(face);
    };
  }, [pulse?.font]);
  if (!pulse) return null;
  const tint =
    ["transparent", "#8e72ff70", "#57ebdb70", "#ff847870", "#e9bb7870"][
      pulse.tint
    ] || "transparent";
  return (
    <div
      ref={ref}
      aria-hidden="true"
      className="ev-layers"
      style={{ background: "linear-gradient(38deg,transparent," + tint + ")" }}
    >
      {pulse.sparks && <i />}
      {Array.isArray(pulse.layers) &&
        pulse.layers.slice(0, 6).map((layer, i) => (
          <span
            key={i}
            style={{
              left: layer.x * 100 + "%",
              top: layer.y * 100 + "%",
              transform: "translate(-50%,-50%) rotate(" + layer.angle + "deg)",
              fontSize: 13 * layer.scale + "cqh",
              color: /^[a-f0-9]{6}$/i.test(layer.ink ?? "")
                ? "#" + layer.ink
                : "white",
              filter:
                "drop-shadow(0 1px " +
                Math.min(12, layer.shade ?? 2) +
                "px #0009)",
            }}
          >
            {layer.image ? (
              <img
                alt=""
                style={{ height: 32 * layer.scale + "cqh", width: "auto" }}
                src={"data:image/png;base64," + layer.image}
              />
            ) : (
              layer.text
            )}
          </span>
        ))}
    </div>
  );
}
export function Visit({
  look,
  pin,
  start,
  venue,
}: {
  look?: Look;
  pin?: string;
  start: string;
  venue: string;
}) {
  const [distance, show] = useState("");
  const [day, setDay] = useState(false);
  useEffect(() => {
    const tick = () =>
      setDay(new Date(start).toDateString() === new Date().toDateString());
    tick();
    const id = setInterval(tick, 60000);
    return () => clearInterval(id);
  }, [start]);
  const model = look?.pulse;
  const coords = pin?.split(",").map(Number);
  function locate() {
    if (!coords || !navigator.geolocation) {
      show("Localisation indisponible.");
      return;
    }
    show("Calcul en cours…");
    navigator.geolocation.getCurrentPosition(
      ({ coords: c }) => {
        const angle = Math.PI / 180;
        const h =
          Math.sin(((coords[0] - c.latitude) * angle) / 2) ** 2 +
          Math.cos(c.latitude * angle) *
            Math.cos(coords[0] * angle) *
            Math.sin(((coords[1] - c.longitude) * angle) / 2) ** 2;
        const km = 12742 * Math.asin(Math.sqrt(Math.min(1, h)));
        show(
          km < 0.25
            ? "Vous êtes à proximité · préparez votre billet"
            : km.toFixed(1) + " km à vol d’oiseau",
        );
      },
      () => show("Distance indisponible."),
      { timeout: 8000 },
    );
  }
  return (
    <details className="visit">
      <summary>{day ? "Jour J · Sur place" : "Préparer ma venue"}</summary>
      {model?.dress && <p>Tenue · {model.dress}</p>}
      {model?.video && /^https:\/\/[^/\s]+/i.test(model.video) && (
        <a target="_blank" rel="noreferrer" href={model.video}>
          Voir la vidéo ↗
        </a>
      )}
      {model?.zones && <ZoneMap text={model.zones} />}
      <a
        href={
          "https://www.google.com/search?q=" +
          encodeURIComponent(
            "météo " +
              venue +
              " " +
              new Date(start).toLocaleDateString("fr-FR"),
          )
        }
        target="_blank"
        rel="noreferrer"
      >
        Voir la météo du lieu ↗
      </a>
      {coords?.length === 2 && coords.every(Number.isFinite) && (
        <>
          <button type="button" onClick={locate}>
            Calculer ma distance sur cet appareil
          </button>
          <p role="status">{distance}</p>
        </>
      )}
    </details>
  );
}

type Page = { picture?: string; body: string; visible: boolean; kind: string };
export function Story({ posts, title }: { posts: Page[]; title: string }) {
  const [status, set] = useState("");
  const [url, save] = useState("");
  const [cinema, wide] = useState(false);
  const [omit, hide] = useState<string[]>([]);
  const session = useRef<MediaRecorder | null>(null);
  useEffect(
    () => () => {
      if (url) URL.revokeObjectURL(url);
    },
    [url],
  );
  useEffect(
    () => () => {
      const r = session.current;
      session.current = null;
      if (r?.state === "recording") r.stop();
    },
    [],
  );
  const available = posts
    .filter((p) => p.visible && p.kind === "photo" && p.picture)
    .slice(0, 24);
  const photos = available
    .filter((p) => !omit.includes(p.picture!))
    .slice(0, 10);
  if (!available.length) return null;
  async function create() {
    if (session.current) return;
    try {
      if (!window.MediaRecorder) throw Error();
      set("Préparation du film…");
      const canvas = document.createElement("canvas");
      const w = cinema ? 1280 : 720,
        h = cinema ? 720 : 1280;
      canvas.width = w;
      canvas.height = h;
      const ctx = canvas.getContext("2d")!;
      const stream = canvas.captureStream(24);
      const type = ["video/mp4", "video/webm"].find((t) =>
        MediaRecorder.isTypeSupported(t),
      );
      const r = new MediaRecorder(
        stream,
        type ? { mimeType: type } : undefined,
      );
      session.current = r;
      const blobs: Blob[] = [];
      r.ondataavailable = (e) => {
        if (e.data.size) blobs.push(e.data);
      };
      r.onstop = () => {
        stream.getTracks().forEach((t) => t.stop());
        if (session.current !== r) return;
        session.current = null;
        if (!blobs.length) {
          set("Export indisponible.");
          return;
        }
        save(URL.createObjectURL(new Blob(blobs, { type: r.mimeType })));
        set(r.mimeType.includes("mp4") ? "mp4" : "webm");
      };
      const images = await Promise.all(
        photos.map(async (p) => {
          const img = new Image();
          img.src = "data:image/jpeg;base64," + p.picture;
          await img.decode();
          return img;
        }),
      );
      if (session.current !== r) {
        stream.getTracks().forEach((t) => t.stop());
        return;
      }
      r.start();
      const begin = performance.now();
      function step(now: number) {
        if (session.current !== r) return;
        const time = Math.max(0, now - begin) / (cinema ? 3400 : 2600);
        const i = Math.floor(time);
        if (i >= images.length) {
          r.stop();
          return;
        }
        const img = images[i];
        const scale =
          Math.max(w / img.width, h / img.height) * (1 + 0.06 * (time - i));
        ctx.drawImage(
          img,
          (w - img.width * scale) / 2,
          (h - img.height * scale) / 2,
          img.width * scale,
          img.height * scale,
        );
        if (cinema) {
          ctx.fillStyle =
            "rgba(6,5,16," +
            Math.max(0, 1 - Math.min(time - i, i + 1 - time) * 9) +
            ")";
          ctx.fillRect(0, 0, w, h);
        }
        const g = ctx.createLinearGradient(0, 0, 0, h);
        g.addColorStop(0, "#08081999");
        g.addColorStop(0.42, "#08081900");
        g.addColorStop(1, "#080819ef");
        ctx.fillStyle = g;
        ctx.fillRect(0, 0, w, h);
        ctx.fillStyle = "white";
        ctx.font = "bold 28px system-ui";
        ctx.fillText(
          "🦅  EVENTY    /    " + (i + 1) + "  —  " + photos.length,
          48,
          98,
        );
        ctx.font = "bold 58px system-ui";
        ctx.fillText(title, 48, h - 190, w - 96);
        ctx.font = "32px system-ui";
        ctx.fillText(photos[i].body.slice(0, 56), 48, h - 118, w - 96);
        ctx.fillRect(48, h - 60, ((w - 96) * time) / images.length, 5);
        requestAnimationFrame(step);
      }
      step(begin);
    } catch {
      session.current?.stream.getTracks().forEach((t) => t.stop());
      session.current = null;
      set("Création vidéo indisponible sur ce navigateur.");
    }
  }
  return (
    <section className="story">
      <h3>Temps forts · {photos.length} / 10 photos</h3>
      <p>
        Choisis les photos approuvées à inclure dans ton film. Seules les dix
        premières sélections sont retenues.
      </p>
      <fieldset disabled={!!url || status.startsWith("Préparation")}>
        <legend>Format</legend>
        <button aria-pressed={!cinema} onClick={() => wide(false)}>
          Story · 9∶16
        </button>
        <button aria-pressed={cinema} onClick={() => wide(true)}>
          Cinéma · 16∶9
        </button>
        <div className="highlights">
          {available.map((p, i) => (
            <button
              type="button"
              key={i}
              aria-pressed={photos.includes(p)}
              aria-label={"Photo " + (i + 1) + " " + p.body}
              onClick={() =>
                hide((prev) =>
                  prev.includes(p.picture!)
                    ? prev.filter((x) => x !== p.picture)
                    : [...prev, p.picture!],
                )
              }
            >
              <img src={"data:image/jpeg;base64," + p.picture} alt="" />
              <span>
                {photos.includes(p)
                  ? photos.indexOf(p) + 1
                  : omit.includes(p.picture!)
                    ? "−"
                    : "…"}
              </span>
            </button>
          ))}
        </div>
      </fieldset>
      {url ? (
        <>
          <a
            download={"Eventy-" + (cinema ? "Cinema" : "Story") + "." + status}
            href={url}
          >
            Télécharger le film
          </a>
          <button
            onClick={() => {
              save("");
              set("");
            }}
          >
            Nouveau montage
          </button>
        </>
      ) : (
        <>
          <button
            onClick={create}
            disabled={!photos.length || status.startsWith("Préparation")}
          >
            Créer mon film sur cet appareil
          </button>
          <small role="status">{status}</small>
        </>
      )}
    </section>
  );
}
