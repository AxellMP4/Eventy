import { portal } from "../../database";
export const dynamic = "force-dynamic";
export async function GET() {
  let ready = false;
  try {
    await portal().query("select 1");
    ready = true;
  } catch {}
  return Response.json(
    { service: "eventy", ready },
    { status: ready ? 200 : 503, headers: { "Cache-Control": "no-store" } },
  );
}
