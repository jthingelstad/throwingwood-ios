// Browser half of the Apple TV's cross-play test (ThrowingWoodTVUITests/CrossplayTests,
// docs/TVOS.md "Verify"). Everything stays on 127.0.0.1: the web checkout's in-memory
// pitch server and api (tools/pitch-dev.mjs) and its built site (tools/preview.mjs), and
// a Playwright browser that is the phone in the room.
//
//   node tools/tv-crossplay.mjs <web checkout> <site port> <pitch port> <peer port> [--resign-after N]
//
// The web checkout needs `npm ci` and a built dist/ (`node tools/build.mjs`). The TV
// starts the pitch and posts its code to the peer port (POST /join?code=<code>); the
// browser joins Team A and throws every throw of its side with an honest swing (the web's
// own sweep), raising and placing what its side must, while the TV (the host) plays the
// computer's side. GET /state answers the pitch server's port and every action the
// browser has seen committed, `{ seq: hash }`, for the TV to be held to. With
// --resign-after N the browser resigns at its first turn after N actions, so the TV's
// winner card can be seen. Stop it with Ctrl-C.
import { spawn } from "node:child_process";
import { createServer } from "node:http";
import { createRequire } from "node:module";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [webRoot, site, worker, peer, ...rest] = process.argv.slice(2);
for (const value of [site, worker, peer]) {
  if (!/^\d+$/.test(value ?? "") || +value < 1 || +value > 65535) throw Error("Expected three local port numbers");
}
const resignAfter = rest[0] === "--resign-after" ? Number(rest[1]) : Infinity;
const web = resolve(webRoot);
const fromWeb = (file) => pathToFileURL(join(web, file));
const { chromium } = createRequire(fromWeb("package.json"))("playwright");
const { played, sweep, swing } = await import(fromWeb("tests/game/browser.mjs"));
const { startPitchServer } = await import(fromWeb("tools/pitch-dev.mjs"));

const server = await startPitchServer({ port: Number(worker), pitches: true });
const preview = spawn(process.execPath, ["tools/preview.mjs"], {
  cwd: web,
  env: { ...process.env, PORT: site },
  stdio: ["ignore", "inherit", "inherit"],
});
const browser = await chromium.launch({ channel: process.env.CHROME_CHANNEL || undefined });
// the page's CSP names the default local ports; these are the harness's own
const ctx = await browser.newContext({ viewport: { width: 1280, height: 768 }, bypassCSP: true });
await ctx.route("**/*", (route) => {
  const url = new URL(route.request().url());
  return url.hostname === "127.0.0.1" ? route.continue() : route.abort();
});
await ctx.routeWebSocket("**/*", (socket) => {
  if (new URL(socket.url()).hostname === "127.0.0.1") socket.connectToServer();
  else socket.close();
});
await played(ctx);
const page = await ctx.newPage();

const state = { port: Number(worker), code: null, seq: 0, history: {}, over: false, resigned: false, error: null };
let joined = null;
const http = createServer((req, res) => {
  const url = new URL(req.url, "http://127.0.0.1");
  if (req.method === "GET" && url.pathname === "/state") {
    res.writeHead(200, { "content-type": "application/json", "cache-control": "no-store" }).end(JSON.stringify(state));
  } else if (req.method === "POST" && url.pathname === "/join" && /^[2-9a-hjkmnp-z]{8,24}$/.test(url.searchParams.get("code") ?? "")) {
    if (!joined) joined = play(url.searchParams.get("code"));
    res.writeHead(204).end();
  } else res.writeHead(404).end();
});
await new Promise((ok, fail) => http.once("error", fail).listen(Number(peer), "127.0.0.1", ok));
console.log(`Browser ready on ${peer}. Pitch server ws://127.0.0.1:${worker}, site http://127.0.0.1:${site}.`);

async function play(code) {
  state.code = code;
  try {
    // the pitch server's port and its api on the same address (pitch-dev.mjs)
    const query = `nohowto=1&pitchserver=ws://127.0.0.1:${worker}&api=${encodeURIComponent(server.apiUrl)}`;
    await page.goto(`http://127.0.0.1:${site}/p/${code}?${query}`);
    await page.locator("[data-test=join-A]").click();
    console.log(`Joined ${code} on Team A.`);
    let last = null;
    for (;;) {
      const s = await page.evaluate((resign) => {
        const g = window.__kubb?.game;
        const p = window.__kubb?.pitch?.state?.();
        if (!g || !p) return null;
        const may = g.mayAct();
        // this side's cards (the hand-off, the throw to go's): their go button
        let card = null;
        if (may && g.modal) {
          card = document.querySelector(".scrim")?.innerText?.slice(0, 80) ?? null;
          document.querySelector("[data-test=handoff-go], [data-test=pass] .btn, .scrim [data-default]")?.click();
        }
        const n = g.need;
        const out = {
          phase: g.phase, kind: n?.kind, may, modal: !!g.modal, card, over: n?.kind === "over" || !!n?.winner,
          seq: p.local?.seq, docSeq: p.docSeq, hash: p.hash, docHash: p.docHash, plan: g.out?.aim?.plan ?? null,
        };
        if (resign && may && g.phase === "aim" && n?.kind === "throw" && !g.modal) {
          g.resign(g.localSide ?? "A");
          out.resigned = true;
        } else if (may && n?.kind === "raise" && g.phase === "raise") g.applyOwn({ type: "raise" });
        else if (may && n?.kind === "punish" && g.phase === "punish" && n.cursor)
          g.applyOwn({ type: "punish", x: n.cursor.x, y: n.cursor.y });
        return out;
      }, state.seq >= resignAfter && !state.resigned);
      const seen = s && JSON.stringify({ ...s, plan: !!s.plan, hash: undefined, docHash: undefined });
      if (seen !== last && process.env.TV_CROSSPLAY_LOG) console.log(seen);
      last = seen;
      if (s) {
        if (s.seq != null && s.seq === s.docSeq && s.hash && s.hash === s.docHash && !(s.seq in state.history)) {
          state.history[s.seq] = s.hash;
          state.seq = s.seq;
          console.log(`Action ${s.seq} committed at ${s.hash}.`);
        }
        if (s.resigned) state.resigned = true;
        if (s.over) {
          state.over = true;
        } else if (s.may && s.phase === "aim" && (s.kind === "throw" || s.kind === "togo") && !s.modal && s.plan) {
          const plan = s.plan;
          await swing(page, sweep({ back: (plan.powerLo + plan.powerHi) / 2, stop: plan.release, backDps: 900, flickDps: 3600 }));
        }
      }
      await page.waitForTimeout(100);
    }
  } catch (error) {
    state.error = String(error);
    console.error(error);
  }
}

await new Promise((ok) => {
  process.once("SIGINT", ok);
  process.once("SIGTERM", ok);
});
http.close();
preview.kill();
await browser.close();
await server.close();
