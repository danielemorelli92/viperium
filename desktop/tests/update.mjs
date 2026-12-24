// Drives an installed release of the app on Windows and waits for it to move to
// a newer one. `node update.mjs VERSION silent|button`, on a throwaway machine.
import { execFileSync, spawn } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { chromium } from "playwright-core";

const [release, mode] = process.argv.slice(2);
const local = process.env.LOCALAPPDATA;
const store = path.join(local, "io.github.danielemorelli92.viperium");
const program = path.join(local, "Viperium", "viperium-desktop.exe");
const base = `https://github.com/danielemorelli92/viperium/releases/download/v${release}`;
const pause = (seconds) => new Promise((done) => setTimeout(done, seconds * 1000));
const shell = (script) => execFileSync("pwsh", ["-NoProfile", "-Command", script], { encoding: "utf8" }).trim();
const version = () => shell(`(Get-Item '${program}').VersionInfo.ProductVersion`);
const running = () => shell("@(Get-Process viperium-desktop -ErrorAction Ignore).Count");

async function save(name) {
  const reply = await fetch(`${base}/${name}`);
  if (!reply.ok) throw new Error(`${name}: ${reply.status}`);
  fs.writeFileSync(name, Buffer.from(await reply.arrayBuffer()));
}

async function page() {
  for (let attempt = 0; attempt < 30; attempt++) {
    try {
      const browser = await chromium.connectOverCDP("http://127.0.0.1:9222");
      const found = browser.contexts()[0]?.pages()[0];
      if (found) return found;
    } catch {}
    await pause(2);
  }
  throw new Error("the window does not open");
}

await save("Viperium-Installer.exe");
await save(`Viperium-${release}.zip`);
execFileSync("./Viperium-Installer.exe", ["/S"]);
const game = "C:\\Game\\_forever_";
fs.mkdirSync(`${game}\\Interface\\AddOns`, { recursive: true });
shell(`Expand-Archive Viperium-${release}.zip '${game}\\Interface\\AddOns'`);
fs.mkdirSync(store, { recursive: true });
fs.writeFileSync(path.join(store, "impostazioni.json"), JSON.stringify({ folder: game, started: true }));
const before = version();
console.log(`installed ${before}`);

const env = { ...process.env, WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS: "--remote-debugging-port=9222" };
spawn(program, { detached: true, stdio: "ignore", env }).unref();
const window = await page();
await pause(40);
console.log("addon:", await window.locator("[data-feature=updates] .status").textContent());
if (mode === "button") {
  await window.locator("#update-app").click({ timeout: 60_000 });
} else {
  console.log("closed:", shell("(Get-Process viperium-desktop | Where-Object MainWindowHandle).CloseMainWindow()"));
}
for (let turn = 0; turn < 18; turn++) {
  await pause(10);
  console.log(`${turn * 10 + 10}s: version ${version()}, processes ${running()}, files ${fs.readdirSync(store).filter((name) => !name.startsWith("EBWebView")).join(" ")}`);
  if (mode === "button") {
    const message = await window.locator("#message").textContent({ timeout: 1000 }).catch(() => "");
    if (message) console.log("message:", message);
  }
  if (version() !== before && Number(running()) > 0) {
    await pause(5);
    console.log(`updated to ${version()}, processes ${running()}`);
    process.exit(0);
  }
}
throw new Error("the app did not update");
