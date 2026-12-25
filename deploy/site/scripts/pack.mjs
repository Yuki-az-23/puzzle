/**
 * Packs the game's big files for the Worker (src/site.ts, servePacked):
 *
 *   node scripts/pack.mjs dist/play/index.wasm dist/play/index.pck
 *
 * writes <file>.br (Brotli, strongest setting) and <file>.gz (for a browser
 * that takes no Brotli) next to each file, checks that both unpack to the
 * file, and then removes the file itself: the engine's plain copy is over
 * Cloudflare's 25 MiB limit for one static file. The strongest Brotli takes
 * about a minute for the engine. It is done once per build, and every player
 * loads less.
 */
import { readFile, rm, writeFile } from "node:fs/promises";
import { promisify } from "node:util";
import { brotliCompress, brotliDecompress, constants, gunzip, gzip } from "node:zlib";

const files = process.argv.slice(2);
if (files.length === 0) {
  console.error("pack: name at least one file");
  process.exit(1);
}

const mb = (bytes) => (bytes / 1e6).toFixed(2) + " MB";

async function pack(file) {
  const plain = await readFile(file);
  const [br, gz] = await Promise.all([
    promisify(brotliCompress)(plain, {
      params: {
        [constants.BROTLI_PARAM_QUALITY]: constants.BROTLI_MAX_QUALITY,
        [constants.BROTLI_PARAM_LGWIN]: constants.BROTLI_MAX_WINDOW_BITS,
        [constants.BROTLI_PARAM_SIZE_HINT]: plain.length,
      },
    }),
    promisify(gzip)(plain, { level: 9 }),
  ]);
  const [fromBr, fromGz] = await Promise.all([promisify(brotliDecompress)(br), promisify(gunzip)(gz)]);
  if (!plain.equals(fromBr) || !plain.equals(fromGz)) throw new Error(`${file} does not unpack to itself`);
  await Promise.all([writeFile(file + ".br", br), writeFile(file + ".gz", gz)]);
  await rm(file);
  console.log(`pack: ${file.split("/").pop()} ${mb(plain.length)} -> br ${mb(br.length)}, gz ${mb(gz.length)}`);
}

await Promise.all(files.map(pack));
