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
    answer = field("answer"),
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
