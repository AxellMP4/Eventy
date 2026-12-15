import QRCode from "qrcode";

export const metadata = { robots: { index: false, follow: false } };
export default async function Rehearsal() {
  const marker = "EVENTY-ESSAI-V1";
  const qr = await QRCode.toDataURL(marker, {
    width: 512,
    margin: 4,
    errorCorrectionLevel: "H",
  });
  return (
    <section className="ticket" data-essai={marker}>
      <header>Eventy · Démonstration</header>
      <h1>Essai du scanner</h1>
      <img
        src={qr}
        width={320}
        height={320}
        alt="QR de démonstration Eventy, sans droit d’entrée"
      />
      <p>
        Sur l’iPhone, ouvrez Réglages puis Essais sur cet iPhone. Scannez ce
        code deux fois.
      </p>
      <p className="note">Ce code ne donne accès à aucun événement.</p>
    </section>
  );
}
