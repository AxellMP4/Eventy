"use client";
export default function ErrorPage({ reset }: { reset: () => void }) {
  return (
    <section>
      <h1>Connexion impossible</h1>
      <p>Vérifiez votre connexion ou réessayez plus tard.</p>
      <button onClick={reset}>Réessayer</button>
    </section>
  );
}
