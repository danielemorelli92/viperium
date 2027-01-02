// Opens the page of the app in every state, without the app behind it, and
// fails on an error or on something wider than the window. With a folder it
// also saves the pictures. Uses the preinstalled Playwright Chromium:
//
//     node desktop/tests/pages.js [folder] [width x height]
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");

const [folder, size = "960x560"] = process.argv.slice(2);
const [width, height] = size.split("x").map(Number);
const guides = fs.readFileSync(path.resolve(__dirname, "../ui/guides.json"), "utf8");
// The same guides with pictures of their own, all of one color.
const drawn = JSON.stringify({
  ...JSON.parse(guides),
  pictures: {
    names: Object.fromEntries(["Onyxia", "Flame Breath", "Tail Sweep", "Ravage", "Prowl", "Claw", "Furor", "Shadow Word: Pain", "Hit"].map((name) => [name, 0])),
    files: [fs.readFileSync(path.resolve(__dirname, "../ui/img/guides/FloorLava.webp"), "base64")],
  },
});
const ui = path.resolve(__dirname, "../ui");
const { csp } = require("../app/tauri.conf.json").app.security;
const types = { ".html": "text/html", ".css": "text/css", ".js": "text/javascript", ".png": "image/png", ".webp": "image/webp", ".jpg": "image/jpeg" };
const now = Math.floor(Date.now() / 1000);
const on = (text = "") => ({ on: true, failed: false, text });
const off = { on: false, failed: false, text: "" };

