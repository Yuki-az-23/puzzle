// Prints the CSP source for the landing page's one inline script:
//   'sha256-<base64>'
// Usage: node inline-script-hash.mjs <page.html>
// Fails (exit 1) unless the page has exactly one <script> element and it has
// no src, so a new script or an inline event handler cannot slip past the
// hash-only policy that build-site.sh writes into dist/index.html.
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";

const file = process.argv[2];
if (!file) {
  console.error("inline-script-hash: usage: node inline-script-hash.mjs <page.html>");
  process.exit(1);
}
const html = readFileSync(file, "utf8");
const scripts = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script\s*>/gi)];
if (scripts.length !== 1) {
  console.error(`inline-script-hash: expected exactly one <script> in ${file}, found ${scripts.length}`);
  process.exit(1);
}
if (/\bsrc\s*=/i.test(scripts[0][1])) {
  console.error(`inline-script-hash: the <script> in ${file} has a src; this check expects one inline script`);
  process.exit(1);
}
if (/\son[a-z]+\s*=/i.test(html.replace(/<script\b[\s\S]*?<\/script\s*>/gi, ""))) {
  console.error(`inline-script-hash: ${file} has an inline event handler (on...=), which the policy would block`);
  process.exit(1);
}
const digest = createHash("sha256").update(scripts[0][2], "utf8").digest("base64");
process.stdout.write(`'sha256-${digest}'\n`);
