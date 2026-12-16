import "server-only";
import { env } from "cloudflare:workers";
import { Client, type QueryResultRow } from "pg";
export { isSlug } from "./slug";

// Hyperdrive gère le pool distant. Aucune socket n’est partagée entre requêtes.
export function portal() {
  return {
    async query<Row extends QueryResultRow = QueryResultRow>(
      text: string,
      values?: unknown[],
    ) {
      const client = new Client({
        connectionString: env.HYPERDRIVE.connectionString,
        connectionTimeoutMillis: 4000,
        query_timeout: 5500,
      });
      try {
        await client.connect();
        return await client.query<Row>(text, values);
      } finally {
        await client.end().catch(() => undefined);
      }
    },
  };
}
