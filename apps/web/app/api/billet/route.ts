import { portal } from "../../database";
import QRCode from "qrcode";
import { createHash } from "node:crypto";

const headers = {
  "Cache-Control": "private, no-store",
  "X-Robots-Tag": "noindex, noarchive",
};
const reply = (data: unknown, status = 200) =>
  Response.json(data, { headers, status });

export async function POST(request: Request) {
  // Le fragment du lien reste en dehors des URL envoyées au serveur.
  if (
    request.headers.get("content-type") !== "application/json" ||
    Number(request.headers.get("content-length")) > 150
  )
    return reply({ status: "invalid" }, 400);
  const reader = request.body?.getReader();
  if (!reader) return reply({ status: "invalid" }, 400);
  const bytes = new Uint8Array(150);
  let length = 0;
  let token: unknown;
  try {
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      if (value.length > bytes.length - length) {
        await reader.cancel();
        return reply({ status: "invalid" }, 413);
      }
      bytes.set(value, length);
      length += value.length;
    }
    token = JSON.parse(new TextDecoder().decode(bytes.subarray(0, length)));
  } catch {
    return reply({ status: "invalid" }, 400);
  }
  if (
    typeof token !== "string" ||
    !/^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}){2}$/.test(token)
  )
    return reply({ status: "invalid" }, 400);
  try {
    // Pendant le zoom, recontrôler le jeton sans retransmettre la photo ni le QR.
    const compact = request.headers.get("X-Eventy-Status") === "only";
    const query = compact
      ? "with checked as materialized (select public.personal_ticket($1) as t) select case when t->>'status'='active' then jsonb_build_object('status','active','summary',true,'seats',t->'seats','end',t->'end') else t end as ticket from checked"
      : "select public.personal_ticket($1) as ticket";
    const {
      rows: [{ ticket }],
    } = await portal().query(query, [token]);
    if (!ticket) return reply({ status: "invalid" }, 404);
    if (compact && ticket.status === "active") return reply(ticket);
    if (ticket.status === "used") {
      const { stamp, event, style, tint, art, hue, edition, dedication } =
        ticket;
      return reply({
        status: "used",
        edition,
        dedication,
        stamp,
        event,
        style,
        tint,
        art,
        hue,
      });
    }
    if (ticket.status !== "active") return reply({ status: ticket.status });
    return reply({
      ...ticket,
      // Repère visuel court uniquement. Le contrôle utilise toujours le QR entier.
      reference: String(
        createHash("sha256").update(token).digest().readUInt16BE(0) % 10000,
      ).padStart(4, "0"),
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
