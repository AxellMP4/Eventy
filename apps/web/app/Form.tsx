"use client";
import { useEffect, useRef, useState } from "react";
import { requestSeat, responseState, amend } from "./request";

export default function Form({
  slug,
  name,
  askEmail,
  rsvp,
  question,
  maxExtra = 0,
}: {
  slug?: string;
  name: string;
  askEmail?: boolean;
  rsvp?: boolean;
  question?: string;
  maxExtra?: number;
}) {
  const [step, setStep] = useState<"intro" | "form" | "done">("intro");
  const [receipt, setReceipt] = useState("");
  const [progress, setProgress] = useState("");
  const receiptKey = "eventy:receipt:" + slug;
  useEffect(() => {
    if (slug)
      try {
        const link = location.hash.match(/^#suivi=([a-f0-9]{64})$/);
        setReceipt(link?.[1] ?? sessionStorage.getItem(receiptKey) ?? "");
      } catch {}
  }, [slug, receiptKey]);
  const tracker = receipt && (
    <div className="receipt">
      <button
        type="button"
        className="back"
        onClick={async () => {
          try {
            setProgress(await responseState(receipt));
          } catch {
            setProgress("Suivi indisponible");
          }
        }}
      >
        Suivre ma demande
      </button>
      <details>
        <summary>Mon lien privé et ma réponse</summary>
        <p>
          Ce lien permet de modifier la réponse avant acceptation. Gardez-le
          pour vous.
        </p>
        <button
          type="button"
          className="back"
          onClick={async () => {
            try {
              await navigator.clipboard.writeText(
                location.origin + location.pathname + "#suivi=" + receipt,
              );
              setProgress("Lien privé copié.");
            } catch {
              setProgress("Copie indisponible.");
            }
          }}
        >
          Copier mon lien
        </button>
        {slug && (rsvp || maxExtra > 0) && (
          <form
            onSubmit={async (e) => {
              e.preventDefault();
              const choice = Number(
                new FormData(e.currentTarget).get("choice"),
              );
              try {
                setProgress(await amend(slug, receipt, choice));
              } catch {
                setProgress("Modification indisponible.");
              }
            }}
          >
            <select
              aria-label="Ma réponse"
              name="choice"
              required
              defaultValue=""
            >
              <option value="" disabled>
                Modifier ma réponse
              </option>
              {Array.from({ length: maxExtra + 1 }, (_, i) => (
                <option key={i} value={i}>
                  Présent · {i + 1} place(s)
                </option>
              ))}
              {rsvp && <option value="-1">Absent</option>}
            </select>
            <button>Confirmer ma réponse</button>
          </form>
        )}
      </details>
      <p role="status">{progress}</p>
    </div>
  );
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [absent, setAbsent] = useState(false);
  const demo = !slug;
  const [profile, setProfile] = useState({
    first: "",
    last: "",
    phone: "",
    companions: 0,
  });
  const ready = [
    profile.first.trim(),
    profile.last.trim(),
    profile.phone.replace(/\D/g, "").length >= 8,
  ].filter(Boolean).length;
  function preview(form: HTMLFormElement) {
    const data = new FormData(form);
    setProfile({
      first: String(data.get("first") || ""),
      last: String(data.get("last") || ""),
      phone: String(data.get("phone") || ""),
      companions: Number(data.get("companions") || 0),
    });
  }
  const [offline, setOffline] = useState(false);
  const title = useRef<HTMLHeadingElement>(null);
  const opener = useRef<HTMLButtonElement>(null);
  const opened = useRef(false);
  useEffect(() => {
    const update = () => setOffline(!navigator.onLine);
    update();
    window.addEventListener("online", update);
    window.addEventListener("offline", update);
    return () => {
      window.removeEventListener("online", update);
      window.removeEventListener("offline", update);
    };
  }, []);
  useEffect(() => {
    if (step === "intro") {
      if (opened.current) opener.current?.focus();
    } else {
      opened.current = true;
      title.current?.focus();
    }
  }, [step]);
  if (step === "done")
    return (
      <section role="status" className="answer-confirmed">
        <div className="portrait" aria-hidden="true">
          ✓
        </div>
        <h2 tabIndex={-1} ref={title}>
          {demo
            ? "Demande simulée"
            : absent
              ? "Réponse reçue"
              : "Demande reçue"}
        </h2>
        <strong>{name}</strong>
        <p>
          {absent
            ? "Merci d’avoir prévenu l’organisateur. Aucun billet n’est délivré pour une absence."
            : "Votre demande reste en attente de validation par l’organisateur. Seul un billet personnel permettra d’entrer."}
        </p>
        {!demo && (
          <p className="note">
            Une seule réponse par numéro. Pour la modifier, contactez
            l’organisateur.
          </p>
        )}
        {tracker}
        {demo && (
          <button onClick={() => setStep("intro")}>Revoir l’invitation</button>
        )}
      </section>
    );
  if (step === "intro")
    return (
      <>
        {tracker}
        <button
          ref={opener}
          className="respond"
          onClick={() => {
            setProfile({
              first: demo ? "Camille" : "",
              last: demo ? "Martin" : "",
              phone: demo ? "0639980001" : "",
              companions: 0,
            });
            setStep("form");
          }}
        >
          Répondre à l’invitation <span aria-hidden>→</span>
        </button>
        <p className="note">
          L’organisateur examine chaque demande avant de délivrer un billet.
        </p>
      </>
    );
  return (
    <form
      onInput={(e) => preview(e.currentTarget)}
      onChange={(e) => preview(e.currentTarget)}
      aria-busy={busy}
      aria-labelledby="guest-heading"
      onSubmit={async (e) => {
        e.preventDefault();
        if (busy || (offline && !demo)) return;
        const data = new FormData(e.currentTarget);
        setBusy(true);
        setError("");
        try {
          const key = slug
            ? Array.from(crypto.getRandomValues(new Uint8Array(32)), (b) =>
                b.toString(16).padStart(2, "0"),
              ).join("")
            : "";
          data.set("receipt", key);
          const problem = slug ? await requestSeat(slug, data) : null;
          if (problem) setError(problem);
          else {
            if (slug && !receipt) {
              setReceipt(key);
              try {
                sessionStorage.setItem(receiptKey, key);
              } catch {}
            }
            setStep("done");
          }
        } catch {
          setError("Connexion interrompue. Vérifiez le réseau et réessayez.");
        } finally {
          setBusy(false);
        }
      }}
    >
      <h2 tabIndex={-1} ref={title} id="guest-heading">
        Votre réponse
      </h2>
      <div className="guest-draft">
        <div className="portrait" aria-hidden="true">
          {(
            profile.first.trim().slice(0, 1) + profile.last.trim().slice(0, 1)
          ).toUpperCase() || "🦅"}
        </div>
        <div>
          <strong>
            <span key={profile.first} className="e-name">
              {[profile.first, profile.last].join(" ").trim() || "Votre profil"}
            </span>
          </strong>
          <small>
            {absent
              ? "Absence"
              : profile.companions > 0
                ? "Groupe de " + (1 + profile.companions)
                : "1 personne"}{" "}
            · {ready}/3 champs remplis
          </small>
        </div>
        <div className="draft-line">
          <div style={{ width: (ready * 100) / 3 + "%" }} />
        </div>
      </div>
      <fieldset disabled={busy}>
        {rsvp && (
          <label>
            Votre réponse
            <select
              name="attendance"
              value={absent ? "no" : "yes"}
              onChange={(event) => setAbsent(event.target.value === "no")}
            >
              <option value="yes">Je souhaite participer</option>
              <option value="no">Je ne pourrai pas venir</option>
            </select>
          </label>
        )}
        <div className="pair">
          <label>
            Prénom
            <input
              name="first"
              autoComplete="given-name"
              maxLength={64}
              required
              defaultValue={demo ? "Camille" : ""}
              readOnly={demo}
            />
          </label>
          <label>
            Nom
            <input
              name="last"
              autoComplete="family-name"
              maxLength={64}
              required
              defaultValue={demo ? "Martin" : ""}
              readOnly={demo}
            />
          </label>
        </div>
        <label>
          Téléphone
          <input
            type="tel"
            name="phone"
            autoComplete="tel"
            placeholder="06 00 00 00 00"
            required
            maxLength={25}
            minLength={8}
            defaultValue={demo ? "06 39 98 00 01" : ""}
            readOnly={demo}
          />
        </label>
        {askEmail && (
          <label>
            Adresse e-mail (facultatif)
            <input
              type="email"
              name="email"
              autoComplete="email"
              maxLength={254}
            />
          </label>
        )}
        {!absent && maxExtra > 0 && (
          <label>
            Accompagnants
            <select name="companions">
              {Array.from({ length: maxExtra + 1 }, (_, n) => (
                <option key={n} value={n}>
                  {n === 0 ? "Je viens seul(e)" : String(n)}
                </option>
              ))}
            </select>
            <small>
              Un seul billet pour tout le groupe. Vous devrez entrer ensemble.
            </small>
          </label>
        )}
        {question && (
          <>
            <input type="hidden" name="prompt" value={question} />
            <label>
              {question} (facultatif)
              <input name="answer" maxLength={300} />
            </label>
          </>
        )}
        <input
          name="website"
          type="text"
          hidden
          tabIndex={-1}
          autoComplete="off"
        />
        <p className="note">
          {demo
            ? "Identité fictive. Aucune donnée transmise."
            : "Prénom, nom et téléphone obligatoires. L’organisateur utilise ces informations pour gérer les réponses et transmettre les billets. La suppression des fiches par l’organisateur est prévue 30 jours après la fin de l’événement. Contactez-le pour corriger ou supprimer vos données."}
        </p>
      </fieldset>
      {error && <p role="alert">{error}</p>}
      {offline && !demo && (
        <p role="status">
          Hors ligne. Gardez cette page ouverte pour conserver la saisie et
          envoyez votre réponse une fois reconnecté.
        </p>
      )}
      <button disabled={busy || (offline && !demo)}>
        {busy
          ? "Envoi en cours…"
          : demo
            ? "Simuler la demande"
            : absent
              ? "Signaler mon absence"
              : "Envoyer ma demande"}
      </button>
      <button
        className="back"
        type="button"
        disabled={busy}
        onClick={() => {
          setStep("intro");
          setAbsent(false);
          setError("");
        }}
      >
        Retour
      </button>
    </form>
  );
}
