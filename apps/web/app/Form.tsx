"use client";
import { useState } from "react";
import { requestSeat } from "./request";

export default function Form({ slug }: { slug?: string }) {
  const [step, setStep] = useState<"intro" | "form" | "done">("intro");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const demo = !slug;
  if (step === "done")
    return (
      <section role="status">
        <h2>{demo ? "Demande simulée" : "Demande reçue"}</h2>
        <p>
          Votre demande reste en attente de validation par l’organisateur. Seul
          un billet personnel permettra d’entrer.
        </p>
        {demo && (
          <button onClick={() => setStep("intro")}>Revoir l’invitation</button>
        )}
      </section>
    );
  if (step === "intro")
    return (
      <>
        <button onClick={() => setStep("form")}>
          Répondre à l’invitation <span aria-hidden>→</span>
        </button>
        <p className="note">
          L’organisateur examine chaque demande avant de délivrer un billet.
        </p>
      </>
    );
  return (
    <form
      onSubmit={async (e) => {
        e.preventDefault();
        if (busy) return;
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
          : "Tous les champs sont obligatoires. L’organisateur utilise vos coordonnées pour examiner votre demande et vous transmettre le billet en cas d’accord."}
      </p>
      {error && <p role="alert">{error}</p>}
      <button disabled={busy}>
        {busy
          ? "Envoi en cours…"
          : demo
            ? "Simuler la demande"
            : "Envoyer ma demande"}
      </button>
      <button
        className="back"
        type="button"
        disabled={busy}
        onClick={() => {
          setStep("intro");
          setError("");
        }}
      >
        Retour
      </button>
    </form>
  );
}
