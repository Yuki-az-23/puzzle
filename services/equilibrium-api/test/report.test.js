// scripts/report.mjs against the real app on a local port (pg-mem database, or
// a real Postgres with TEST_DATABASE_URL; see test/db.js).

import { execFile } from "node:child_process";
import { randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import { serve } from "@hono/node-server";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";
import { closeAll, freshPool } from "./db.js";

const run = promisify(execFile);
const SCRIPT = fileURLToPath(new URL("../scripts/report.mjs", import.meta.url));
const ADMIN = "report-admin-token";
const EDGE = "report-edge";

let server;
let apiUrl;
let attemptId;
let testerId;

afterAll(closeAll);

beforeAll(async () => {
  const pool = await freshPool();
  const app = createApp({ pool, edgeSecret: EDGE, adminToken: ADMIN, log: () => {} });
  const tester = randomUUID();
  testerId = tester;
  await app.request("/events/attempt", {
    method: "POST",
    headers: { "content-type": "application/json", "x-edge-secret": EDGE },
    body: JSON.stringify({
      tester_id: tester,
      build: "t",
      platform: "web",
      detail: "detailed",
      attempts: [
        {
          client_id: randomUUID(), level: 2, attempt_no: 1, outcome: "win", stars: 3, score: 10,
          turns_played: 1, turns_total: 1, chaos: 12, hints_used: 0, rewinds_used: 0, lost_total: 0,
          time_total: 30, time_plan: 20, time_replay: 10, finished_at: "2026-11-19T10:00:00Z",
          turns: [{ wave: 1, layout: [{ type: "multiplier", cell: [2, 3], dir: 1 }], collected: 3, lost: 0, chaos_after: 12, losses: [] }],
        },
      ],
    }),
  });
  await app.request("/events/count", {
    method: "POST",
    headers: { "content-type": "application/json", "x-edge-secret": EDGE },
    body: JSON.stringify({ level: 1, outcome: "win", stars: 3, first_win: true, build: "t" }),
  });
  attemptId = (await pool.query("SELECT id FROM attempts")).rows[0].id;
  await new Promise((resolve) => {
    server = serve({ fetch: app.fetch, port: 0, hostname: "127.0.0.1" }, (info) => {
      apiUrl = `http://127.0.0.1:${info.port}`;
      resolve();
    });
  });
});

afterAll(() => new Promise((resolve) => server.close(resolve)));

const report = (args, env = {}) =>
  run(process.execPath, [SCRIPT, ...args], { env: { ...process.env, API_URL: apiUrl, ADMIN_TOKEN: ADMIN, ...env } });

describe("scripts/report.mjs", () => {
  it("prints the level and tester tables", async () => {
    const { stdout } = await report([]);
    expect(stdout).toContain("LEVELS");
    expect(stdout).toMatch(/^2\s+1\s+1\s+1\s+100%/m);
    expect(stdout).toContain("TESTERS (1)");
  });

  it("prints the anonymous level counts", async () => {
    const { stdout } = await report(["counts"]);
    expect(stdout).toContain("COUNTS");
    expect(stdout).toMatch(/^1\s+1\s+1\s+1\s+100%/m);
  });

  it("takes a date as the first counts argument for from, not as a build", async () => {
    const { stdout } = await report(["counts", "2000-01-01"]);
    expect(stdout).toMatch(/^1\s+1\s+1\s+1\s+100%/m);
    const none = await report(["counts", "2999-01-01"]);
    expect(none.stdout).not.toMatch(/^1\s+1\s+1\s+1\s+100%/m);
  });

  it("lists one tester's attempts with their ids", async () => {
    const { stdout } = await report(["attempts", testerId]);
    expect(stdout).toContain(`ATTEMPTS OF ${testerId} (1, newest first)`);
    expect(stdout).toContain(attemptId);
  });

  it("prints one attempt with its turns", async () => {
    const { stdout } = await report(["attempt", attemptId]);
    expect(stdout).toContain(`ATTEMPT ${attemptId}`);
    expect(stdout).toContain("multiplier@2,3>1");
  });

  it("fails with a wrong token", async () => {
    await expect(report(["levels"], { ADMIN_TOKEN: "wrong" })).rejects.toMatchObject({ code: 1 });
  });
});
