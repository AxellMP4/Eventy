"use server";
import { isSlug, portal } from "./database";
import { createHmac } from "node:crypto";
import { isIP } from "node:net";
import { headers } from "next/headers";

async function sourceKey(slug: string) {
  // Activer uniquement avec un en-tête écrasé par le proxy de confiance.
  const header = process.env.PORTAL_IP_HEADER;
  if (!header) return null;
  const secret = process.env.PORTAL_RATE_SECRET;
  const ip = (await headers()).get(header)?.trim();
  if (!secret || secret.length < 32 || !ip || !isIP(ip)) {
    throw Error("Configuration de limitation invalide");
  }
  return createHmac("sha256", secret)
    .update(slug.toLowerCase() + ":" + ip)
    .digest("hex");
}

export async function requestSeat(slug: string, data: FormData) {
  if (typeof slug !== "string" || !isSlug(slug) || !(data instanceof FormData))
    return "Demande invalide.";
  const field = (name: string) => {
    const item = data.get(name);
    return typeof item === "string" ? item.trim() : "";
  };
  const first = field("first"),
    last = field("last");
  const phone = field("phone")
    .replace(/[ ().-]/g, "")
    .replace(/^0([1-9]\d{8})$/, "+33$1");
  if (
    field("website") ||
    field("phone").length > 25 ||
    !first ||
    !last ||
    first.length > 64 ||
    last.length > 64
  )
    return "Vérifiez votre prénom et votre nom.";
  if (!/^\+[1-9]\d{7,14}$/.test(phone))
    return "Indiquez un numéro français à 10 chiffres ou un numéro avec son indicatif international.";
  const email = field("email").toLowerCase(),
    answer = [
      field("answer"),
      ...["Repas", "Allergies", "Transport", "Hébergement"].map((k) => {
        const value = field("echo-" + k);
        return value ? k + " · " + value : "";
      }),
    ]
      .filter(Boolean)
      .join("\n"),
    prompt = field("prompt");
  const extra = field("companions") || "0",
    attendance = field("attendance");
  if (
    email &&
    (email.length > 254 || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email))
  )
    return "Vérifiez votre adresse e-mail.";
  if (
    !/^(?:[0-9]|10)$/.test(extra) ||
    answer.length > 300 ||
    prompt.length > 140 ||
    !["", "yes", "no"].includes(attendance)
  )
    return "Vérifiez votre réponse et le nombre d’accompagnants.";
  try {
    await portal().query("select public.respond_to_site($1,$2,$3,$4,$5,$6)", [
      slug,
      first,
      last,
      phone,
      await sourceKey(slug),
      {
        email,
        receipt: field("receipt"),
        answer,
        prompt,
        companions: Number(extra),
        ...(attendance ? { absent: attendance === "no" } : {}),
      },
    ]);
    return null;
  } catch (error) {
    if (error instanceof Error && error.message === "invalid_fields")
      return "Les options du formulaire ont changé. Actualisez la page et vérifiez vos réponses.";
    if (error instanceof Error && error.message === "rate_limited")
      return "Trop de demandes rapprochées. Réessayez dans une minute.";
    return error instanceof Error && error.message === "registration_closed"
      ? "Les demandes sont fermées."
      : "Impossible de confirmer la réception. Réessayez dans un instant.";
  }
}
export async function responseState(key: string) {
  if (typeof key !== "string" || !/^[a-f0-9]{64}$/.test(key))
    return "Suivi indisponible.";
  const { rows } = await portal().query(
    "select public.response_state($1) as state,public.echo_priority($1) as priority",
    [key],
  );
  if (rows[0]?.priority)
    return (
      "Votre demande est prioritaire jusqu’à " +
      new Date(Number(rows[0].priority) * 1000).toLocaleTimeString("fr-FR", {
        timeZone: "Europe/Paris",
        timeStyle: "short",
      }) +
      " (Paris). Seul un billet confirmé donne accès."
    );
  const labels: Record<string, string> = {
    accepted: "Acceptée · seul le billet personnel donne accès.",
    declined: "Demande refusée.",
    absent: "Absence enregistrée.",
    revoked: "Billet révoqué.",
  };
  return (
    labels[rows[0].state] ??
    "En attente ou suivi indisponible. En cas de doublon, contactez l’organisateur."
  );
}
export async function amend(slug: string, key: string, choice: number) {
  if (
    typeof slug !== "string" ||
    !isSlug(slug) ||
    typeof key !== "string" ||
    !/^[a-f0-9]{64}$/.test(key) ||
    !Number.isInteger(choice) ||
    choice < -1 ||
    choice > 100
  )
    return "Réponse incorrecte.";
  const { rows } = await portal().query(
    "select public.amend_response($1,$2,$3,$4) as ok",
    [key, slug, Math.max(0, choice), choice === -1],
  );
  return rows[0].ok
    ? "Réponse modifiée."
    : "Réponse inchangée ou déjà traitée. Contactez l’organisateur si nécessaire.";
}
