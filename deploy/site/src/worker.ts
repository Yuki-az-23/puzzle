/**
 * Entry module of the equilibrium-site Worker (wrangler.jsonc "main").
 * Only the default export lives here; the rules are in src/site.ts.
 */
import { handle, type Env } from "./site";

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    return handle(request, env);
  },
} satisfies ExportedHandler<Env>;