function state(change = {}, view = {}) {
  return {
    app: "0.3.0", autostart: true, update: null, missed: null, since: now - 90000, store: false, downloaded: false,
    check: { at: now - 300, error: null },
    ...change,
    view: change.view === null ? null : {
      folder: "C:\\Program Files (x86)\\World of Warcraft\\_forever_", installed: "3.25.2", playing: true,
      features: { updates: on("Viperium 3.25.2 è aggiornato"), reminders: on(), discord: on() },
      settings: { started: true, trials: true, server: "", lead: 30, only_mine: true, app_updates: false, over_game: true },
      server_known: true, webhook: false, bot: false, suspended: null,
      update: { at: now, version: "3.25.2", reload: true, notes: ["Guidami nei Raid e nei Dungeon rimasti", "Professioni: guida più chiara, un passo alla volta"] },
      links: { discord: "https://discord.gg/x", telegram: "https://t.me/x" },
      presence: {
        at: now - 30, server: "Gilda di prova", online: 13,
        voice: [
          { name: "Dungeon", members: ["Grokthar", "Muriel", "Selvarin", "Tazdra"] },
          { name: "Taverna", members: ["Brunilda", "Orsolo"] },
          { name: "Raid", members: [] },
        ],
        others: ["Dorgan", "Ilvara", "Kezzik", "Ragnar", "Sabrak", "Velia", "Zulmar"],
      },
      next: { title: "Onyxia's Lair", start: now + 3 * 86400, location: "" },
      ...view,
    },
  };
}
const me = (name, member) => ({ discord_me: { state: name, name: member ?? null } });
const crowd = Array.from({ length: 60 }, (_, index) => `Un nome lungo ${index}`);
const full = {
  voice: Array.from({ length: 12 }, (_, index) => ({ name: `Un canale dal nome molto lungo ${index}`, members: crowd.slice(0, 5) })),
  others: crowd, at: now, server: "Una gilda dal nome che non finisce mai", online: 120,
};
const cases = {
  "search": [state({ view: null })],
  "replace": [state({ store: true, downloaded: true })],
  "setup": [state({}, { installed: null, settings: { ...state().view.settings, started: false } })],
  "setup-missing": [state({}, { installed: null, folder: null })],
  "overview": [state()],
  "overview-restart": [state({}, { update: { ...state().view.update, restart: true } })],
  "overview-both": [state({}, { settings: { ...state().view.settings, app_updates: true } })],
  "overview-store": [state({ store: true })],
  "overview-new-app": [state({ update: { version: "0.3.1", notes: ["Finestra più larga", "Discord nella sua pagina"] } })],
  "overview-empty": [state({}, { next: null, update: null, presence: null, playing: false, features: { updates: off, reminders: off, discord: off } })],
  "overview-failed": [state({}, { suspended: "non parte", features: { updates: { on: true, failed: true, text: "GitHub chiede di aspettare: riprovo più tardi" }, reminders: off, discord: on() } })],
  "overview-full": [state({}, { presence: full, next: { title: "Un evento dal titolo davvero lungo, più di quanto serva", start: now + 9 * 86400, location: "Blackrock Mountain" } })],
  "discord": [state(), "Discord"],
  "discord-off": [state({}, { presence: null, features: { ...state().view.features, discord: off } }), "Discord"],
  "discord-failed": [state({}, { presence: null, features: { ...state().view.features, discord: { on: true, failed: true, text: "Discord chiede di aspettare: riprovo tra poco" } } }), "Discord"],
  "discord-full": [state({}, { presence: full }), "Discord"],
  "discord-out": [state({}, me("out")), "Discord"],
  "discord-waiting": [state({}, me("waiting")), "Discord"],
  "discord-stranger": [state({}, me("stranger")), "Discord"],
  "discord-in": [state({}, me("in", "Selvarin")), "Discord"],
  "events": [state(), "Eventi"],
  "events-off": [state({}, { next: null, features: { ...state().view.features, reminders: off } }), "Eventi"],
  // A guide: the button of the menu, then what is pressed in the page.
  "guides": [state(), "Dungeon e Raid"],
  "guides-route": [state(), "Dungeon e Raid", ["Blackrock Depths"]],
  "guides-raid": [state(), "Dungeon e Raid", ["Onyxia's Lair"]],
  "guides-mobs": [state(), "Dungeon e Raid", ["Blackrock Depths", "Nemici"]],
  "guides-bosses": [state(), "Dungeon e Raid", ["Blackrock Depths", "Boss"]],
  "guides-boss": [state(), "Dungeon e Raid", ["Onyxia's Lair", "Boss", /Onyxia/]],
  "guides-pictures": [state(), "Dungeon e Raid", ["Onyxia's Lair", "Boss", /Onyxia/], drawn],
  "classes-pictures": [state(), "Classi", ["Druid"], drawn],
  "classes-uneven": [state(), "Classi", ["Warrior", "PvP", "Preparazione"], drawn],
  "classes": [state(), "Classi"],
  "classes-build": [state(), "Classi", ["Druid"]],
  "classes-pvp": [state(), "Classi", ["Mage", "PvP"]],
  "classes-quests": [state(), "Classi", ["Warrior", "Missioni"]],
  "options": [state(), "Opzioni"],
  "options-store": [state({ store: true, missed: "La versione 0.3.1 dell'app non si è installata: riprova con Aggiorna ora" }, { server_known: false }), "Opzioni"],
  "options-officers": [state({}, { webhook: true, features: { ...state().view.features, publish: on(), answers: { on: true, failed: true, text: "Il bot non risponde" } } }), "Opzioni"],
};

