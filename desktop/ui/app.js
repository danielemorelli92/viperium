"use strict";

const { invoke } = window.__TAURI__.core;
const { listen } = window.__TAURI__.event;
const $ = (selector, root = document) => root.querySelector(selector);
const $$ = (selector, root = document) => [...root.querySelectorAll(selector)];

let page;
let busy = false;

function say(text) {
  $("#message").textContent = text ?? "";
  $("#message").hidden = !text;
}

async function act(action, button) {
  if (busy) return false;
  busy = true;
  say();
  const caption = button?.textContent;
  if (button) {
    button.disabled = true;
    button.textContent = "Un momento…";
  }
  let done = true;
  try {
    render(await invoke("act", { action }));
  } catch (error) {
    done = false;
    say(String(error));
    render(page);
  } finally {
    busy = false;
    if (button) {
      button.disabled = false;
      button.textContent = caption;
    }
  }
  return done;
}

function fill(name, text) {
  for (const place of $$(`[data-text="${name}"]`)) place.textContent = text ?? "";
}

function list(place, lines) {
  place.replaceChildren(...lines.map((line) => Object.assign(document.createElement("li"), { textContent: line })));
}

function when(seconds) {
  return new Date(seconds * 1000).toLocaleString("it", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
}

// A field being edited keeps what the user is writing.
function set(input, value) {
  if (input === document.activeElement && input.type !== "checkbox") return;
  if (input.type === "checkbox") input.checked = value;
  else input.value = value;
}

function render(next) {
  page = next;
  const view = page.view;
  const home = view?.settings.started && view.installed;
  $("#searching").hidden = Boolean(view);
  const replace = Boolean(view && page.downloaded);
  $("#replace").hidden = !replace;
  $("#setup").hidden = !view || Boolean(home) || replace;
  $("#home").hidden = !home || replace;
  if (!view) return;
  fill("folder", view.folder);
  fill("installed", view.installed);
  fill("app", page.app);
  $("#found").hidden = !view.folder;
  $("#missing").hidden = Boolean(view.folder);
  $("#present").hidden = !view.installed;
  if (!home) return;

  $("#app-update").hidden = !page.update;
  $("#app-version .update-app").hidden = !page.update;
  $("#app-version [data-do]").hidden = !page.store;
  $("#last-check").hidden = page.store;
  $("#app-updates").hidden = page.store;
  $("#remove-store").hidden = !page.store;
  fill("app-new", page.update?.version);
  list($("#app-update ul"), page.update?.notes ?? []);
  const { check, missed } = page;
  $("#problem").hidden = !missed && !check?.error;
  $("#problem").textContent = missed ?? (check?.error ? `Ricerca non riuscita, riprovo tra poco. Dettaglio: ${check.error}` : "");
  fill("since", when(page.since));
  fill("check", check ? `${when(check.at)}, ${check.error ? "non riuscita" : page.update ? `c'è la ${page.update.version}` : "è aggiornata"}` : "non ancora");
  $("#server").hidden = view.server_known;

  fill("state", view.playing ? "World of Warcraft è aperto" : "World of Warcraft è chiuso");
  set($("#autostart"), page.autostart);
  $("#suspended").hidden = view.suspended == null;
  const reason = view.suspended ? ` Motivo: ${view.suspended}.` : "";
  $("#suspended").textContent = `Questa versione è sospesa.${reason} Appena esce la prossima la installo.`;

  const update = view.update;
  $("#news").hidden = !update?.notes.length;
  if (update) {
    fill("version", update.version);
    list($("#news ul"), update.notes);
    $("#reload").hidden = !(update.reload && view.playing);
  }

  for (const button of $$("[data-link]")) button.hidden = !view.links[button.dataset.link];
  $("#officers").hidden = !view.features.publish && !view.features.answers;
  for (const card of $$("[data-feature]")) {
    const status = view.features[card.dataset.feature];
    card.hidden = !status;
    if (!status) continue;
    card.classList.toggle("on", status.on);
    card.classList.toggle("failed", status.failed);
    set($("[role=switch]", card), status.on);
    $(".status", card).textContent = status.text;
  }
  for (const input of $$("[data-option]")) set(input, view.settings[input.dataset.option]);
  for (const box of $$("[data-secret]")) {
    $("input", box).placeholder = view[box.dataset.secret] ? "Salvato: incolla qui per cambiarlo" : "";
  }
}

function confirm(dialog) {
  dialog.returnValue = "";
  dialog.showModal();
  return new Promise((resolve) => {
    dialog.addEventListener("close", () => resolve(dialog.returnValue === "yes"), { once: true });
  });
}

$("#install").addEventListener("click", async (event) => {
  const autostart = $("#setup-autostart").checked;
  if (await act({ do: "install", autostart }, event.target)) $("#bubble").hidden = false;
});
$("#understood").addEventListener("click", () => { $("#bubble").hidden = true; });
$("#check").addEventListener("click", (event) => act({ do: "install" }, event.target));
for (const button of $$(".update-app")) button.addEventListener("click", () => act({ do: "update_app" }, button));
$("#autostart").addEventListener("change", (event) => act({ do: "autostart", on: event.target.checked }));
$("#uninstall").addEventListener("click", async (event) => {
  for (const box of $$("#removal input")) box.checked = false;
  if (await confirm($("#removal"))) {
    act({ do: "uninstall", data: $("#remove-data").checked, app: $("#remove-app").checked }, event.target);
  }
});
for (const button of $$("[data-do]")) {
  // The other buttons open a window of their own, where the wait shows.
  const slow = button.dataset.do === "replace" ? button : undefined;
  button.addEventListener("click", () => act({ do: button.dataset.do }, slow));
}
for (const button of $$("[data-link]")) {
  button.addEventListener("click", () => act({ do: "open_link", channel: button.dataset.link }));
}
for (const card of $$("[data-feature]")) {
  $("[role=switch]", card).addEventListener("change", (event) => {
    act({ do: "toggle", feature: card.dataset.feature, on: event.target.checked });
  });
}
for (const input of $$("[data-option]")) {
  input.addEventListener("change", () => {
    const { server, lead, only_mine, trials, app_updates } = page.view.settings;
    const settings = { server, lead, only_mine, trials, app_updates };
    const value = input.type === "checkbox" ? input.checked : input.value;
    settings[input.dataset.option] = typeof settings[input.dataset.option] === "number" ? Number(value) : value;
    act({ do: "options", ...settings });
  });
}
for (const box of $$("[data-secret]")) {
  $("button", box).addEventListener("click", async (event) => {
    const input = $("input", box);
    if (await act({ do: box.dataset.secret, value: input.value }, event.target)) input.value = "";
  });
}

listen("page", (event) => { if (!busy) render(event.payload); });
invoke("state").then(render);
