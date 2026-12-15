import catalog from "./TicketThemes.json";

export type ActiveTicket = {
  status: "active";
  event: string;
  start: string;
  end?: string;
  venue: string;
  name: string;
  practical?: string;
  program?: string;
  map_pin?: string;
  seats: number;
  qr: string;
  art?: number;
  hue?: number;
  cover?: string;
  style?: number;
  tint?: number;
  radius?: number;
  tilt?: number;
  label?: string;
  foil?: boolean;
};

export function design(t: ActiveTicket) {
  const theme = catalog.styles[t.style ?? 0] ?? catalog.styles[0];
  const paper = ["rail", "paper"].includes(theme.layout);
  const ink = catalog.inks[(t.tint ?? 0) - 1];
  const accent = ink ? (paper ? ink.dark : ink.light) : theme.accent;
  const art = t.art ?? -1;
  const image = t.cover
    ? "data:image/jpeg;base64," + t.cover
    : art >= 0 && art < 72
      ? "/landscapes/" + art + ".svg"
      : "/nuit.svg";
  const format = (value: string, date: boolean) =>
    new Date(value).toLocaleString("fr-FR", {
      timeZone: "Europe/Paris",
      dateStyle: date ? "medium" : undefined,
      timeStyle: "short",
    });
  const day = (value: string) =>
    new Date(value).toLocaleDateString("fr-FR", { timeZone: "Europe/Paris" });
  return {
    ...theme,
    image,
    base: "#" + theme.base,
    accent: "#" + accent,
    ink: paper ? "#201e27" : "#ffffff",
    radius: t.radius ?? 25,
    date:
      format(t.start, true) +
      (t.end ? " – " + format(t.end, day(t.start) !== day(t.end)) : ""),
    places:
      t.seats > 1
        ? t.seats + " places · Entrez ensemble"
        : "1 place · Entrée unique",
  };
}
