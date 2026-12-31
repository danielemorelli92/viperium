"use strict";

// The guides of dungeons, raids and classes. The file guides.json, written from the
// addon by scripts/generate_app_guides.py, holds pages made of blocks; here is how
// each kind of block looks. A kind that this app does not know is left out.
(() => {
const { invoke } = window.__TAURI__.core;
const WIDTH = 530; // A drawing is this wide in its own units.
// Colors of Viperium/DungeonGuideDiagram.lua.
const TINTS = {
  danger: "#c0533f", safe: "#4f9d74", gold: "#c1a36a", stone: "#7f9187", path: "#4a5a52", dark: "#050807", water: "#3e8fa8",
  acid: "#7fa83e", fire: "#e0763a", lava: "#5e2a1b", hall: "#5a5333", lake: "#235062", slime: "#46622a", frame: "#9c7f48",
  boss: "#e6c98a",
};
const TOKENS = {
  tank: ["tank", "#6fa3bf"], healer: ["heal", "#7fcb9e"], melee: ["melee", "#e08a6a"], ranged: ["range", "#e08a6a"],
  add: ["kill", TINTS.danger],
};
const GROUNDS = { stone: "FloorStone", temple: "FloorTemple", water: "FloorWater", cave: "FloorCave", lava: "FloorLava" };
const DARK = { stone: "#0e1311", temple: "#0f140f", water: "#0b1319", cave: "#14120f", lava: "#1a100c" };
// Cells of signs.png: column and row, 8 by 8 for the signs and 4 by 4 for the shapes.
const SIGNS = [
  "tank", "heal", "melee", "range", "kill", "interrupt", "dispel", "move", "face", "spread", "stack", "control", "slow", "kite",
  "watch", "arrow",
];
const LATER = ["stairs", "door", "snake", "flame", "egg", "totem", "sleep", "knock", "blood", "fear", "crack", "wing"];
const SHAPES = { cone: [0, 1], area: [1, 1], puddle: [2, 1], ring: [3, 1], lane: [0, 3], corridor: [1, 3], pit: [2, 3], fall: [3, 3] };

const picture = (name) => `url("img/guides/${encodeURIComponent(name)}.webp")`;

function make(tag, name = "", text) {
  const item = document.createElement(tag);
  if (name) item.className = name;
  if (text !== undefined && text !== null) item.textContent = text;
  return item;
}
function put(place, ...items) {
  place.append(...items.filter(Boolean));
  return place;
}
function button(name, text, run) {
  const item = make("button", name, text);
  item.type = "button";
  item.addEventListener("click", run);
  return item;
}

function cell(item, column, row, side) {
  item.style.setProperty("--at", `${(column / (side - 1)) * 100}% ${(row / (side - 1)) * 100}%`);
  item.style.setProperty("--side", `${side * 100}%`);
}
function sign(name, color) {
  const item = make("i", "sign");
  const early = SIGNS.indexOf(name);
  const place = early >= 0 ? early : LATER.includes(name) ? 32 + LATER.indexOf(name) : SIGNS.indexOf("watch");
  cell(item, place % 8, Math.floor(place / 8), 8);
  if (color) item.style.color = color;
  return item;
}

// Our picture of an ability, an item or a boss, by its name. They come with the guides
// (desktop/README.md, "Guides"), so new ones need no new app; without one there is
// the sign, the letter or nothing.
function art(name, style = "") {
  const key = name?.replace(/^\d+ × /, "");
  if (!pictures || !Object.hasOwn(pictures.names, key)) return undefined;
  const file = pictures.files[pictures.names[key]];
  if (typeof file !== "string") return undefined;
  // The guides of the addon hold the pictures; those of the app name its own files.
  const own = /^[a-z0-9-]+\.webp$/.test(file);
  if (!own && !/^[A-Za-z0-9+/]+=*$/.test(file)) return undefined;
  const item = make("i", `art ${style}`);
  item.style.backgroundImage = own ? `url("img/pictures/${file}")` : `url("data:image/webp;base64,${file}")`;
  return item;
}

// Drawings ------------------------------------------------------------------------

const SVG = "http://www.w3.org/2000/svg";
function drawPlan(plan, height) {
  const svg = document.createElementNS(SVG, "svg");
  svg.setAttribute("viewBox", `0 0 ${WIDTH} ${height}`);
  const line = (stroke, width, color) => {
    const { points } = stroke;
    const item = document.createElementNS(SVG, points.length === 2 ? "circle" : "polyline");
    if (points.length === 2) {
      item.setAttribute("cx", points[0] * WIDTH);
      item.setAttribute("cy", points[1] * height);
      item.setAttribute("r", width / 2);
      item.setAttribute("fill", color);
    } else {
      const pairs = [];
      for (let at = 0; at < points.length; at += 2) pairs.push(`${points[at] * WIDTH},${points[at + 1] * height}`);
      item.setAttribute("points", pairs.join(" "));
      item.setAttribute("fill", "none");
      item.setAttribute("stroke", color);
      item.setAttribute("stroke-width", width);
      item.setAttribute("stroke-linejoin", "round");
      item.setAttribute("stroke-linecap", "square");
    }
    svg.append(item);
  };
  const roads = plan.filter((stroke) => !stroke.tint);
  const grounds = (over) => plan.filter((stroke) => stroke.tint && Boolean(stroke.over) === over);
  // All the edges first, then the floors, so that a junction stays open.
  for (const stroke of grounds(false)) line(stroke, stroke.width, TINTS[stroke.tint]);
  for (const stroke of roads) line(stroke, stroke.width + 3, "#a9b8a6");
  for (const stroke of roads) line(stroke, stroke.width, "#33413a");
  for (const stroke of roads) line(stroke, Math.max(1, stroke.width - Math.min(stroke.width * 0.45, 9)), "#46574e");
  for (const stroke of grounds(true)) line(stroke, stroke.width, TINTS[stroke.tint]);
  return svg;
}

function place(item, x, y, width, height) {
  item.style.left = `${x * 100}%`;
  item.style.top = `${y * 100}%`;
  if (width) item.style.width = `${(width / WIDTH) * 100}cqw`;
  if (height) item.style.height = `${(height / WIDTH) * 100}cqw`;
  return item;
}

function drawShape(row) {
  const color = TINTS[row.tint] ?? TINTS.gold;
  let item;
  if (row.kind === "wall") {
    item = make("i", "wall");
    item.style.background = color;
    item.style.opacity = row.opacity ?? 0.85;
  } else if (SHAPES[row.kind]) {
    item = make("i", "sign shape");
    cell(item, ...SHAPES[row.kind], 4);
    item.style.color = color;
  } else {
    item = sign(row.kind, color);
    item.classList.add("shape");
  }
  if (row.flip) item.classList.add(row.kind === "fall" ? "over" : "back");
  return place(item, row.x, row.y, row.width, row.height);
}

function badge(style, index, name) {
  const known = art(name);
  const item = make("b", `${style} spell`, known ? undefined : String.fromCharCode(65 + index));
  return put(item, known);
}
// The pictures of the spells are files of the game: here a letter, and its name under
// the drawing.
function drawSpell(row, legend) {
  let known = legend.find((entry) => entry.name === row.text);
  if (!known) {
    known = { name: row.text, notes: new Set() };
    legend.push(known);
  }
  if (row.note) known.notes.add(row.note);
  return place(badge("token", legend.indexOf(known), row.text), row.x, row.y);
}

function drawToken(row, open) {
  const [glyph, color] = TOKENS[row.sign] ?? [row.sign, TINTS.gold];
  const opens = open && row.page !== undefined;
  const item = opens ? button("token", undefined, () => open(row.page)) : make("span", "token");
  if (row.large) item.classList.add("large");
  const disc = make("span", "disc");
  disc.style.borderColor = TINTS[row.tint] ?? color;
  // The face of a boss: on its own page, or on the map that leads to it.
  const face = glyph === "kill" && art(row.boss ?? (opens ? open.names[row.page] : row.text), "face");
  put(disc, row.n ? make("b", "", row.n) : face || sign(glyph));
  const label = row.text && make("small", "", row.text);
  if (label) {
    // A label near the side of the drawing moves inwards: half of it, in hundredths.
    const half = row.text.length * 0.78 + 1;
    const at = row.x * 100;
    label.style.setProperty("--shift", `${Math.max(0, half - at) - Math.max(0, at + half - 100)}cqw`);
  }
  put(item, disc, row.mark && put(make("span", "mark"), sign(row.mark)), label);
  return place(item, row.x, row.y);
}

// Blocks --------------------------------------------------------------------------

const chip = (row) => row.chip && make("span", `chip ${row.tone ?? "gold"}`, row.chip);

const kinds = {
  title: (block) => make("h2", "", block.text),
  text: (block) => make("p", block.muted ? "source" : "", block.text),
  steps(block) {
    const list = make("ol", "steps");
    // The pictures are a column: a list that has one on some rows only shows none.
    const arts = block.rows.map((row) => art(row.head));
    const drawn = arts.every(Boolean);
    for (const [at, row] of block.rows.entries()) {
      const item = make("li", row.tone ?? "");
      const words = make("div");
      if (row.head) put(words, put(make("b", "", row.head), chip(row)));
      put(words, make("span", "", row.text), row.note && make("small", "", row.note));
      put(item, row.n ? make("i", "count", row.n) : put(make("i", "count"), sign(row.sign)), row.label && make("b", "role", row.label), drawn && arts[at], words);
      list.append(item);
    }
    return list;
  },
  cards(block) {
    const list = make("div", "cards");
    for (const row of block.rows) {
      const item = make("article", row.tone ?? "");
      const name = make("b", "", row.name);
      if (row.class) name.style.color = colors[row.class];
      const picture = art(row.name, "big");
      put(item, picture ?? (row.sign && put(make("i", "seal"), sign(row.sign))), put(make("div"), put(make("header"), name, chip(row)), make("p", "", row.text)));
      list.append(item);
    }
    return list;
  },
  flow(block) {
    const list = make("ol", "flow");
    for (const row of block.rows) list.append(put(make("li"), put(make("span", "arts"), ...row.names.map((name) => art(name, "big"))), make("b", "", row.names.join(" + ")), make("span", "", row.text)));
    return list;
  },
  mistakes(block) {
    const list = make("div", "mistakes");
    for (const row of block.rows) list.append(put(make("div"), make("p", "wrong", row.text), make("p", "instead", row.instead)));
    return list;
  },
  stats(block) {
    const list = make("div", "stats");
    for (const row of block.rows) {
      const bar = make("i");
      bar.style.setProperty("--share", `${row.value}%`);
      put(list, put(make("div"), make("b", "", row.name), bar, make("span", "", row.value), row.text && make("small", "", row.text)));
    }
    return list;
  },
  levels(block) {
    const list = make("ol", "levels");
    for (const row of block.rows) {
      put(list, put(make("li"), make("i", "", `Liv. ${row.level}`), art(row.name, "small"), make("b", "", row.name), row.rank && make("span", "", row.rank), row.text && make("small", "", row.text)));
    }
    return list;
  },
  talents(block) {
    const list = make("div", "talents");
    for (const tree of block.trees) {
      const rows = make("ul");
      for (const row of tree.rows) rows.append(put(make("li"), art(row.name, "small"), make("span", "", row.name), make("b", "", row.rank)));
      put(list, put(make("section"), put(make("h3", "", tree.name), make("b", "", tree.points)), rows));
    }
    return list;
  },
  phases(block) {
    const list = make("div", "phases");
    let count = 0;
    for (const phase of block.rows) {
      const rows = make("ol", "steps");
      for (const row of phase.rows) {
        count += 1;
        rows.append(put(make("li"), make("i", "count", count), art(row.name), put(make("div"), make("b", "", row.name), make("span", "", row.text))));
      }
      put(list, put(make("section"), phase.name && make("h3", "", phase.name), rows));
    }
    return list;
  },
  choice(block, open) {
    const box = make("div");
    const chips = make("span", "picks");
    const body = make("div", "blocks");
    const pick = (chosen) => {
      [...chips.children].forEach((item, index) => item.setAttribute("aria-pressed", index === chosen));
      body.replaceChildren(...draw(block.options[chosen].blocks, open));
    };
    block.options.forEach((option, index) => chips.append(button("", option.name, () => pick(index))));
    put(box, put(make("div", "head"), make("h2", "", block.text), chips), body);
    pick(0);
    return box;
  },
  beside(block, open) {
    return put(make("div", "beside"), put(make("div", "blocks"), ...draw(block.left, open)), put(make("div", "blocks"), ...draw(block.right, open)));
  },
  drawing(block, open) {
    const pane = make("div", "drawing");
    const height = block.height;
    pane.style.aspectRatio = `${WIDTH} / ${height}`;
    if (block.picture) {
      const [name, left, right, top, bottom] = block.picture;
      const image = make("i", "map");
      image.style.backgroundImage = picture(name);
      image.style.width = `${100 / (right - left)}%`;
      image.style.height = `${100 / (bottom - top)}%`;
      image.style.left = `${(-left / (right - left)) * 100}%`;
      image.style.top = `${(-top / (bottom - top)) * 100}%`;
      pane.append(image);
    } else if (block.plan) {
      pane.style.background = DARK[block.ground] ?? DARK.stone;
      pane.append(drawPlan(block.plan, height));
    } else {
      pane.style.backgroundImage = picture(GROUNDS[block.ground] ?? GROUNDS.stone);
    }
    const legend = [];
    put(pane, ...block.shapes.map(drawShape), ...block.tokens.map((row) => (row.spell ? drawSpell(row, legend) : drawToken(row, open))));
    if (!legend.length) return pane;
    return put(make("div"), pane, put(make("p", "legend"), ...legend.map((entry, index) => put(
      make("span"), badge("", index, entry.name), [entry.name, ...entry.notes].join(" · "),
    ))));
  },
  quests(block) {
    const list = make("div", "quests");
    block.rows.forEach((row, index) => {
      const item = make("details");
      item.name = "quest-step";
      item.open = index === 0;
      const facts = (rows) => rows.map((fact) => put(make("p", "fact"), make("b", "", fact.name), make("span", "", fact.text)));
      put(item, put(make("summary"), make("i", "count", index + 1), make("b", "", row.name), row.level && make("small", "", row.level)));
      const body = put(make("div"), ...facts(row.facts));
      for (const line of row.lines) {
        put(body, put(make("div", `line ${line.tone ?? ""}`), line.sign && sign(line.sign), put(make("div"), make("p", "", line.text), ...facts(line.facts))));
      }
      if (row.needs.length) body.append(put(make("p", "names"), ...row.needs.map((name) => make("span", "", name))));
      list.append(put(item, body));
    });
    return list;
  },
};

// On its own page the boss needs no name under its token: it is the title.
const nameless = (block, name) => ({
  ...block,
  ...(block.tokens && { tokens: block.tokens.map((row) => (row.text === name ? { ...row, boss: name, text: undefined } : row)) }),
  ...(block.left && { left: block.left.map((row) => nameless(row, name)), right: block.right.map((row) => nameless(row, name)) }),
});
const draw = (blocks, open) => blocks.filter((block) => Object.hasOwn(kinds, block.t)).map((block) => kinds[block.t](block, open));

// Pages ---------------------------------------------------------------------------

const colors = {};
let pictures;
// What is on screen: the entry of the list, its chapter and what was chosen in it.
const shown = { dungeons: {}, classes: {} };
const pane = (kind) => document.querySelector(`[data-view="${kind}"]`);
let guides;
let loading;
// The version of the addon that the guides were read with.
let version;

function tile(entry, about, run) {
  const item = button("cover", undefined, run);
  item.style.backgroundImage = `linear-gradient(90deg, #0a0f0de6, #0a0f0d80 45%, transparent 75%), ${picture(entry.cover)}`;
  const name = make("b", "", entry.name);
  if (entry.color) name.style.color = entry.color;
  return put(item, name, make("small", "", about));
}

const levels = (entry) => (entry.low === entry.high ? `Livello ${entry.low}` : `Livello ${entry.low}-${entry.high}`);
const count = (number) => (number === 1 ? "1 boss" : `${number} boss`);

function hero(entry, { name, about, back, side }) {
  const head = make("header", "guide");
  head.style.backgroundImage = `linear-gradient(90deg, #0a0f0de6, #0a0f0d99 34%, transparent 60%), ${picture(entry.cover)}`;
  const words = make("div");
  return put(head, put(words, button("return", `‹ ${back[0]}`, back[1]), make("h1", "", name), make("p", "", about)), side && put(make("div", "side"), ...side));
}

function chapters(rows, chosen, pick) {
  const bar = make("nav", "chapters");
  bar.setAttribute("aria-label", "Capitoli");
  rows.forEach((name, index) => {
    const item = button("", name, () => pick(index));
    if (index === chosen) item.setAttribute("aria-current", "true");
    bar.append(item);
  });
  return bar;
}

// A choice of the whole page is a menu in the picture.
function menu(label, names, chosen, pick) {
  const list = make("select");
  list.setAttribute("aria-label", label);
  names.forEach((name, index) => list.append(new Option(name, index, false, index === chosen)));
  list.addEventListener("change", () => pick(Number(list.value)));
  return list;
}

function show(kind, change) {
  // The place in the list is kept for the way back.
  const place = pane(kind);
  if (!shown[kind].key) shown[kind].top = place.scrollTop;
  Object.assign(shown[kind], change);
  render(kind);
  place.scrollTop = shown[kind].key ? 0 : shown[kind].top ?? 0;
}

function renderDungeon(place, entry, at) {
  const go = (change) => show("dungeons", change);
  const open = (boss) => go({ boss });
  open.names = entry.bosses.map((boss) => boss.name);
  if (at.boss !== undefined) {
    const boss = entry.bosses[at.boss];
    const turn = (by) => open((at.boss + by + entry.bosses.length) % entry.bosses.length);
    const before = button("", "‹", () => turn(-1));
    const after = button("", "›", () => turn(1));
    before.setAttribute("aria-label", "Boss precedente");
    after.setAttribute("aria-label", "Boss successivo");
    const names = entry.bosses.map((row, index) => `${index + 1}. ${row.name}`);
    place.replaceChildren(
      hero(entry, {
        name: boss.name,
        about: [entry.bosses.length > 1 && `Boss ${at.boss + 1} di ${entry.bosses.length}`, boss.rare && "Raro", boss.about].filter(Boolean).join(" · "),
        back: [entry.name, () => go({ boss: undefined })],
        side: entry.bosses.length > 1 && [before, menu("Cambia boss", names, at.boss, open), after],
      }),
      put(make("div", "blocks"), ...draw(boss.blocks.map((block) => nameless(block, boss.name)))),
    );
    return;
  }
  const rows = [["Percorso", () => draw(entry.overview, open)]];
  if (entry.mobs) rows.push(["Nemici", () => draw(entry.mobs)]);
  rows.push(["Boss", () => [put(make("div", "bosses"), ...entry.bosses.map((boss, index) => {
    const item = button("", undefined, () => open(index));
    return put(item, make("i", "count", index + 1), art(boss.name, "face"), put(make("span"), make("b", "", boss.name), make("small", boss.rare ? "rare" : "", boss.rare ? `Raro · ${boss.about}` : boss.about)));
  }))]]);
  const chosen = Math.min(at.chapter ?? 0, rows.length - 1);
  place.replaceChildren(
    hero(entry, { name: entry.name, about: `${levels(entry)} · ${count(entry.bosses.length)}`, back: ["Tutti", () => go({ key: undefined })] }),
    chapters(rows.map(([name]) => name), chosen, (chapter) => go({ chapter })),
    put(make("div", "blocks"), ...rows[chosen][1]()),
  );
}

const MODES = [["pve", "PvE"], ["pvp", "PvP"], ["quests", "Missioni"]];

function renderClass(place, entry, at) {
  const go = (change) => show("classes", change);
  const mode = at.mode ?? "pve";
  const modes = make("span", "picks");
  for (const [key, name] of MODES) {
    const item = button("", name, () => go({ mode: key, build: 0, chapter: 0, quest: undefined }));
    item.setAttribute("aria-pressed", key === mode);
    modes.append(item);
  }
  const back = ["Tutte", () => go({ key: undefined })];
  if (mode === "quests") {
    const quest = entry.quests[at.quest];
    const about = (row) => [`Dal livello ${row.level}`, row.about, row.races].filter(Boolean).join(" · ");
    place.replaceChildren(
      hero(entry, quest
        ? { name: quest.name, about: about(quest), back: ["Missioni", () => go({ quest: undefined })], side: [modes] }
        : { name: entry.name, about: "Missioni di classe", back, side: [modes] }),
      put(make("div", "blocks"), ...(quest ? draw(quest.blocks) : [put(make("div", "bosses wide"), ...entry.quests.map((row, index) => put(
        button("", undefined, () => go({ quest: index })), make("i", "count", row.level), put(make("span"), make("b", "", row.name), make("small", "", [row.about, row.races].filter(Boolean).join(" · "))),
      )))])),
    );
    return;
  }
  const builds = entry[mode];
  const build = builds[at.build ?? 0];
  const chosen = Math.min(at.chapter ?? 0, build.chapters.length - 1);
  place.replaceChildren(
    hero(entry, {
      name: entry.name, about: build.name, back,
      side: [modes, menu("Cambia build", builds.map((row) => row.name), at.build ?? 0, (index) => go({ build: index }))],
    }),
    chapters(build.chapters.map((row) => row.name), chosen, (chapter) => go({ chapter })),
    put(make("div", "blocks"), ...draw(build.chapters[chosen].blocks)),
  );
}

function render(kind) {
  const place = pane(kind);
  const at = shown[kind];
  if (!guides) {
    place.replaceChildren(make("p", "empty", loading === null ? "Le guide non si aprono: chiudi e riapri l'app." : "Apro le guide…"));
    return;
  }
  const entry = at.key && guides[kind].find((row) => (row.key ?? row.id) === at.key);
  if (entry) {
    (kind === "dungeons" ? renderDungeon : renderClass)(place, entry, at);
  } else if (kind === "dungeons") {
    const group = (name, raid) => [make("h2", "bare", name), put(make("div", "covers"), ...guides.dungeons.filter((row) => Boolean(row.raid) === raid)
      .map((row) => tile(row, levels(row), () => show(kind, { key: row.key, chapter: 0, boss: undefined }))))];
    place.replaceChildren(...group("Raid", true), ...group("Dungeon", false));
  } else {
    place.replaceChildren(make("h2", "bare", "Scegli una classe"), put(make("div", "covers"), ...guides.classes
      .map((row) => tile(row, `${row.pve.length + row.pvp.length} build · ${row.quests.length} missioni`, () => show(kind, { key: row.id, mode: "pve", build: 0, chapter: 0, quest: undefined })))));
  }
}

// The app gives the guides of the installed addon, or those that came with it.
async function load() {
  const found = JSON.parse(await invoke("read_guides"));
  for (const row of found.classes) colors[row.id] = row.color;
  pictures = found.pictures?.names && found.pictures.files ? found.pictures : undefined;
  guides = found;
}

window.openGuides = (kind, installed) => {
  if (installed !== version) {
    version = installed;
    guides = undefined;
    loading = undefined;
  }
  if (guides) {
    if (!pane(kind).childElementCount) render(kind);
    return;
  }
  if (!loading) {
    const own = load()
      .catch(() => { if (loading === own) loading = null; })
      .then(() => { for (const name of Object.keys(shown)) render(name); });
    loading = own;
  }
  render(kind);
};
})();
