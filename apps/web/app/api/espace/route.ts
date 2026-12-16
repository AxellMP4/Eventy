import { portal, isSlug } from "../../database";
const reply = (value: unknown, status = 200) =>
  Response.json(value, {
    status,
    headers: {
      "Cache-Control": "no-store,private",
      "X-Robots-Tag": "noindex,noarchive",
    },
  });
export async function POST(request: Request) {
  if (
    request.headers.get("content-type") !== "application/json" ||
    Number(request.headers.get("content-length")) > 450000
  )
    return reply(null, 400);
  const reader = request.body?.getReader();
  if (!reader) return reply(null, 400);
  const bytes = new Uint8Array(450000);
  let size = 0;
  try {
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      if (size + value.length > bytes.length) {
        await reader.cancel();
        return reply(null, 413);
      }
      bytes.set(value, size);
      size += value.length;
    }
    const { token, op, id, kind, body, media, format, starts, consent } =
      JSON.parse(new TextDecoder().decode(bytes.subarray(0, size)));
    if (
      typeof token !== "string" ||
      !/^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}){2}$/.test(token)
    )
      return reply(null, 400);
    if (op === "echo.request") {
      if (typeof body !== "string" || !/^([0-9a-f]{16}|cancel)$/.test(body))
        return reply(null, 400);
      await portal().query("select public.echo_request($1,$2)", [token, body]);
      return reply({ ok: true });
    }
    if (typeof op === "string" && op.startsWith("club.")) {
      const action = op.slice(5);
      const input: Record<string, string> = { op: action };
      if (
        ["cancel", "release", "claim", "confirm", "withdraw"].includes(action)
      ) {
        if (typeof id !== "string" || !isSlug(id)) return reply(null, 400);
        input.id = id;
      } else if (
        !["meet", "agree", "sing", "join", "share", "stamp", "read"].includes(
          action,
        )
      )
        return reply(null, 400);
      if (["agree", "join", "stamp"].includes(action)) {
        if (typeof id !== "string" || !isSlug(id)) return reply(null, 400);
        input.code = id;
      }
      if (["meet", "sing", "join", "share"].includes(action)) {
        if (
          typeof body !== "string" ||
          !body.trim() ||
          body.length > 160 ||
          consent !== true
        )
          return reply(null, 400);
        input.body = body.trim();
      }
      const result = await portal().query(
        "select public.eclipse_visit($1,$2::jsonb) as hub",
        [token, input],
      );
      return reply(result.rows[0].hub);
    }
    let params: Record<string, unknown> = { op };
    if (op === "add") {
      if (
        !["wall", "message", "moment", "capsule", "match"].includes(kind) ||
        typeof body !== "string" ||
        !body.trim() ||
        body.length > 420 ||
        consent !== true
      )
        return reply(null, 400);
      params = { op, kind, body: body.trim(), consent };
      if (kind === "capsule") {
        if (!Number.isFinite(starts)) return reply(null, 400);
        params.starts = starts;
      }
      if (media !== undefined) {
        if (
          !["moment", "wall", "capsule"].includes(kind) ||
          typeof media !== "string" ||
          media.length > 420000 ||
          ![
            "image/jpeg",
            "video/mp4",
            "audio/mp4",
            "video/webm",
            "audio/webm",
          ].includes(format)
        )
          return reply(null, 400);
        params.media = media;
        params.format = format;
      }
    } else if (["reserve", "remove", "media"].includes(op)) {
      if (typeof id !== "string" || !isSlug(id)) return reply(null, 400);
      params.id = id;
    } else if (op !== "read") return reply(null, 400);
    const { rows } = await portal().query(
      "select public.aura_visit($1,$2::jsonb) as hub",
      [token, params],
    );
    return reply(rows[0].hub);
  } catch {
    return reply(null, 403);
  }
}
