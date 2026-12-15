"use client";
import { useEffect, useRef, useState } from "react";
import { requestSeat } from "./request";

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
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [absent, setAbsent] = useState(false);
  const demo = !slug;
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
      <section role="status">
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
        {demo && (
          <button onClick={() => setStep("intro")}>Revoir l’invitation</button>
        )}
      </section>
    );
  if (step === "intro")
    return (
      <>
        <button ref={opener} onClick={() => setStep("form")}>
          Répondre à l’invitation <span aria-hidden>→</span>
        </button>
        <p className="note">
          L’organisateur examine chaque demande avant de délivrer un billet.
        </p>
      </>
    );
  return (
    <form
      aria-busy={busy}
      aria-labelledby="guest-heading"
      onSubmit={async (e) => {
        e.preventDefault();
        if (busy || (offline && !demo)) return;
        const data = new FormData(e.currentTarget);
        setBusy(true);
        setError("");
        try {
          const problem = slug ? await requestSeat(slug, data) : null;
          if (problem) setError(problem);
          else setStep("done");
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
