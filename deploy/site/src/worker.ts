/**
 * Entry module of the equilibrium-site Worker (wrangler.jsonc "main").
 * Only the default export lives here; the rules are in src/site.ts.
 */
import { handle, type Env } from "./site";

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    // The context lets a public file be stored in the edge cache after the answer is sent.
    return handle(request, env, ctx);
  },
} satisfies ExportedHandler<Env>;
