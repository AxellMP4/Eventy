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
  try {
    await portal().query("select public.request_seat($1,$2,$3,$4,$5)", [
      slug,
      first,
      last,
      phone,
      await sourceKey(slug),
    ]);
    return null;
  } catch (error) {
    if (error instanceof Error && error.message === "rate_limited")
      return "Trop de demandes rapprochées. Réessayez dans une minute.";
    return error instanceof Error && error.message === "registration_closed"
      ? "Les demandes sont fermées."
      : "Impossible de confirmer la réception. Réessayez dans un instant.";
  }
}
