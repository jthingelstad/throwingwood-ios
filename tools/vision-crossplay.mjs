// Browser half of CrossplayTests. Launch from an iOS checkout, with the web
// checkout, local site port, local Worker port and local peer port as arguments.
import { createServer } from "node:http";
import { createRequire } from "node:module";
import { resolve, join } from "node:path";
import { pathToFileURL } from "node:url";

const [webRoot, site, worker, peer, mode] = process.argv.slice(2);
if (mode && mode !== "--native-throw") throw Error("Unknown test mode");
const nativeThrows = mode === "--native-throw";
for (const value of [site, worker, peer]) {
  if (!/^\d+$/.test(value) || +value < 1 || +value > 65535) throw Error("Expected three local port numbers");
}
const fromWeb = (file) => pathToFileURL(join(resolve(webRoot), file));
const { chromium } = createRequire(fromWeb("package.json"))("playwright");
const { makePitchCode } = await import(fromWeb("src/net/pitch-client.js"));
const { played, sweep, swing } = await import(fromWeb("tests/game/browser.mjs"));
const { startPitchServer } = await import(fromWeb("tools/pitch-dev.mjs"));
const code = makePitchCode();
const browser = await chromium.launch({ channel: process.env.CHROME_CHANNEL || undefined });
const ctx = await browser.newContext({ viewport: { width: 1280, height: 768 } });
await ctx.route("**/*", route => {
  const url = new URL(route.request().url());
  return url.hostname === "127.0.0.1" ? route.continue() : route.abort();
});
await ctx.routeWebSocket("**/*", socket => {
  if (new URL(socket.url()).hostname === "127.0.0.1") socket.connectToServer();
  else socket.close();
});
await played(ctx);
await ctx.addInitScript(() => localStorage.setItem("kubb:testTogo", JSON.stringify("off")));
const page = await ctx.newPage();
const api = await startPitchServer({ pitches: false });
let state = { code, port: Number(worker), apiPort: api.port, seq: 0, hash: "" };
let server;
try {
  await page.goto(`http://127.0.0.1:${site}/p/${code}?nohowto=1&pitchserver=ws://127.0.0.1:${worker}&api=${encodeURIComponent(api.apiUrl)}`);
  await page.locator(nativeThrows ? "[data-test=join-B]" : "[data-test=join-A]").click();
  server = createServer((req, res) => {
    if (req.method !== "GET" || req.url !== "/state") { res.writeHead(404).end(); return; }
    res.writeHead(200, { "content-type": "application/json", "cache-control": "no-store" }).end(JSON.stringify(state));
  });
  await new Promise((ok, fail) => server.once("error", fail).listen(+peer, "127.0.0.1", ok));
  console.log(`Browser ready. Use TEST_RUNNER_VISION_BROWSER_PEER=${peer} for ${nativeThrows ? "NativeCrossplayTests" : "CrossplayTests"}.`);
  await page.locator(nativeThrows ? "[data-test=team-A] li" : "[data-test=team-B] li").first().waitFor({ timeout: 300_000 });
  await page.locator("[data-test=lobby-start]").click();
  if (!nativeThrows) {
    await page.waitForFunction(() => {
      const g = window.__kubb.game;
      if (g.mayAct()) document.querySelector("[data-test=handoff-go], [data-test=pass] .btn")?.click();
      return g.phase === "aim" && g.need?.kind === "throw" && g.mayAct() && !g.modal;
    });
    const plan = await page.evaluate(() => window.__kubb.game.out.aim.plan);
    await swing(page, sweep({ back: (plan.powerLo + plan.powerHi) / 2, stop: plan.release, backDps: 900, flickDps: 3600 }));
  }
  await page.waitForFunction(() => {
    const p = window.__kubb.pitch.state();
    return p.local.seq === 1 && p.docSeq === 1 && p.hash === p.docHash;
  });
  const hash = await page.evaluate(() => window.__kubb.pitch.state().docHash);
  state = { ...state, seq: 1, hash };
  console.log(`Browser verified action 1 at ${hash}.`);
  await new Promise(ok => {
    process.once("SIGINT", ok);
    process.once("SIGTERM", ok);
  });
} catch (error) {
  console.error(await page.locator("body").innerText().catch(() => "No page."));
  throw error;
} finally {
  server?.close();
  await browser.close();
  await api.close();
}
