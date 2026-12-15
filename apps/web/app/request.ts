"use server";
import { isSlug, portal } from "./database";

export async function requestSeat(slug: string, data: FormData) {
  const field = (name: string) => String(data.get(name) ?? "").trim();
  const first = field("first"),
    last = field("last");
  const phone = field("phone")
    .replace(/[ ().-]/g, "")
    .replace(/^0([1-9]\d{8})$/, "+33$1");
  if (
    !isSlug(slug) ||
    field("website") ||
    !first ||
    !last ||
    first.length > 64 ||
    last.length > 64
  )
    return "Vérifiez votre prénom et votre nom.";
  if (!/^\+[1-9]\d{7,14}$/.test(phone))
    return "Indiquez un numéro français à 10 chiffres ou un numéro avec son indicatif international.";
  try {
    await portal().query("select public.request_seat($1,$2,$3,$4)", [
      slug,
      first,
      last,
      phone,
    ]);
    return null;
  } catch (error) {
    return error instanceof Error && error.message === "registration_closed"
      ? "Les demandes sont fermées."
      : "Impossible de confirmer la réception. Réessayez dans un instant.";
  }
}