(async () => {
  const browser = await chromium.launch();
  let failures = 0;
  const fail = (name, text) => { failures += 1; console.log(`FAIL ${name}: ${text}`); };
  if (folder) fs.mkdirSync(folder, { recursive: true });
  const check = async ([name, [content, button, steps = [], texts = guides]]) => {
    const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: folder ? 2 : 1 });
    page.setDefaultTimeout(5000);
    page.on("pageerror", (error) => fail(name, error.message));
    page.on("requestfailed", (request) => fail(name, `missing ${request.url()}`));
    await page.addInitScript(([given, guides]) => {
      window.sent = [];
      const invoke = async (command, data) => {
        // The app may change between the two: it would never be told.
        if (command === "state" && !window.tell) throw new Error("the state is asked before the changes are heard");
        if (command === "read_guides") return guides;
        if (command === "act") {
          window.sent.push(data.action);
          if (window.refused) {
            window.tell({ payload: window.refused });
            throw "Non riesco";
          }
        }
        return given;
      };
      const listen = async (_, heard) => {
        await new Promise((done) => setTimeout(done));
        window.tell = heard;
      };
      window.__TAURI__ = { core: { invoke }, event: { listen } };
    }, [content, texts]);
    // As in the app: one origin, with its rules on what may be loaded.
    await page.route("**/*", (route) => {
      const file = path.join(ui, decodeURIComponent(new URL(route.request().url()).pathname));
      if (!fs.existsSync(file)) return route.abort();
      return route.fulfill({ path: file, contentType: types[path.extname(file)], headers: { "Content-Security-Policy": csp } });
    });
    await page.goto("http://tauri.localhost/index.html");
    if (button) await page.locator("#rail [data-page]", { hasText: button }).click();
    for (const step of steps) await page.locator("main:not([hidden]) button", { hasText: step }).first().click();
    await page.waitForTimeout(50);
    const wide = await page.evaluate(() => [...document.querySelectorAll("body *")]
      .filter((item) => item.offsetParent && item.getBoundingClientRect().right > innerWidth + 1)
      .map((item) => item.outerHTML.slice(0, 80)));
    if (wide.length) fail(name, `wider than the window: ${wide[0]}`);
    const pictures = await page.locator("main:not([hidden]) .art").count();
    if (!pictures && name.endsWith("-pictures")) fail(name, "no pictures");
    // A list of steps has a picture on every row or on none, so its words stay in line.
    const uneven = await page.evaluate(() => [...document.querySelectorAll("main:not([hidden]) .steps")].filter((list) => {
      const rows = list.querySelectorAll(":scope > li > .art").length;
      return rows && rows < list.childElementCount;
    }).length);
    if (uneven) fail(name, "a list with a picture on some rows only");
    if (folder) await page.screenshot({ path: path.join(folder, `${name}.png`) });
    if (name === "events") {
      await page.getByText("1 ora").click();
      await page.getByRole("switch", { name: "Solo i miei" }).click();
      const sent = JSON.stringify(await page.evaluate(() => window.sent));
      if (!sent.includes('"lead":60') || !sent.includes('"only_mine":false')) fail(name, `sent ${sent}`);
    }
    const together = await page.getByRole("switch", { name: "Aggiorna tutto automaticamente" }).isVisible();
    if (name.startsWith("overview") && together !== (name === "overview-empty")) fail(name, "wrong switches of the updates");
    if (name === "overview-empty") {
      await page.getByRole("switch", { name: "Aggiorna tutto automaticamente" }).click();
      await page.waitForTimeout(50);
      const sent = JSON.stringify(await page.evaluate(() => window.sent));
      if (!sent.includes('"feature":"updates","on":true') || !sent.includes('"app_updates":true')) fail(name, `sent ${sent}`);
    }
    if (name === "options") {
      // An action that fails halfway: the window shows what the app has now.
      const discord = page.getByRole("switch", { name: "Chi è su Discord" });
      await page.evaluate((changed) => { window.refused = changed; }, cases["discord-off"][0]);
      await discord.click();
      await page.getByText("Non riesco").waitFor({ timeout: 2000 });
      if (await discord.isChecked()) fail(name, "a change during an action is lost");
      await page.evaluate((changed) => { window.refused = null; window.tell({ payload: changed }); }, content);
      await discord.click();
      await page.getByRole("switch", { name: "Avviso sopra il gioco" }).click();
      await page.getByRole("button", { name: "Disinstalla…" }).click();
      await page.getByRole("button", { name: "Disinstalla", exact: true }).click();
      await page.waitForTimeout(50);
      const sent = JSON.stringify(await page.evaluate(() => window.sent));
      if (!sent.includes('"feature":"discord","on":false') || !sent.includes('"over_game":false') || !sent.includes('"do":"uninstall"')) fail(name, `sent ${sent}`);
    }
    await page.close();
  };
  // Four pages at a time; one that stops is a failure of its own.
  const waiting = Object.entries(cases);
  await Promise.all(Array.from({ length: 4 }, async () => {
    while (waiting.length) {
      const next = waiting.shift();
      await check(next).catch((error) => fail(next[0], error.message));
    }
  }));
  await browser.close();
  console.log(`${Object.keys(cases).length} states, ${failures} failures`);
  process.exitCode = failures ? 1 : 0;
})();
