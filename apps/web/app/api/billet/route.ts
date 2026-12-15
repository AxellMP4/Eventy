import { portal } from "../../database";
import QRCode from "qrcode";

const headers = { "Cache-Control": "private, no-store" };
const reply = (data: unknown, status = 200) =>
  Response.json(data, { headers, status });

export async function POST(request: Request) {
  // Le fragment du lien reste en dehors des URL envoyées au serveur.
  if (
    request.headers.get("content-type") !== "application/json" ||
    Number(request.headers.get("content-length")) > 150
  )
    return reply({ status: "invalid" }, 400);
  const token: unknown = await request.json().catch(() => null);
  if (
    typeof token !== "string" ||
    !/^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}){2}$/.test(token)
  )
    return reply({ status: "invalid" }, 400);
  try {
    const {
      rows: [{ ticket }],
    } = await portal().query("select public.personal_ticket($1) as ticket", [
      token,
    ]);
    if (!ticket) return reply({ status: "invalid" }, 404);
    if (ticket.status !== "active") return reply({ status: ticket.status });
    return reply({
      ...ticket,
      qr: await QRCode.toDataURL(token, {
        margin: 4,
        width: 512,
        errorCorrectionLevel: "M",
      }),
    });
  } catch {
    return reply({ status: "unavailable" }, 503);
  }
}
