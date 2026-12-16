"use client";
import { ZoneMap } from "../Signature";
import Club from "./Club";
import AuraSpace from "./AuraSpace";
import { Live } from "./Live";
import { Program } from "../GuestExperience";
import Practical from "../Practical";
import { Story } from "../Pulse";
import { useEffect, useRef, useState } from "react";
import "./community.css";
type Item = {
  id: string;
  kind: string;
  body: string;
  picture?: string;
  visible: boolean;
  mine: boolean;
  yes: number;
  no: number;
  vote?: boolean;
  correct?: boolean;
};
const labels: Record<string, string> = {
  photo: "Album",
  meal: "Repas",
  ride: "Covoiturage",
  note: "Livre d’or",
  song: "DJ · Classement",
  lost: "Objets perdus et trouvés",
  challenge: "Défis photo",
  quiz: "Quiz",
  poll: "Sondages",
  gift: "Cadeaux",
  news: "Annonces",
  friend: "Entre amis",
  rating: "Mon avis",
  seat: "Ma place",
  award: "Awards",
};
async function photo(file: File, frame: string, title: string, color: string) {
  if (!file.type.startsWith("image/") || file.size > 15000000) throw Error();
  const bitmap = await createImageBitmap(file);
  const canvas = document.createElement("canvas");
  const scale = Math.min(1, 760 / Math.max(bitmap.width, bitmap.height));
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  const c = canvas.getContext("2d");
  if (!c) throw Error();
  c.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  if (frame !== "Original") {
    const w = canvas.width,
      h = canvas.height,
      r = Math.min(w, h) * 0.024;
    c.strokeStyle = color;
    c.lineWidth = r;
    c.strokeRect(0, 0, w, h);
    const band = frame === "Instantané" ? r * 5 : r * 3;
    c.fillStyle = frame === "Instantané" ? color : "#090716da";
    c.fillRect(0, h - band, w, band);
    c.fillStyle = frame === "Instantané" ? "#151124" : "#fff";
    c.textAlign = "center";
    c.textBaseline = "middle";
    c.font = "bold " + Math.round(r * 1.35) + "px system-ui";
    c.fillText("✦  " + title + "  ✦", w / 2, h - band / 2, w - r * 4);
    if (frame === "Galaxie") {
      c.fillStyle = color;
      for (let i = 1; i <= 13; i++)
        c.fillText("✧", (w * i) / 14, r * (1.9 + ((i * 7) % 5)));
    }
  }
  for (const q of [0.76, 0.6, 0.46, 0.32]) {
    const data = canvas.toDataURL("image/jpeg", q).split(",")[1];
    if (data.length <= 95000) return data;
  }
  throw Error();
}
function Memories({ title, posts }: { title: string; posts: Item[] }) {
  const [slide, setSlide] = useState(0),
    [running, play] = useState(false);
  const pages = posts.filter(
    (p) => p.visible && ["photo", "note"].includes(p.kind),
  );
  const active = pages[slide % pages.length];
  const [error, setError] = useState("");
  useEffect(() => {
    if (!running || matchMedia("(prefers-reduced-motion: reduce)").matches)
      return;
    const id = setInterval(() => {
      if (!document.hidden) setSlide((n) => n + 1);
    }, 4800);
    return () => clearInterval(id);
  }, [running]);
  async function share() {
    try {
      const canvas = document.createElement("canvas");
      canvas.width = 1080;
      canvas.height = 1350;
      const c = canvas.getContext("2d");
      if (!c) throw Error();
      const g = c.createLinearGradient(0, 0, 980, 1380);
      g.addColorStop(0, "#411c80");
      g.addColorStop(1, "#08142b");
      c.fillStyle = g;
      c.fillRect(0, 0, 1080, 1350);
      c.fillStyle = "#c7edff";
      c.font = "bold 32px system-ui";
      c.fillText("🦅  EVENTY   /   MEMORIES", 64, 97);
      c.fillStyle = "white";
      c.font = "bold 68px system-ui";
      c.fillText(title, 64, 205, 952);
      if (active.picture) {
        const image = new Image();
        image.src = "data:image/jpeg;base64," + active.picture;
        await image.decode();
        const k = Math.min(952 / image.width, 810 / image.height);
        c.drawImage(
          image,
          (1080 - image.width * k) / 2,
          246 + (810 - image.height * k) / 2,
          image.width * k,
          image.height * k,
        );
      }
      c.font = "42px system-ui";
      const lines: string[] = [""];
      for (const ch of active.body) {
        let i = lines.length - 1;
        if (ch === "\n" || c.measureText(lines[i] + ch).width > 935)
          lines.push(ch.trim());
        else lines[i] += ch;
      }
      const limit = active.picture ? 4 : 18;
      lines
        .slice(0, limit)
        .forEach((line, i) =>
          c.fillText(
            line + (i === limit - 1 && lines.length > limit ? "…" : ""),
            64,
            (active.picture ? 1100 : 305) + i * 54,
            945,
          ),
        );
      const blob = await new Promise<Blob | null>((resolve) =>
        canvas.toBlob(resolve, "image/png"),
      );
      if (!blob) throw Error();
      const file = new File([blob], "Eventy-Memories.png", {
        type: "image/png",
      });
      if (navigator.canShare?.({ files: [file] }))
        await navigator.share({ files: [file] });
      else {
        const link = document.createElement("a");
        link.href = URL.createObjectURL(file);
        link.download = file.name;
        link.click();
        setTimeout(() => URL.revokeObjectURL(link.href), 30000);
      }
    } catch (e) {
      if ((e as Error).name !== "AbortError")
        setError("Partage indisponible sur cet appareil.");
    }
  }
  if (!active) return <p>Les photos et messages approuvés apparaîtront ici.</p>;
  return (
    <div className="story">
      <small>
        🦅 EVENTY / MEMORIES · {(slide % pages.length) + 1} / {pages.length}
      </small>
      <h2>{title}</h2>
      <figure key={active.id}>
        {active.picture && (
          <img src={"data:image/jpeg;base64," + active.picture} alt="" />
        )}
        <figcaption>{active.body}</figcaption>
      </figure>
      <p>
        {pages.filter((p) => p.picture).length} photos ·{" "}
        {pages.filter((p) => !p.picture).length} messages
      </p>
      <button onClick={() => play(!running)}>
        {running ? "Pause" : "Diaporama"}
      </button>
      <button onClick={() => setSlide(slide + 1)}>Suivant</button>
      <button onClick={share}>Partager cette carte sans QR</button>
      {error}
    </div>
  );
}
export function Community({
  title,
  ended = false,
  used = false,
}: {
  title: string;
  ended?: boolean;
  used?: boolean;
}) {
  const [posts, set] = useState<Item[]>([]),
    [tab, select] = useState(ended ? "memories" : "news"),
    [error, fail] = useState(""),
    [busy, lock] = useState(false);
  const [signature, sign] = useState("");
  const [frame, setFrame] = useState("Original");
  const [camera, capture] = useState(false);
  const [color, tint] = useState("#ffe3b6");
  const [image, setImage] = useState(""),
    [body, write] = useState(""),
    [consent, agree] = useState(false);
  const revision = useRef("");
  const [eventTitle, setTitle] = useState(title);
  const [finished, setFinished] = useState(ended);
  const [guide, setGuide] = useState<{
    venue: string;
    program: string;
    pin: string;
    start: string;
    end: string;
    zones?: string;
  }>();
  const [thanks, thank] = useState("");
  const [expiry, expires] = useState("");
  const version = useRef(0),
    pending = useRef(false);
  async function run(op = "read", arg: Record<string, unknown> = {}) {
    if (pending.current || document.hidden) return;
    const stamp = ++version.current;
    const token = location.hash.slice(1);
    if (op !== "read") {
      pending.current = true;
      lock(true);
    }
    try {
      const res = await fetch("/api/communaute", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ token, op, revision: revision.current, ...arg }),
        cache: "no-store",
        signal: AbortSignal.timeout(15000),
      });
      if (stamp !== version.current || token !== location.hash.slice(1)) return;
      if (!res.ok) throw Error();
      const feed = await res.json();
      if (stamp !== version.current || token !== location.hash.slice(1)) return;
      if (feed.entries) set(feed.entries);
      setTitle(feed.title);
      if (/^[a-f0-9]{6}$/i.test(feed.accent)) tint("#" + feed.accent);
      setGuide(feed.guide);
      thank(feed.thanks || "");
      if (feed.ended && !revision.current) select("memories");
      setFinished(feed.ended);
      expires(new Date(feed.deadline).toLocaleDateString("fr-FR"));
      revision.current = feed.revision;
      fail("");
      if (op === "add") {
        write("");
        agree(false);
        setImage("");
      }
    } catch {
      if (stamp === version.current) {
        if (op === "read") {
          set([]);
          setGuide(undefined);
          revision.current = "";
        }
        fail(
          op === "read"
            ? "Espace privé indisponible."
            : "Modification non confirmée. Actualisez pour vérifier la disponibilité et les limites de l’album.",
        );
      }
    } finally {
      if (op !== "read") {
        pending.current = false;
        lock(false);
      }
    }
  }
  useEffect(() => {
    void run();
    const timer = setInterval(
      () => void run(),
      ["song", "quiz", "challenge"].includes(tab) ? 12000 : 90000,
    );
    return () => {
      clearInterval(timer);
    };
  }, [tab]);
  useEffect(
    () => () => {
      version.current++;
    },
    [],
  );
  function switchTo(k: string) {
    select(k);
    write("");
    agree(false);
    setImage("");
  }
  const options = finished
    ? ["memories", "lost", "photo", "note", "news", "award", "song", "rating"]
    : Object.keys(labels)
        .filter((k) => k !== "rating")
        .concat("memories");
  const entries = posts.filter((p) => p.kind === tab);
  if (["award", "song"].includes(tab)) entries.sort((a, b) => b.yes - a.yes);
  return (
    <section className="community">
      {!finished && <Live />}
      <Club ended={finished} />
      <AuraSpace
        compress={(file) => photo(file, "Original", eventTitle, "#fff")}
      />
      {guide && !finished && used && (
        <div className="onsite">
          <h2>Sur place</h2>
          {guide.zones && <ZoneMap text={guide.zones} />}
          <Program text={guide.program} start={guide.start} pin={guide.pin} />
          <Practical
            title={eventTitle}
            venue={guide.venue}
            pin={guide.pin}
            start={guide.start}
            end={guide.end}
          />
        </div>
      )}
      <h2>{finished ? thanks || "Merci d’avoir été là" : "Entre invités"}</h2>
      {!finished && posts.find((p) => p.kind === "seat") && (
        <details className="bulletin reveal">
          <summary>✦ Découvrir ma place</summary>
          <strong>{posts.find((p) => p.kind === "seat")?.body}</strong>
        </details>
      )}
      {expiry && (
        <small>Accès prévu jusqu’au {expiry}, sauf fermeture anticipée.</small>
      )}
      {tab !== "news" && posts.some((p) => p.kind === "news") && (
        <p
          className="bulletin echo-news"
          key={posts.find((p) => p.kind === "news")?.id}
        >
          {posts.find((p) => p.kind === "news")?.body}
        </p>
      )}
      <nav aria-label="Espace privé">
        {options.map((k) => (
          <button
            key={k}
            disabled={busy}
            aria-pressed={tab === k}
            onClick={() => switchTo(k)}
          >
            {labels[k] ?? "Memories"}
          </button>
        ))}
      </nav>
      {error && <p role="status">{error}</p>}
      {tab === "memories" ? (
        <>
          <Recap posts={posts} />
          <Memories title={eventTitle} posts={posts} />
          <Story title={eventTitle} posts={posts} />
        </>
      ) : (
        <>
          {(!finished || !["song", "ride", "friend", "meal"].includes(tab)) &&
            [
              "note",
              "photo",
              "lost",
              "meal",
              "ride",
              "song",
              "friend",
              "rating",
            ].includes(tab) && (
              <form
                key={tab}
                onSubmit={(e) => {
                  e.preventDefault();
                  void run("add", { kind: tab, body, picture: image, consent });
                }}
              >
                {tab === "rating" ? (
                  <select
                    aria-label="Note sur cinq"
                    required
                    value={body}
                    onChange={(e) => write(e.target.value)}
                  >
                    <option value="">Votre note</option>
                    {[1, 2, 3, 4, 5].map((n) => (
                      <option key={n} value={n}>
                        {n} / 5
                      </option>
                    ))}
                  </select>
                ) : (
                  <textarea
                    required
                    maxLength={420}
                    value={body}
                    onChange={(e) => write(e.target.value)}
                    aria-label={labels[tab]}
                    placeholder={
                      {
                        friend: "Mon pseudo et mon point de rendez-vous",
                        note: "Un mot pour la soirée…",
                        song: "Artiste et titre",
                        ride: "Départ, horaire et moyen de contact à partager",
                        photo: "Légende de la photo",
                        lost: "Perdu ou trouvé · description et lieu, sans coordonnées",
                        meal: "Préférences ou allergies à signaler",
                      }[tab as "note"]
                    }
                  />
                )}
                {(tab === "photo" || tab === "lost") && (
                  <>
                    {tab === "photo" && (
                      <label>
                        Photomaton · choisir avant la prise de vue
                        <select
                          value={frame}
                          onChange={(e) => {
                            setFrame(e.target.value);
                            setImage("");
                          }}
                        >
                          {["Original", "Instantané", "Galaxie", "Cinéma"].map(
                            (f) => (
                              <option key={f}>{f}</option>
                            ),
                          )}
                        </select>
                      </label>
                    )}
                    <label>
                      <input
                        type="checkbox"
                        checked={camera}
                        onChange={(e) => capture(e.target.checked)}
                      />
                      Utiliser la caméra avant
                    </label>
                    {frame === "Instantané" && tab !== "lost" && (
                      <label>
                        Signature de la photo
                        <input
                          maxLength={32}
                          placeholder="Facultatif · avant de prendre la photo"
                          value={signature}
                          onChange={(e) => {
                            sign(e.target.value);
                            setImage("");
                          }}
                        />
                      </label>
                    )}
                    <input
                      capture={camera ? "user" : undefined}
                      aria-label="Photo de la soirée"
                      type="file"
                      accept="image/*"
                      disabled={busy}
                      onChange={async (e) => {
                        const f = e.currentTarget.files?.[0];
                        setImage("");
                        if (!f) return;
                        lock(true);
                        try {
                          setImage(
                            await photo(
                              f,
                              tab === "lost" ? "Original" : frame,
                              frame === "Instantané" && signature.trim()
                                ? eventTitle + " · " + signature.trim()
                                : eventTitle,
                              color,
                            ),
                          );
                          fail("");
                        } catch {
                          fail("Sélectionnez une image plus petite.");
                        } finally {
                          lock(false);
                        }
                      }}
                    />
                    {image && (
                      <img
                        className="develop"
                        alt="Avant envoi"
                        src={"data:image/jpeg;base64," + image}
                      />
                    )}
                  </>
                )}
                <label>
                  <input
                    required
                    type="checkbox"
                    checked={consent}
                    onChange={(e) => agree(e.target.checked)}
                  />
                  {tab === "rating"
                    ? "Je partage ma note avec l’équipe organisatrice."
                    : tab === "meal"
                      ? "Je choisis de communiquer ces informations au propriétaire de l’événement uniquement."
                      : "J’autorise le partage avec les invités après modération" +
                        (["note", "photo"].includes(tab)
                          ? ", y compris sur le mur et les cartes souvenir partageables. J’ai l’accord des personnes concernées."
                          : ".")}
                </label>
                <small>
                  Retrait possible ici pendant l’ouverture de l’espace.
                  Nettoyage manuel prévu à J+30. Les copies déjà téléchargées
                  restent chez leurs destinataires.
                </small>
                <button
                  disabled={
                    busy ||
                    !consent ||
                    !body.trim() ||
                    (["photo", "lost"].includes(tab) && !image)
                  }
                >
                  {tab === "meal"
                    ? "Enregistrer mes préférences"
                    : "Soumettre à l’équipe"}
                </button>
              </form>
            )}
          {!entries.length && <p>Aucune publication pour le moment.</p>}
          {entries.map((p, i) => (
            <article key={p.id}>
              {tab === "song" && <strong>#{i + 1} · DJ</strong>}
              {tab === "challenge" && (
                <button
                  onClick={() => {
                    switchTo("photo");
                    write(("Défi · " + p.body).slice(0, 380));
                  }}
                >
                  Répondre dans le photomaton
                </button>
              )}
              {p.picture && (
                <img src={"data:image/jpeg;base64," + p.picture} alt="" />
              )}
              <p>{p.body}</p>
              {p.mine && !p.visible && !["seat", "rating"].includes(p.kind) && (
                <small>
                  {p.kind === "meal"
                    ? "Privé · propriétaire uniquement"
                    : "En attente de modération"}
                </small>
              )}
              {p.visible &&
                !finished &&
                ["song", "poll", "award", "quiz"].includes(tab) &&
                [true, false].map((choice) => (
                  <button
                    key={String(choice)}
                    disabled={busy}
                    aria-pressed={p.vote === choice}
                    onClick={() => run("vote", { id: p.id, choice })}
                  >
                    {tab === "quiz"
                      ? choice
                        ? "Vrai · " + p.yes
                        : "Faux · " + p.no
                      : tab === "song"
                        ? choice
                          ? "♥ " + p.yes
                          : "Passer · " + p.no
                        : choice
                          ? "Oui · " + p.yes
                          : "Non · " + p.no}
                  </button>
                ))}
              {tab === "quiz" && typeof p.correct === "boolean" && (
                <strong role="status">
                  {p.correct ? "Bonne réponse !" : "Essaie encore"}
                </strong>
              )}
              {tab === "gift" && (
                <button
                  disabled={busy || (!p.vote && p.yes > 0)}
                  onClick={() => run("vote", { id: p.id, choice: !p.vote })}
                >
                  {p.vote ? "Libérer" : p.yes ? "Réservé" : "Je m’en charge"}
                </button>
              )}
              {finished && ["song", "award"].includes(tab) && p.visible && (
                <small>★ {p.yes} votes favorables</small>
              )}
              {p.mine && p.kind !== "seat" && (
                <button
                  disabled={busy}
                  onClick={() => run("delete", { id: p.id })}
                >
                  Retirer
                </button>
              )}
            </article>
          ))}
        </>
      )}
      <button disabled={busy} onClick={() => run()}>
        Actualiser l’espace
      </button>
    </section>
  );
}

