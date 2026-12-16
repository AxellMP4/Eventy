import catalog from "./TicketThemes.json";

export type ActiveTicket = {
  status: "active";
  look?: import("../Atmosphere").Look;
  category?: string;
  categoryTint?: number;
  event: string;
  start: string;
  end?: string;
  venue: string;
  name: string;
  practical?: string;
  program?: string;
  map_pin?: string;
  seats: number;
  single?: boolean;
  qr: string;
  reference?: string;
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
  const stage = !t.cover && art === 39;
  const image = stage
    ? "/landscapes/live.svg"
    : t.cover
      ? "data:image/jpeg;base64," + t.cover
      : art >= 0 && art < 300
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
  const parts = (t.label || "")
    .split("·")
    .map((p) => p.trim())
    .filter(Boolean);
  const gate = parts.find((p) => /^porte .+/i.test(p));
  const options = { timeZone: "Europe/Paris" };
  const when = new Date(t.start);
  const startDate = when.toLocaleDateString("fr-FR", {
    ...options,
    dateStyle: "long",
  });
  const startTime = when
    .toLocaleTimeString("fr-FR", { ...options, timeStyle: "short" })
    .replace(":", " h ");
  const finish = [
    "Original",
    "Aurora",
    "Titanium",
    "Pearl",
    "Carbon",
    "Gold Edition",
    "Frosted Glass",
    "Prism",
    "Vintage",
    "Obsidian",
    "Chrome",
    "Liquid Metal",
    "Diamond",
    "Satin Gold",
    "Black Card",
    "Frost",
    "Pearlescent",
    "Carbon",
    "Polaroid",
    "Aurora polaire",
    "Solar",
    "Vinyl",
    "Velvet",
    "Platine",
    "Or rose",
    "Argent liquide",
    "Opale",
    "Chrome noir",
    "Papier gaufré",
    "Métal brossé",
    "Titane",
    "Nacre",
    "Obsidienne",
    "Cristal",
  ].indexOf(t.look?.material ?? "Original");
  const color = t.category
    ? [
        "acdcff",
        "88eed8",
        "c3e6ab",
        "ffd39d",
        "ff9bc4",
        "ffdab8",
        "ffaf98",
        "f1e7da",
      ][t.categoryTint ?? 0]
    : t.look?.accent;
  return {
    finish,
    paint:
      [
        "ffffff",
        "63ffd6",
        "bac7d6",
        "ffe2fd",
        "586379",
        "ffd284",
        "d5faff",
        "fa91ff",
        "eebd8a",
        "8973cc",
        "cadbff",
        "d2ecff",
        "dfdeff",
        "f6c577",
        "44414d",
        "ddf1ff",
        "ffd9ef",
        "676780",
        "fcdfa7",
        "8ce7ce",
        "ff9e59",
        "bb9dff",
        "a55281",
        "e3eff7",
        "ffb2a1",
        "e0edff",
        "e4faff",
        "8f87aa",
        "f5e1c4",
        "ccd5de",
        "909ab3",
        "ffe6ef",
        "534c71",
        "beeeff",
      ][finish] ?? "ffffff",
    ...theme,
    stage,
    passDate: startDate + " · " + startTime,
    year: when.toLocaleDateString("fr-FR", { ...options, year: "2-digit" }),
    gate: gate?.slice(6).trim(),
    access:
      t.category || parts.filter((p) => p !== gate).join(" · ") || "Standard",
    stub: stage ? "#140d3a" : paper ? "#181627" : "#" + theme.base,
    highlight: stage ? "#321c70" : paper ? "#3a3545" : "#" + theme.base,
    text: "#" + (color || (paper ? theme.base : accent)),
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
