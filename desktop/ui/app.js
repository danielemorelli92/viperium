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
  const caption = button && [...button.childNodes];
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
      button.replaceChildren(...caption);
    }
  }
  return done;
}

function fill(name, text) {
  for (const place of $$(`[data-text="${name}"]`)) place.textContent = text ?? "";
}

function list(place, lines) {
  place.replaceChildren(...lines.map((line) => make("li", line)));
}

function make(tag, text = "", name = "") {
  return Object.assign(document.createElement(tag), { textContent: text, className: name });
}

function when(seconds) {
  return new Date(seconds * 1000).toLocaleString("it", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
}

function clock(seconds) {
  return new Date(seconds * 1000).toLocaleTimeString("it", { hour: "2-digit", minute: "2-digit" });
}

// "oggi", "domani", the day of the week, or the date.
function day(seconds) {
  const date = new Date(seconds * 1000);
  const days = Math.round((new Date(date).setHours(0, 0, 0, 0) - new Date().setHours(0, 0, 0, 0)) / 86400000);
  if (days < 2) return days < 1 ? "oggi" : "domani";
  return date.toLocaleDateString("it", days < 7 ? { weekday: "long" } : { day: "numeric", month: "long" });
}

// A field being edited keeps what the user is writing.
function set(input, value) {
  if (input === document.activeElement && input.type !== "checkbox") return;
  if (input.type === "checkbox") input.checked = value;
  else input.value = value;
}

function show(name) {
  for (const view of $$("[data-view]")) view.hidden = view.dataset.view !== name;
  for (const button of $$("[data-page]")) {
    if (button.dataset.page === name) button.setAttribute("aria-current", "page");
    else button.removeAttribute("aria-current");
  }
}

function tags(members, me) {
  return members.map((name) => make("span", name, name === me ? "self" : ""));
}

function room(channel, me) {
  const [box, head, names] = [make("div", "", "room"), make("b", channel.name), make("div", "", "names")];
  head.prepend(Object.assign(new Image(), { src: "img/voice.png", alt: "" }));
  head.append(make("i", channel.members.length));
  names.append(...tags(channel.members, me));
  box.append(head, names);
  return box;
}

function renderDiscord(view) {
  const { presence, discord_me: me } = view;
  const status = view.features.discord;
  const rooms = (presence?.voice ?? []).filter((channel) => channel.members.length);
  const talking = rooms.reduce((total, channel) => total + channel.members.length, 0);
  // Absent until this version of the app can sign in.
  const state = me?.state ?? "none";
  const name = state === "in" ? me.name : undefined;
  for (const hero of $$("[data-me]")) hero.hidden = hero.dataset.me !== state;
  fill("me", name);
  $("#listen").hidden = status.on;
  fill("server", presence ? `${presence.server} · ${presence.online} online` : "Discord della gilda");
  fill("talking", !status.on ? "Elenco spento" : talking ? `${talking} in vocale` : "Nessuno in vocale");
  $("#talking").hidden = !talking;
  $("#talking").textContent = talking;
  $("#voice-now .rooms").replaceChildren(...rooms.slice(0, 2).map((channel) => room(channel, name)));
  $("#rooms").replaceChildren(...rooms.map((channel) => room(channel, name)));
  $("#others").replaceChildren(...tags(presence?.others ?? [], name));
  fill("others", presence?.others.length);
  fill("read-at", presence && `letti alle ${clock(presence.at)}`);
  fill("quiet", talking ? "" : status.on ? "Nessuno in vocale" : "Elenco spento");
  $("#who").hidden = !presence;
  $("#discord-problem").hidden = !status.failed;
  $("#discord-problem").textContent = status.text;
}

function renderAddon(view) {
  const status = view.features.updates;
  const place = $("#addon-state");
  place.classList.toggle("failed", status.failed || view.suspended != null);
  place.classList.toggle("off", !status.on);
  if (view.suspended != null) place.textContent = "Versione sospesa";
  else if (!status.on) place.textContent = "Aggiornamento automatico spento";
  else if (status.failed) place.textContent = status.text;
  else place.textContent = status.text ? "Addon aggiornato" : "Controllo…";
  $("#suspended").hidden = view.suspended == null;
  const reason = view.suspended ? ` Motivo: ${view.suspended}.` : "";
  $("#suspended").textContent = `Questa versione è sospesa.${reason} Appena esce la prossima la installo.`;
  const news = view.update?.version === view.installed ? view.update : undefined;
  $("#news").hidden = !news?.notes.length;
  list($("#news ul"), news?.notes ?? []);
  $("#reload").hidden = !(news?.reload && view.playing);
}

// One switch for the addon and the app; the Store updates its own copy.
function renderBoth(view) {
  const [addon, app] = [view.features.updates.on, page.store || view.settings.app_updates];
  set($("#both"), addon && app);
  let text = "Le nuove versioni di addon e app non si installano da sole";
  if (addon && page.store) text = "Installa le nuove versioni dell'addon appena escono, anche mentre giochi. L'app la aggiorna il Microsoft Store";
  else if (addon && app) text = "Installa le nuove versioni appena escono: l'addon anche mentre giochi, l'app quando chiudi questa finestra";
  else if (addon) text = "Ora si aggiorna solo l'addon. Attivalo per aggiornare anche l'app";
  else if (page.store) text = "Le nuove versioni dell'addon non si installano da sole";
  else if (app) text = "Ora si aggiorna solo l'app. Attivalo per aggiornare anche l'addon";
  $("#both-state").textContent = text;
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
  $("#found").hidden = !view.folder;
  $("#missing").hidden = Boolean(view.folder);
  $("#present").hidden = !view.installed;
  if (!home) return;

  const { check, missed, update } = page;
  $("#app-update").hidden = !update;
  fill("app-new", update?.version);
  fill("app-notes", update?.notes.join(" · ") || "Pochi secondi e si riapre da sola.");
  $("[data-do=open_store]").hidden = !page.store;
  // The Store updates its own copy.
  for (const row of $$("[data-github]")) row.hidden = page.store;
  $("#remove-store").hidden = !page.store;
  const seen = check && !check.error ? ` · ${update ? `c'è la ${update.version}` : "aggiornata"}, controllato ${when(check.at)}` : "";
  fill("app-state", `versione ${page.app}${page.store ? "" : seen}`);
  $("#problem").hidden = !missed && !check?.error;
  $("#problem").textContent = missed ?? (check?.error ? `Ricerca non riuscita, riprovo tra poco. Dettaglio: ${check.error}` : "");
  fill("since", when(page.since));
  $("#server").hidden = view.server_known;

  $("#game").textContent = view.playing ? "Gioco aperto" : "Gioco chiuso";
  $("#game").classList.toggle("on", view.playing);
  set($("#autostart"), page.autostart);
  renderAddon(view);
  renderBoth(view);
  renderDiscord(view);
  fill("next-title", view.next?.title ?? "Nessun evento");
  const place = view.next?.location ? ` · ${view.next.location}` : "";
  fill("next-when", view.next ? `${day(view.next.start)} alle ${clock(view.next.start)}${place}` : "Il calendario è vuoto");

  for (const button of $$("[data-link]")) button.hidden = !view.links[button.dataset.link];
  $(".links").hidden = !Object.keys(view.links).length;
  $("#officers").hidden = !view.features.publish && !view.features.answers;
  for (const card of $$("[data-feature]")) {
    const status = view.features[card.dataset.feature];
    card.hidden = !status;
    if (!status) continue;
    card.classList.toggle("on", status.on);
    set($("[role=switch]", card), status.on);
    const failure = $(".failure", card);
    if (failure) failure.textContent = status.failed ? status.text : "";
  }
  for (const input of $$("[data-option]")) set(input, view.settings[input.dataset.option]);
  for (const button of $$(".choice button")) {
    button.setAttribute("aria-pressed", Number(button.value) === view.settings.lead);
  }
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
for (const button of $$("[data-page]")) button.addEventListener("click", () => show(button.dataset.page));
for (const button of $$("[data-go]")) button.addEventListener("click", () => show(button.dataset.go));
$("#listen").addEventListener("click", (event) => act({ do: "toggle", feature: "discord", on: true }, event.target));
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
function choose(option, value) {
  const { server, lead, only_mine, trials, app_updates } = page.view.settings;
  return act({ do: "options", server, lead, only_mine, trials, app_updates, [option]: value });
}
$("#both").addEventListener("change", async (event) => {
  const on = event.target.checked;
  if (page.view.features.updates.on !== on && !(await act({ do: "toggle", feature: "updates", on }))) return;
  if (!page.store && page.view.settings.app_updates !== on) await choose("app_updates", on);
});
for (const input of $$("[data-option]")) {
  input.addEventListener("change", () => choose(input.dataset.option, input.type === "checkbox" ? input.checked : input.value));
}
for (const button of $$(".choice button")) {
  button.addEventListener("click", () => choose("lead", Number(button.value)));
}
for (const box of $$("[data-secret]")) {
  $("button", box).addEventListener("click", async (event) => {
    const input = $("input", box);
    if (await act({ do: box.dataset.secret, value: input.value }, event.target)) input.value = "";
  });
}

listen("page", (event) => { if (!busy) render(event.payload); });
invoke("state").then(render);
