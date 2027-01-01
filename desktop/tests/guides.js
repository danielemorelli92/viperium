// Opens every page of the guides in the window of the app, and fails on an
// error, a missing picture, an empty page or something wider than the window.
// Without a file it reads the guides of the app; otherwise a `guides.json`.
//
//     node desktop/tests/guides.js [guides.json] [width x height]
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");

const ui = path.resolve(__dirname, "../ui");
const [file = path.join(ui, "guides.json"), size = "960x560"] = process.argv.slice(2);
const [width, height] = size.split("x").map(Number);
const text = fs.readFileSync(file, "utf8");
const guides = JSON.parse(text);
const { csp } = require("../app/tauri.conf.json").app.security;
const types = { ".html": "text/html", ".css": "text/css", ".js": "text/javascript", ".png": "image/png", ".webp": "image/webp" };
const on = { on: true, failed: false, text: "" };
const state = {
  app: "0.3.0", autostart: true, update: null, missed: null, since: 1, store: true, downloaded: false, check: null,
  view: {
    folder: "C:\\_forever_", installed: "3.0.0", playing: false, features: { updates: on, reminders: on, discord: on },
    settings: { started: true, trials: false, server: "", lead: 30, only_mine: true, app_updates: false },
    server_known: true, webhook: false, bot: false, suspended: null, update: null, links: {}, presence: null, next: null,
  },
};

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width, height } });
  page.setDefaultTimeout(5000);
  let [seen, failures, where] = [0, 0, ""];
  const fail = (what) => { failures += 1; console.log(`FAIL ${where}: ${what}`); };
  page.on("pageerror", (error) => fail(error.message));
  page.on("requestfailed", (request) => fail(`missing ${request.url().slice(0, 100)}`));
  await page.addInitScript(([given, found]) => {
    window.__TAURI__ = { core: { invoke: async (command) => (command === "read_guides" ? found : given) }, event: { listen: async () => {} } };
  }, [state, text]);
  await page.route("**/*", (route) => {
    const asked = path.join(ui, decodeURIComponent(new URL(route.request().url()).pathname));
    if (!fs.existsSync(asked)) return route.abort();
    return route.fulfill({ path: asked, contentType: types[path.extname(asked)], headers: { "Content-Security-Policy": csp } });
  });
  await page.goto("http://tauri.localhost/index.html");

  const main = page.locator("main:not([hidden])");
  const press = (selector, index = 0) => main.locator(selector).nth(index).click();
  const open = (name) => page.locator("#rail [data-page]", { hasText: name }).click();
  const look = async (name, title) => {
    seen += 1;
    where = name;
    const wrong = await page.evaluate((title) => {
      const main = document.querySelector("main:not([hidden])");
      const found = [];
      // The picture of a map is larger than its frame, which cuts it.
      const wide = [...main.querySelectorAll("*:not(.map)")].find((item) => item.offsetParent && item.getBoundingClientRect().right > innerWidth + 1);
      if (wide) found.push(`wider than the window: ${wide.outerHTML.slice(0, 90)}`);
      const blocks = main.querySelector(".blocks");
      if (!blocks?.innerText.trim() && !blocks?.querySelector("svg")) found.push("empty");
      if (/\bundefined\b|\bNaN\b|\[object/.test(main.innerText)) found.push("a value without its text");
      if (main.querySelector("h1").textContent !== title) found.push("another page opened");
      return found;
    }, title);
    wrong.forEach(fail);
  };

  await open("Dungeon e Raid");
  await main.locator(".cover").first().waitFor();
  // In the order of the page: the raids first.
  for (const [index, entry] of [true, false].flatMap((raid) => guides.dungeons.filter((row) => Boolean(row.raid) === raid)).entries()) {
    await press(".cover", index);
    for (let chapter = 0; chapter < await main.locator(".chapters button").count(); chapter += 1) {
      await press(".chapters button", chapter);
      await look(`${entry.name}, ${chapter + 1}`, entry.name);
    }
    await press(".bosses button");
    for (const boss of entry.bosses) {
      await look(`${entry.name}, ${boss.name}`, boss.name);
      if (entry.bosses.length > 1) await main.getByLabel("Boss successivo").click();
    }
    await press(".return");
    await press(".return");
  }

  await open("Classi");
  for (const [index, entry] of guides.classes.entries()) {
    await press(".cover", index);
    for (const [mode, name] of [["pve", "PvE"], ["pvp", "PvP"]]) {
      await main.getByRole("button", { name, exact: true }).click();
      for (const [build, row] of entry[mode].entries()) {
        await main.getByLabel("Cambia build").selectOption(String(build));
        for (const [chapter, { name: title }] of row.chapters.entries()) {
          await press(".chapters button", chapter);
          await look([entry.name, name, row.name, title].join(", "), entry.name);
        }
      }
    }
    await main.getByRole("button", { name: "Missioni", exact: true }).click();
    for (const [quest, row] of entry.quests.entries()) {
      await press(".bosses button", quest);
      await look(`${entry.name}, ${row.name}`, row.name);
      await press(".return");
    }
    await press(".return");
  }
  await browser.close();
  console.log(`${seen} pages of the guides, ${failures} failures`);
  process.exitCode = failures ? 1 : 0;
})().catch((error) => {
  console.log(`FAIL ${error.message}`);
  process.exit(1);
});
