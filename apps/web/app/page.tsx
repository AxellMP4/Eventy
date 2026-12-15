import Collection from "./Collection";
import Invitation from "./Invitation";

export const dynamic = "force-dynamic";

export default function Home() {
  if (process.env.DEMO_MODE !== "true")
    return (
      <section>
        <h1>Invitation privée</h1>
        <p>Ouvrez le lien personnellement partagé par l’organisateur.</p>
        <Collection />
      </section>
    );
  return (
    <>
      <div className="banner">Eventy · Démonstration · Événement fictif</div>
      <Invitation
        event={{
          name: "Nuit Bleue",
          venue: "Le Belvédère, Paris",
          starts_at: new Date("2027-06-19T20:30:00+02:00"),
          is_open: true,
        }}
      />
    </>
  );
}
