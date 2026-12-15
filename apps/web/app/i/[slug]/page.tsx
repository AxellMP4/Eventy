import { notFound } from "next/navigation";
import Invitation, { type EventDetails } from "../../Invitation";
import { isSlug, portal } from "../../database";

export const dynamic = "force-dynamic";

export default async function Page({
  params,
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  if (!isSlug(slug)) notFound();
  const { rows } = await portal().query<EventDetails>(
    "select *,public.invitation_look($1) as look from public.invitation_site($1) cross join public.site_art($1) cross join public.invitation_design($1)",
    [slug],
  );
  if (!rows[0]) notFound();
  return <Invitation key={slug} event={rows[0]} slug={slug} />;
}
