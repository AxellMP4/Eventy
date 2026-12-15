import { portal } from "../../database";
const reply = (data: unknown, status = 200) =>
  Response.json(data, {
    status,
    headers: {
      "Cache-Control": "no-store,private",
      "X-Robots-Tag": "noindex,noarchive",
    },
  });
export async function POST(request: Request) {
  if (
    request.headers.get("content-type") !== "application/json" ||
    Number(request.headers.get("content-length")) > 256
  )
    return reply(null, 400);
  try {
    const reader = request.body?.getReader();
    if (!reader) return reply(null, 400);
    let raw = "";
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      if (raw.length + value.length > 256) {
        await reader.cancel();
        return reply(null, 413);
      }
      raw += new TextDecoder().decode(value);
    }
    const { secret, kind } = JSON.parse(raw);
    if (
      typeof secret !== "string" ||
      !/^[a-f0-9]{64}$/.test(secret) ||
      !["tv", "widget"].includes(kind)
    )
      return reply(null, 400);
    const { rows } = await portal().query(
      "select public.display_feed($1,$2) as screen",
      [secret, kind],
    );
    return reply(rows[0].screen);
  } catch {
    return reply(null, 503);
  }
}