function Recap({ posts }: { posts: Item[] }) {
  const shared = posts.filter((p) => p.visible),
    photos = shared.filter((p) => p.kind === "photo" && p.picture);
  const best = shared
    .filter((p) => p.kind === "song" && p.yes > 0)
    .sort((a, b) => b.yes - a.yes)[0];
  const [focus, set] = useState<string>();
  const active = photos.find((p) => p.id === focus);
  return (
    <section className="recap">
      <h3>Eventy Recap</h3>
      <p>
        {photos.length} photos ·{" "}
        {shared.filter((p) => p.kind === "note").length} messages ·{" "}
        {shared.filter((p) => p.kind === "song").length} titres
      </p>
      {best && (
        <p>
          Le titre préféré · {best.body} ({best.yes} votes)
        </p>
      )}
      <div className="mosaic">
        {photos.map((p) => (
          <button
            key={p.id}
            onClick={() => set(p.id === focus ? undefined : p.id)}
            aria-pressed={p.id === focus}
          >
            <img
              alt={p.body}
              loading="lazy"
              src={"data:image/jpeg;base64," + p.picture}
            />
          </button>
        ))}
      </div>
      {active && (
        <figure key={active.id}>
          <img alt="" src={"data:image/jpeg;base64," + active.picture} />
          <figcaption>{active.body}</figcaption>
        </figure>
      )}
    </section>
  );
}
