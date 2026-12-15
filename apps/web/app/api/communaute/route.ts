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
    Number(request.headers.get("content-length")) > 100000
  )
    return reply(null, 400);
  const reader = request.body?.getReader();
  if (!reader) return reply(null, 400);
  const bytes = new Uint8Array(100000);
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
    const { token, op, kind, body, picture, choice, consent, id, revision } =
      JSON.parse(new TextDecoder().decode(bytes.subarray(0, size)));
    if (
      typeof token !== "string" ||
      !/^(?:[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}){2}$/.test(token) ||
      !["read", "add", "delete", "vote", "status", "join", "leave"].includes(op)
    )
      return reply(null, 400);
    if (
      ["delete", "vote"].includes(op) &&
      (typeof id !== "string" || !isSlug(id))
    )
      return reply(null, 400);
    if (op === "vote" && typeof choice !== "boolean") return reply(null, 400);
    if (
      op === "add" &&
      (![
        "photo",
        "lost",
        "meal",
        "song",
        "ride",
        "note",
        "friend",
        "rating",
      ].includes(kind) ||
        typeof body !== "string" ||
        !body.trim() ||
        body.length > 420 ||
        consent !== true)
    )
      return reply(null, 400);
    if (
      ["photo", "lost"].includes(kind) &&
      (typeof picture !== "string" ||
        !picture.startsWith("/9j/") ||
        picture.length > 95000)
    )
      return reply(null, 400);
    if (["status", "join", "leave"].includes(op)) {
      const { rows } = await portal().query(
        "select public.signature_session($1,$2) as value",
        [token, op],
      );
      return reply(rows[0].value);
    }
    const { rows } = await portal().query(
      "select public.portal_feed($1,$2::jsonb,$3) as feed",
      [
        token,
        { op, kind, body, picture, choice, consent, id },
        typeof revision === "string" ? revision.slice(0, 64) : "",
      ],
    );
    const feed = rows[0].feed;
    for (const entry of feed.entries ?? []) {
      if (entry.kind === "quiz") {
        if (typeof entry.vote === "boolean")
          entry.correct = entry.vote === (entry.amount === 1);
        delete entry.amount;
      }
    }
    return reply(feed);
  } catch {
    return reply(null, 403);
  }
}
