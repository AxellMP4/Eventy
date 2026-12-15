import "server-only";
import { Pool } from "pg";

let pool: Pool | undefined;
export function portal() {
  if (!process.env.PORTAL_DATABASE_URL) throw Error("Portail non configuré");
  return (pool ??= new Pool({
    connectionString: process.env.PORTAL_DATABASE_URL,
    max: 4,
    connectionTimeoutMillis: 4000,
    statement_timeout: 5000,
  }));
}
export const isSlug = (slug: string) =>
  /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(slug);
