import Collection from "../Collection";
import catalog from "./TicketThemes.json";
export type MemoryTicket = {
  status: "used";
  stamp?: string;
  edition?: string;
  dedication?: string;
  event?: string;
  style?: number;
  art?: number;
  hue?: number;
  tint?: number;
};
export default function Souvenir({ ticket: t }: { ticket: MemoryTicket }) {
  const theme = catalog.styles[t.style ?? 0] ?? catalog.styles[0];
  const art = t.art ?? -1;
  const time =
    t.stamp &&
    new Date(t.stamp).toLocaleString("fr-FR", {
      dateStyle: "medium",
      timeStyle: "short",
      timeZone: "Europe/Paris",
    });
  return (
    <div className="keepsake">
      <div
        className="memory-paper"
        style={{ backgroundColor: "#" + theme.base }}
      >
        <div
          className="memory-art"
          style={{
            backgroundImage:
              "url(" +
              (art === 39
                ? "/landscapes/live.svg"
                : art >= 0 && art < 300
                  ? "/landscapes/" + art + ".svg"
                  : "/nuit.svg") +
              ")",
            filter: "hue-rotate(" + (t.hue ?? 0) + "deg)",
          }}
        />
        <div className="memory-text">
          <small>🦅 EVENTY · {t.edition || "SOUVENIR"}</small>
          <h1>{t.event || "Votre soirée"}</h1>
          <div className="validated">Entrée validée</div>
          <strong>{time}</strong>
        </div>
        <div className="torn" aria-hidden="true">
          ✧
        </div>
      </div>
      <Collection ticket={t} />
      <p>Billet déjà utilisé. Ce souvenir ne permet pas de rentrer.</p>
    </div>
  );
}
