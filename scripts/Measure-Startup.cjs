// Yalnızca Measure-Startup.ps1 tarafından doğrulanmış yerel test sitesi.
"use strict";
const fs = require("node:fs");
const path = require("node:path");
const { performance } = require("node:perf_hooks");
const { setTimeout: delay } = require("node:timers/promises");

let phase = "Girdi";
const root = path.resolve(__dirname, path.basename(__dirname) === "scripts" ? ".." : "../..");
const local = path.join(root, ".local");
const verified = (ok) => {
  if (!ok) throw Error("Doğrulama başarısız.");
};
function readFile(name) {
  const file = path.join(local, name);
  verified(fs.lstatSync(file).isFile() && fs.realpathSync(file) === file);
  return JSON.parse(fs.readFileSync(file, "utf8").replace(/^\uFEFF/, ""));
}

// Ham URL, sorgu, gövde, başlık, metin ve hata günlükleri sonuç dosyasına girmez.
const publicRoutes = new Set([
  "/api/identity", "/api/login", "/api/csrf", "/api/session",
  "/api/dashboard", "/api/data", "/api/beds", "/api/payment-intents/current",
  "/api/overview", "/api/summary", "/api/lookups", "/api/blocks",
  "/api/rooms", "/api/students", "/api/assignments", "/api/notifications",
  "/api/availability", "/api/permissions", "/api/profile",
]);
function routeName({ pathname, search }) {
  if (!publicRoutes.has(pathname)) return "/api/diger";
  return pathname + (search ? "?…" : "");
}

async function sample(browser, url, account, selector, round) {
  phase = "Tarayıcı bağlamı";
  const context = await browser.newContext({
    baseURL: url, locale: "tr-TR", timezoneId: "Europe/Istanbul",
    viewport: { width: 1366, height: 900 }, serviceWorkers: "block",
  });
  try {
    const page = await context.newPage();
    page.setDefaultTimeout(20000);
    const cdp = await context.newCDPSession(page);
    await cdp.send("Network.enable");
    const pending = new Set();
    let changed = performance.now();
    let failed = false;
    let requests = [];
    page.on("pageerror", () => { failed = true; });
    page.on("request", (r) => {
      const target = new URL(r.url());
      if (!["http:", "https:"].includes(target.protocol)) return;
      if (target.origin !== url) failed = true;
      if (r.method() !== "GET" && !(r.method() === "POST" && target.pathname === "/api/login"))
        failed = true;
      requests.push(r);
      pending.add(r);
      changed = performance.now();
    });
    page.on("response", (response) => {
      if (response.status() >= 400) failed = true;
    });
    page.on("requestfailed", () => { failed = true; });
    page.on("requestfinished", (r) => {
      pending.delete(r);
      changed = performance.now();
    });
    await page.addInitScript((marker) => {
      performance.setResourceTimingBufferSize(1500);
      const state = { submit: 0, login: 0, dashboard: 0 };
      window.__yysStartup = state;
      document.addEventListener("submit", () => { state.submit = performance.now(); }, true);
      const mark = () => {
        if (!state.login && document.querySelector("[name=password]")?.getClientRects().length)
          state.login = performance.now();
        const dashboard = document.querySelector(marker);
        if (dashboard?.getClientRects().length && !dashboard.closest('[aria-busy="true"]')) {
          state.dashboard = performance.now();
          observer.disconnect();
        }
      };
      const observer = new MutationObserver(mark);
      observer.observe(document, { childList: true, subtree: true, attributes: true });
    }, selector);

    async function capture(mode) {
      phase = mode + " · durum";
      const login = mode === "Giris";
      const form = mode === "OturumEkrani";
      await page.waitForFunction(
        (key) => window.__yysStartup?.[key] > 0,
        form ? "login" : "dashboard",
      );
      // Sonradan başlayan istekler de sayılır. Bu bekleme hazır olma süresine eklenmez.
      const deadline = performance.now() + 15000;
      while (pending.size || performance.now() - changed < 400) {
        verified(!failed && performance.now() < deadline);
        await delay(30);
      }
      verified(!failed && new URL(page.url()).origin === url);
      phase = mode + " · ağ";
      const expected = requests.filter(r => new URL(r.url()).pathname.startsWith("/api/")).length;
      await page.waitForFunction(n => performance.getEntriesByType("resource")
        .filter(e => new URL(e.name).pathname.startsWith("/api/")).length >= n, expected);
      const { ready, entries } = await page.evaluate(({ login, form }) => {
        const state = window.__yysStartup;
        const begin = login ? state.submit : 0;
        if (login && !begin) throw Error();
        const entries = [
          ...(login ? [] : performance.getEntriesByType("navigation")),
          ...performance.getEntriesByType("resource"),
        ].filter((entry) => entry.name.startsWith(location.origin + "/"));
        return {
          ready: (form ? state.login : state.dashboard) - begin,
          entries: entries.map((e) => ({
            path: new URL(e.name).pathname,
            duration: e.duration,
            decoded: e.decodedBodySize,
            encoded: e.encodedBodySize,
            transfer: e.transferSize,
          })),
        };
      }, { login, form });
      verified(ready > 0);
      const api = requests.filter((r) => new URL(r.url()).pathname.startsWith("/api/"));
      const resources = entries.filter((entry) => entry.path.startsWith("/api/"));
      verified(api.length === resources.length);
      const routes = [];
      for (const req of api) {
        const target = new URL(req.url());
        const i = resources.findIndex((entry) => entry.path === target.pathname);
        verified(i !== -1);
        const [entry] = resources.splice(i, 1);
        const response = await req.response();
        verified(response && response.ok());
        routes.push({
          method: req.method(), route: routeName(target), status: response.status(),
          ms: Math.round(entry.duration * 100) / 100,
          decoded: entry.decoded, encoded: entry.encoded, transfer: entry.transfer,
        });
      }
      const gets = routes.filter((r) => r.method === "GET");
      const sum = (rows, key) => rows.reduce((total, row) => total + row[key], 0);
      verified(gets.length > 0 && sum(gets, "decoded") > 0);
      if (login) verified(routes.some((r) => r.method === "POST" && r.route === "/api/login"));
      const result = {
        round, mode, readyMs: Math.round(ready * 100) / 100,
        requests: requests.length, apiRequests: routes.length, apiGets: gets.length,
        getDecodedBytes: sum(gets, "decoded"), getEncodedBytes: sum(gets, "encoded"),
        getTransferBytes: sum(gets, "transfer"), apiDecodedBytes: sum(routes, "decoded"),
        totalTransferBytes: sum(entries, "transfer"), totalDecodedBytes: sum(entries, "decoded"),
        staticCacheHits: entries.filter((e) => !e.path.startsWith("/api/") && e.decoded && !e.transfer).length,
        dataGets: gets.filter((r) => r.route === "/api/data").length,
        unfilteredBedGets: gets.filter((r) => r.route === "/api/beds").length,
        routes,
      };
      requests = [];
      return result;
    }

    phase = "Oturum açma ekranı";
    await page.goto(url + "/", { waitUntil: "load" });
    const records = [await capture("OturumEkrani")];
    phase = "Oturum açma";
    await page.evaluate(() => performance.clearResourceTimings());
    await page.locator("[name=username]").fill(account.username);
    await page.locator("[name=password]").fill(account.password);
    await page.getByRole("button", { name: "Giriş yap", exact: true }).click();
    records.push(await capture("Giris"));
    // Aynı oturum ve sayfada sırayı dönüşümlü uygula. HTTP önbelleği dışında bir ayar değişmez.
    for (const disabled of round % 2 ? [true, false] : [false, true]) {
      phase = "Yeniden yükleme";
      await cdp.send("Network.setCacheDisabled", { cacheDisabled: disabled });
      await page.reload({ waitUntil: "load" });
      records.push(await capture(disabled ? "Onbelleksiz" : "Onbellekli"));
    }
    return records;
  } finally {
    await context.close();
  }
}

