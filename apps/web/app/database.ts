import "server-only";
import { Pool, type PoolConfig } from "pg";
import certificate from "./supabase-ca.json";

// Trust the Supabase CA only for the managed pooler, never for other hosts.
// Pass explicit settings so pg's connection-string parser cannot override TLS.
function connection(value: string): PoolConfig {
  const url = new URL(value);
  if (!url.hostname.endsWith(".pooler.supabase.com")) {
    return { connectionString: value };
  }
  return {
    host: url.hostname,
    port: Number(url.port || 5432),
    database: decodeURIComponent(url.pathname.slice(1)),
    user: decodeURIComponent(url.username),
    password: decodeURIComponent(url.password),
    ssl: {
      ca: certificate.pem,
      rejectUnauthorized: true,
      servername: url.hostname,
    },
  };
}

let pool: Pool | undefined;
export function portal() {
  if (!process.env.PORTAL_DATABASE_URL) throw Error("Portail non configuré");
  if (pool) return pool;
  pool = new Pool({
    ...connection(process.env.PORTAL_DATABASE_URL),
    max: 4,
    connectionTimeoutMillis: 4000,
    statement_timeout: 5000,
  });
  // Un client inactif déconnecté par le pooler ne doit pas arrêter le serveur.
  pool.on("error", () =>
    console.warn("Eventy · connexion inactive interrompue"),
  );
  return pool;
}
export const isSlug = (slug: string) =>
  /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(slug);