function summarize(samples) {
  const result = {};
  for (const mode of ["OturumEkrani", "Giris", "Onbelleksiz", "Onbellekli"]) {
    const rows = samples.filter((r) => r.mode === mode);
    const stats = {};
    for (const field of Object.keys(rows[0])) {
      if (field === "round" || typeof rows[0][field] !== "number") continue;
      const values = rows.map((r) => r[field]).sort((a, b) => a - b);
      const n = rows.length, mid = Math.floor(n / 2);
      stats[field] = {
        min: values[0], median: n % 2 ? values[mid] : (values[mid - 1] + values[mid]) / 2,
        p95: values[Math.ceil(n * 0.95) - 1], max: values[n - 1],
      };
    }
    result[mode] = stats;
  }
  return result;
}

async function run() {
  const config = JSON.parse(fs.readFileSync(0, "utf8").replace(/^\uFEFF/, ""));
  const { db, rounds, selector } = config;
  verified(/^YYS_V3_Test_[a-zA-Z0-9_]{1,50}$/.test(db));
  verified(Number.isInteger(rounds) && rounds >= 5 && rounds <= 15);
  verified(/^[.#][a-zA-Z][a-zA-Z0-9_-]{0,63}$/.test(selector));
  const site = readFile(db + ".site.json");
  const url = "http://127.0.0.1:" + site.Port;
  verified(site.Database === db && site.ProcessId === config.pid && site.Port === config.port);
  verified(site.Url === url && Number.isInteger(site.Port) && site.Port >= 1024 && site.Port < 65536);
  const account = readFile(db + ".json").find((row) => row.username === "admin");
  verified(account && typeof account.password === "string" && account.password.length > 0);
  phase = "Chrome başlatma";
  const { chromium } = require(path.join(root, "src/web/node_modules/playwright"));
  const browser = await chromium.launch({
    channel: "chrome", headless: true,
    args: ["--no-proxy-server", "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"],
  });
  try {
    const samples = [];
    for (let i = 0; i <= rounds; i++) {
      const rows = await sample(browser, url, account, selector, i);
      if (i) samples.push(...rows);
    }
    return { chromeMajor: Number(browser.version().split(".")[0]), summary: summarize(samples), samples };
  } finally {
    await browser.close();
  }
}

run().then((result) => process.stdout.write(JSON.stringify({ ok: true, result }))).catch(() => {
  process.stdout.write(JSON.stringify({ ok: false, phase }));
  process.exitCode = 1;
});
