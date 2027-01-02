// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The Web host's relay: the functions the page hands the application's WebAssembly module, which the Swift host
// calls (Sources/CStateUIWeb/CStateUIWeb.h), and the system interface - WASI - a Swift program asks of its machine.
// It keeps the DOM elements Swift makes under numbers and calls Swift back through the two functions Swift hands
// it; it decides nothing of StateUI's.
// Design: docs/design/platforms/web/runtime.md#the-relay

const decoder = new TextDecoder();
const encoder = new TextEncoder();

// WASI's error numbers the page answers with, its kinds of file, and the descriptor of the page's one directory.
const EBADF = 8, ENOENT = 44, ENOSYS = 52, ESPIPE = 70;
const CHARACTERS = 2, DIRECTORY = 3;
const ROOT = 3;

/**
 * The module's bytes as they come, `bar` - where the page has one - filled as far as they have of the length the
 * server says, where it says one of the bytes themselves, else showing no share until all are in; full from then
 * on, while the browser compiles them.
 */
async function received(response, bar) {
  const reader = response.body?.getReader?.();
  if (!reader) return response.arrayBuffer();
  const whole = response.headers.get("content-encoding") ? 0 : Number(response.headers.get("content-length")) || 0;
  if (whole === 0) bar?.removeAttribute("value");
  const parts = [];
  let length = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    parts.push(value);
    length += value.length;
    if (bar && whole > 0) bar.value = Math.min(1, length / whole);
  }
  if (bar) bar.value = 1;
  const bytes = new Uint8Array(length);
  let at = 0;
  for (const part of parts) {
    bytes.set(part, at);
    at += part.length;
  }
  return bytes;
}

// The numbers the relay shares with Swift: each object below mirrors the Swift enum its marker names, case for case
// and number for number (RelayVocabularyTests), and the relay switches over its names, never over a bare number.
// Swift: WebCanvasDrawing.Operation
const operations = { save: 0, restore: 1, translate: 2, rotate: 3, scale: 4, beginPath: 5, move: 6, line: 7, cubic: 8,
  quadratic: 9, close: 10, fill: 11, stroke: 12, text: 13 };
// Swift: TextSide
const textSides = { left: 0, center: 1, right: 2 };
// Swift: TextAlignment
const alignments = { start: 0, center: 1, end: 2 };
// Swift: WebListenerKind
const hearings = {
  enter: 0, within: 1, steps: 2, itemTap: 3, closed: 4, dismiss: 5, key: 6, shortcut: 7, activate: 8, press: 9, listKey: 10,
};
// Swift: WebPress.Pointer
const pointers = { mouse: 0, pen: 1, touch: 2 };
// Swift: WebRelay.IFrameSource
const iFrameSources = { address: 0, document: 1 };
// Swift: WebRelay.IFrameStep
const iFrameSteps = { back: 0, forward: 1, reload: 2 };
// Swift: Theme
const themes = { light: 1, dark: 2 };

/**
 * Writes `words` in the room at (`x`, `y`) `w` by `h` on `g` at `size`, its lines `height` apart, wrapped at its width:
 * across it from `anchor` at the `edge` Swift placed them at, down it as `down` says, cut to the room.
 */
function write(g, words, x, y, w, h, size, height, edge, anchor, down) {
  g.font = `${size}px system-ui, -apple-system, "Segoe UI", Roboto, sans-serif`;
  g.textBaseline = "top";
  const lines = [];
  for (const paragraph of words.split("\n")) {
    let line = "";
    for (const word of paragraph.split(" ")) {
      const tried = line ? `${line} ${word}` : word;
      if (line && g.measureText(tried).width > w) {
        lines.push(line);
        line = word;
      } else {
        line = tried;
      }
    }
    lines.push(line);
  }
  const top = down === alignments.center ? y + (h - lines.length * height) / 2
    : down === alignments.end ? y + h - lines.length * height : y;
  g.save();
  g.beginPath();
  g.rect(x, y, w, h);
  g.clip();
  g.textAlign = edge === textSides.center ? "center" : edge === textSides.right ? "right" : "left";
  lines.forEach((line, index) => g.fillText(line, anchor, top + index * height + (height - size) / 2));
  g.restore();
}

/**
 * What the page spends, second by second, with `?STATEUI_PROBE=1` in its address: the frames the browser drew and how far
 * apart, the time in Swift a frame and an event - of it, in the calls to the page - and the reads of the layout.
 * Written over the page and to the console.
 * Design: docs/design/platforms/web/runtime.md#probes
 */
function probing() {
  const zero = { drawn: 0, over: 0, longest: 0, frames: 0, swift: 0, most: 0, page: 0, calls: 0, events: 0,
    heard: 0, heardMost: 0, reads: 0 };
  let second = { ...zero }, inside = null, shown = null, stages = [];
  let last = 0;
  const drawn = (now) => {
    if (last > 0) {
      second.drawn++;
      if (now - last > 25) second.over++;
      second.longest = Math.max(second.longest, now - last);
    }
    last = now;
    requestAnimationFrame(drawn);
  };
  requestAnimationFrame(drawn);
  // Every read of the layout on the page - a box, a size, a place, a style computed - whoever reads it.
  const counted = (owner, names) => {
    for (const name of names) {
      const was = Object.getOwnPropertyDescriptor(owner, name);
      const read = was?.get ? { get() { second.reads++; return was.get.call(this); } }
        : { value(...given) { second.reads++; return was.value.apply(this, given); } };
      if (was?.get || typeof was?.value === "function") Object.defineProperty(owner, name, { ...was, ...read });
    }
  };
  counted(Element.prototype, ["getBoundingClientRect", "getClientRects", "clientWidth", "clientHeight", "scrollLeft",
    "scrollTop"]);
  counted(HTMLElement.prototype, ["offsetWidth", "offsetHeight", "offsetLeft", "offsetTop", "offsetParent"]);
  counted(SVGGraphicsElement.prototype, ["getBBox"]);
  counted(Object.hasOwn(globalThis, "getComputedStyle") ? globalThis : Window.prototype, ["getComputedStyle"]);
  setInterval(() => {
    const frames = Math.max(second.frames, 1), events = Math.max(second.events, 1);
    const lines = [
      `${second.drawn} frames drawn, ${second.over} over 25 ms, longest ${second.longest.toFixed(0)} ms`,
      `${second.frames} frames in Swift: ${(second.swift / frames).toFixed(1)} ms each, most ${second.most.toFixed(1)}`,
      `  in the page ${(second.page / frames).toFixed(1)} ms, ${Math.round(second.calls / frames)} calls a frame`,
      `${second.events} events: ${(second.heard / events).toFixed(1)} ms each, most ${second.heardMost.toFixed(1)}`,
      `${second.reads} reads of the layout`,
      ...stages,
    ];
    console.log("StateUI probe:", lines.join(" · "));
    if (!shown && document.body) {
      shown = document.createElement("div");
      shown.style.cssText = "position:fixed;left:8px;bottom:calc(env(safe-area-inset-bottom) + 8px);z-index:2147483647;"
        + "pointer-events:none;white-space:pre;font:11px/1.35 ui-monospace,Menlo,monospace;color:#fff;"
        + "background:rgba(0,0,0,0.72);padding:6px 8px;border-radius:8px";
      document.body.append(shown);
    }
    if (shown) shown.textContent = lines.join("\n");
    second = { ...zero };
  }, 1000);
  return {
    // A call into Swift - a frame or an event - timed whole; one inside another counts in the outer.
    into(kind, run) {
      if (inside) return run();
      inside = kind;
      const start = performance.now();
      try {
        return run();
      } finally {
        const spent = performance.now() - start;
        inside = null;
        if (kind === "frame") {
          second.frames++;
          second.swift += spent;
          second.most = Math.max(second.most, spent);
        } else {
          second.events++;
          second.heard += spent;
          second.heardMost = Math.max(second.heardMost, spent);
        }
      }
    },
    // The runtime's own line of its stages, `StateUI stages: …`, shown with the next second's: true where it is one.
    stages(line) {
      if (!line.startsWith("StateUI stages:")) return false;
      stages = ["Swift's stages a second:", ...line.slice(16).split(" · ").map((stage) => `  ${stage.trim()}`)];
      console.log(line);
      return true;
    },
    // A call from Swift to the page.
    relay(name, run) {
      if (inside !== "frame") return run();
      const start = performance.now();
      try {
        return run();
      } finally {
        second.page += performance.now() - start;
        second.calls++;
      }
    },
  };
}

/** The program ended, with its code. */
class Exit {
  constructor(code) { this.code = code; }
  get message() { return `the program ended with code ${this.code}`; }
}

/**
 * Loads the module at `url`, hands it the relay and the system interface, and runs its `main`. A driver hands
 * `imports` more modules, made from the page - `element(number)` and `numberOf(element)` of the relay's
 * elements, `text(pointer, length)` and `bytes(pointer, length)` of the module's memory - the program `args`
 * after its name, and hears the program's end in `exited(code)`. A driver whose imports wait for the browser -
 * `WebAssembly.Suspending` ones - says `suspends`: the program's `main` then runs as a promise, which each of them
 * sets aside while the page goes on.
 */
export async function start(url, { imports, args = [], exited, suspends = false } = {}) {
  const name = url.split("/").pop().split(/[.?]/)[0];
  const argv = [name, ...args];
  let memory, table, heard, frame, wake;
  let read = new Uint8Array(0);
  // The application's `stateui.json`, laid beside the page; nothing where none stands there.
  let carried = new Uint8Array(0);
  const probe = /[?&]STATEUI_PROBE=1(&|$)/.test(globalThis.location?.search ?? "") ? probing() : null;

  const bytes = (pointer, length) => new Uint8Array(memory.buffer, pointer, length);
  const text = (pointer, length) => decoder.decode(bytes(pointer, length));
  const data = () => new DataView(memory.buffer);

  // The DOM elements Swift made, by number, from 1; a number let go of is no element's again - what still names it,
  // an act that waited, reaches nothing - and its entry goes, so the table holds the elements standing alone.
  const elements = {};
  const movingViews = new Map();
  // The element a pointer was last captured to, while it holds it: an element the page moves lets its pointer go.
  let captured = null;
  const capture = (node, pointerId) => {
    try { node.setPointerCapture?.(pointerId); } catch { return; }
    captured = { node, pointerId };
  };
  let made = 0;
  // What the relay hung for each listener - on the page, on an element, in a web view's own document - and each wait
  // it set, which `forget` takes off.
  const hung = new Map();
  const letGo = (listener, off) => {
    if (!hung.has(listener)) hung.set(listener, []);
    hung.get(listener).push(off);
  };
  const hang = (listener, target, type, handler, options) => {
    target.addEventListener(type, handler, options);
    letGo(listener, () => target.removeEventListener(type, handler, options));
  };
  // The listeners told as the screen's density turns - a window moved to another screen, the page zoomed: one query
  // of the density standing now, asked again after each turn.
  const densities = new Set();
  let density = null, densityTurned = null;
  const followDensity = () => {
    density = matchMedia(`(resolution: ${globalThis.devicePixelRatio || 1}dppx)`);
    densityTurned = () => {
      followDensity();
      for (const listener of [...densities]) heard(listener);
    };
    density.addEventListener("change", densityTurned, { once: true });
  };
  // Asked of nobody once its last listener is let go of.
  const unfollowDensity = () => {
    density?.removeEventListener("change", densityTurned);
    density = densityTurned = null;
  };
  const keep = (node) => {
    const number = ++made;
    elements[number] = node;
    return number;
  };
  let body = 0;
  // A field's undo steps stand on the words it held: a node moved keeping its state takes its own steps off the
  // page's stack; a browser that moves none keeps them.
  // Design: docs/design/platforms/web/controls.md#a-fields-undo
  const forgetTyping = (field) => {
    const parent = field.parentNode;
    const held = document.queryCommandEnabled?.("undo") || document.queryCommandEnabled?.("redo");
    if (held && field.isConnected && parent?.moveBefore) parent.moveBefore(field, field.nextSibling);
  };

  // Apple's platforms take a shortcut with Command, the others with Control.
  const apple = /Mac|iPhone|iPad|iPod/.test(navigator.platform ?? navigator.userAgent ?? "");
  // The keys writing no character a shortcut names, by StateUI's numbers, as Swift names them (`name_keys`).
  let keyNumbers = {};
  // What a key writes as the user's layout has it, and the letter or digit of its place, each a code point - none
  // for neither - which Swift weighs (`WebShortcuts.character`).
  const keyCharacters = (key) => [
    [...key.key].length === 1 ? key.key.codePointAt(0) : 0,
    (/^Key([A-Z])$/.exec(key.code)?.[1] ?? /^Digit(\d)$/.exec(key.code)?.[1] ?? "").codePointAt(0) ?? 0,
  ];
  const dark = matchMedia("(prefers-color-scheme: dark)");
  const still = matchMedia("(prefers-reduced-motion: reduce)");
  const contrast = matchMedia("(prefers-contrast: more)");

  // Whether a question stands open over everything: the focus may stand on nothing in it.
  const asksAQuestion = () => !!document.querySelector("dialog.stateui-question[open]");
  const menuIsOpen = () => !!document.querySelector(".stateui-menu:popover-open");
  const frontPopover = () => [...document.querySelectorAll("[popover=auto]:popover-open")].pop();

  // Whether a key is taken before any shortcut: by what stands in front of the page - a question every key, a menu every key
  // with no modifier held, a popover Escape, which closes it - or by what holds the keyboard: a strip of tabs its arrows, a
  // control Return or Space, which press it as the browser does.
  // Design: docs/design/platforms/web/input.md#a-shortcuts-key
  const takenInFront = (key) => {
    const at = (selector) => !!key.target?.closest?.(selector);
    if (asksAQuestion()) return true;
    if (key.ctrlKey || key.metaKey || key.altKey) return false;
    if (!key.shiftKey && menuIsOpen()) return true;
    if (key.key === "Escape") return !!frontPopover();
    if (at('[role="tablist"]') && ["ArrowLeft", "ArrowRight", "Home", "End"].includes(key.key)) return true;
    if (key.shiftKey) return false;
    if (key.key === "Enter") return at("button, a[href], summary");
    return key.key === " " && at("button, summary, select, input:is([type=checkbox], [type=radio])");
  };

  // What the field holding the keyboard does with a key pressed: 2 where an input method composes its words - Safari
  // tells such a key as the key of number 229 - 1 where the user types into it, 0 where no field holds the keyboard.
  const typingOf = (key) => key.isComposing || key.keyCode === 229 ? 2
    : key.target?.closest?.('input, textarea, select, [contenteditable]:not([contenteditable="false"])') ? 1 : 0;

  // The field the user last typed into, which an Edit menu's own entries act on: the menu took the focus to open.
  let typedLast = null;
  document.addEventListener?.("focusin", (event) => {
    const typed = 'input, textarea, [contenteditable]:not([contenteditable="false"])';
    if (event.target?.matches?.(typed)) typedLast = event.target;
  });

  // The keyboard in a strip of tabs and in a menu: the arrows go from one to the next - across a strip, as its words
  // run - Home and End to the first and the last; a tab is selected as the keyboard reaches it, and the arrow towards a
  // submenu opens it.
  document.addEventListener?.("keydown", (key) => {
    const within = key.target?.closest?.('[role="tablist"], [role="menu"]');
    if (!within || key.defaultPrevented || key.altKey || key.ctrlKey || key.metaKey) return;
    const menu = within.getAttribute("role") === "menu";
    const rtl = getComputedStyle(within).direction === "rtl";
    const entry = ':is([role="menuitem"], [role="menuitemcheckbox"], [role="menuitemradio"])';
    // A section's and a picker's groups stand in their menu as their entries do: the arrows go through them as through
    // the menu's own items, never into a submenu's.
    const items = (menu ? [...within.querySelectorAll(entry)].filter((c) => c.closest('[role="menu"]') === within)
      : [...within.children]).filter((c) => c.matches(menu ? `${entry}:not(:disabled)` : '[role="tab"]'));
    const at = items.indexOf(key.target.closest(menu ? entry : '[role="tab"]'));
    const [back, on] = menu ? ["ArrowUp", "ArrowDown"] : rtl ? ["ArrowRight", "ArrowLeft"] : ["ArrowLeft", "ArrowRight"];
    if (menu && key.key === (rtl ? "ArrowLeft" : "ArrowRight") && key.target.getAttribute("aria-haspopup") === "menu") {
      key.preventDefault();
      key.target.click();
      const inner = [...within.querySelectorAll(":scope > .stateui-menu")].find((m) => m.matches(":popover-open"));
      inner?.querySelector(':is([role="menuitem"], [role="menuitemcheckbox"], [role="menuitemradio"]):not(:disabled)')?.focus();
      return;
    }
    const next = key.key === on ? at + 1 : key.key === back ? (at < 0 ? items.length - 1 : at - 1)
      : key.key === "Home" ? 0 : key.key === "End" ? items.length - 1 : null;
    if (next === null || items.length === 0) return;
    key.preventDefault();
    const reached = items[(next + items.length) % items.length];
    reached.focus();
    if (!menu) reached.click();
  });
  // Safari on a phone lays its bar over the foot of the page and paints there what stands in the page: marked so, the
  // window reaches under it. What the browser would scroll into sight - a dialog shown, a button focused - is its own
  // scroller's to show, so the page goes back before it is painted. Zoomed in, the user moves it; while the user types,
  // the browser does, showing the field over the keyboard, and the page goes back as the field lets go.
  // Design: docs/design/platforms/web/pages.md#under-the-browsers-bar
  const wholePage = globalThis.document?.documentElement;
  if (wholePage?.dataset && globalThis.CSS?.supports?.("-webkit-touch-callout", "none")) wholePage.dataset.covered = "";

  // THE DOCUMENT SCROLLS IN THE PLACE OF A PAGE'S ONE SCROLLER, as only its scroll shrinks the bar of a phone's browser:
  // the rows stand in the document, what stands over them is fixed to the page, and the host goes on asking the scroller,
  // which the relay answers for from the document. Whatever else comes - a dialog, another page - takes the scroller back
  // into the window first, at the same place.
  // Design: docs/design/platforms/web/pages.md#the-document-scrolls
  let inDocument = null, documentTop = 0, touches = 0, movedInside = -Infinity, askedLater = null;
  // The scrollers out of sight as the document let go of them, each with its place, which it stands at as it is seen.
  const keptPlaces = new Map();
  const isSeen = (node) => node.isConnected && node.checkVisibility();
  const standsInDocument = (node) => !!node && node === inDocument?.scroller;
  const opacityOf = (color) => color.startsWith("rgba(") ? parseFloat(color.split(",")[3])
    : color.includes("/") ? parseFloat(color.split("/")[1]) : color === "transparent" ? 0 : 1;
  // Whether rows in `node` could run on past it and what is fixed in it stay fixed to the page: nothing there cuts, moves
  // or filters, and its ground is one color or none.
  const letsRowsOn = (node, isScroller) => {
    const look = getComputedStyle(node);
    const plain = ["transform", "translate", "scale", "rotate", "filter", "backdropFilter", "webkitBackdropFilter", "perspective",
      "clipPath", "maskImage", "willChange", "backgroundImage"].every((name) => ["none", "auto", "", undefined].includes(look[name]));
    return plain && !/paint|layout|content|strict/.test(look.contain) && (isScroller || look.overflowY === "visible")
      && [0, 1].includes(opacityOf(look.backgroundColor)) && node.getAnimations().length === 0;
  };
  // The page's one scroller with the elements from it to the window and the views standing over its rows; null where the
  // page is of another shape.
  const scrollerForDocument = () => {
    if (wholePage?.dataset?.shrinks === undefined) return null;
    if (inDocument && (globalThis.visualViewport?.scale ?? 1) > 1.01) return inDocument;
    const windows = document.querySelectorAll(".stateui-window");
    if (windows.length !== 1 || document.querySelector("dialog[open], .stateui-split, .stateui-loading")) return null;
    const scrollers = [...windows[0].querySelectorAll("[data-page-scroller]")].filter((each) => isSeen(each) && !each.closest("[inert]"));
    const [scroller] = scrollers;
    if (scrollers.length !== 1 || !scroller.matches(".stateui-scroller") || scroller.style.overflowX !== "hidden"
      || scroller.style.overflowY === "hidden" || !letsRowsOn(scroller, true)) return null;
    const path = [], over = [];
    for (let at = scroller; at !== windows[0]; at = at.parentElement) {
      const holder = at.parentElement;
      if (!letsRowsOn(holder)) return null;
      for (const beside of holder.children) {
        if (beside === at || !isSeen(beside)
          || beside.matches(".stateui-safe-area, .stateui-overlays, .stateui-foot-bar, .stateui-window > .stateui-bar")) continue;
        if (!["absolute", "fixed"].includes(getComputedStyle(beside).position)) return null;
        over.push(beside);
      }
      path.push(holder);
    }
    if (standsInDocument(scroller)) return { scroller, path, over };
    const box = scroller.getBoundingClientRect(), whole = windows[0].getBoundingClientRect();
    const fills = Math.abs(box.left) < 1 && Math.abs(box.top) < 1 && Math.abs(box.right - whole.right) < 1 && Math.abs(box.bottom - whole.bottom) < 1;
    if (!fills) return null;
    if (scroller.scrollHeight - scroller.clientHeight > 1) return { scroller, path, over };
    // Too few rows to scroll: asked again as they grow.
    if (scroller.firstElementChild) growing?.observe(scroller.firstElementChild);
    return null;
  };
  const growing = typeof ResizeObserver === "undefined" ? null : new ResizeObserver(() => standTheDocument());
  const mark = ({ scroller, path, over }) => {
    const whole = path.at(-1).getBoundingClientRect();
    scroller.dataset.documentScroller = "";
    for (const each of [scroller, ...path]) {
      if (opacityOf(getComputedStyle(each).backgroundColor) === 0) each.dataset.documentGround = "";
    }
    for (const each of over) {
      if (each.dataset.documentPin !== undefined) continue;
      const box = each.getBoundingClientRect();
      // What stands along the foot follows it as the browser's bar shrinks.
      const along = box.width > whole.width / 2 && box.top > whole.height / 2;
      each.dataset.documentPin = along ? "foot" : "";
    }
  };
  const unmark = () => {
    for (const name of ["document-scroller", "document-ground", "document-pin"]) {
      for (const each of document.querySelectorAll(`[data-${name}]`)) each.removeAttribute(`data-${name}`);
    }
  };
  // Stands `scroller` at `top` in the window. Near the end the window's scroller is short of it until the host has said how
  // much more it keeps clear at its foot: lent that room, it gives it back once it reaches so far by itself.
  const standAt = (scroller, top) => {
    scroller.scrollTop = top;
    if (scroller.scrollTop >= top - 1) return;
    scroller.dataset.documentLent = "";
    scroller.scrollTop = top;
    const lent = scroller.scrollHeight;
    delete scroller.dataset.documentLent;
    const room = lent - scroller.scrollHeight;
    scroller.dataset.documentLent = "";
    scroller.scrollTop = top;
    let frames = 30;
    const giveBack = () => {
      if (isSeen(scroller) && scroller.scrollHeight - room - scroller.clientHeight < top - 1 && --frames > 0) return requestAnimationFrame(giveBack);
      delete scroller.dataset.documentLent;
    };
    requestAnimationFrame(giveBack);
  };
  // The page at its start. A browser told so alone may hold it where it had it, or at the end of what is left of a page
  // grown short: cut where the browser shows it for a moment, it has nowhere else to stand.
  let cutting = null;
  const cutToTheStart = () => {
    wholePage.dataset.cut = "";
    scrollTo({ left: 0, top: 0, behavior: "instant" });
    clearTimeout(cutting);
    cutting = setTimeout(() => { delete wholePage.dataset.cut; standStill(); }, 100);
  };
  const giveTheScrollerBack = () => {
    const { scroller } = inDocument, top = isSeen(scroller) ? scrollY : documentTop;
    inDocument = null;
    unmark();
    delete wholePage.dataset.document;
    cutToTheStart();
    if (isSeen(scroller)) standAt(scroller, top);
    else keptPlaces.set(scroller, top);
  };
  const standTheDocument = () => {
    const found = scrollerForDocument();
    if (inDocument && found?.scroller === inDocument.scroller) {
      if (found !== inDocument) mark(inDocument = found);
      return;
    }
    if (inDocument) giveTheScrollerBack();
    for (const [scroller, top] of keptPlaces) {
      if (!scroller.isConnected) keptPlaces.delete(scroller);
      if (!isSeen(scroller)) continue;
      keptPlaces.delete(scroller);
      standAt(scroller, top);
    }
    if (!found) return;
    // A finger on the page, and the throw it leaves, are the scroller's to the end.
    if (touches > 0 || performance.now() - movedInside < 200) {
      clearTimeout(askedLater);
      askedLater = setTimeout(standTheDocument, 250);
      return;
    }
    growing?.disconnect();
    delete wholePage.dataset.cut;
    documentTop = found.scroller.scrollTop;
    mark(inDocument = found);
    wholePage.dataset.document = "";
    scrollTo({ left: 0, top: documentTop, behavior: "instant" });
  };
  const pageTurns = typeof MutationObserver === "undefined" ? null : new MutationObserver(standTheDocument);
  const followTheDocument = () => {
    pageTurns.disconnect();
    if (wholePage.dataset.shrinks === undefined) return inDocument && giveTheScrollerBack();
    history.scrollRestoration = "manual";
    pageTurns.observe(document.body, { childList: true, subtree: true, attributes: true,
      attributeFilter: ["hidden", "open", "inert", "data-page-scroller", "data-arriving", "data-returning", "data-leaving", "data-covered"] });
    standTheDocument();
  };
  if (pageTurns && wholePage?.dataset) {
    new MutationObserver(followTheDocument).observe(wholePage, { attributes: true, attributeFilter: ["data-shrinks"] });
    for (const name of ["animationend", "animationcancel"]) document.addEventListener(name, standTheDocument, true);
    globalThis.addEventListener("resize", standTheDocument);
    const touched = (touch) => { touches = touch.touches.length; };
    for (const name of ["touchstart", "touchend", "touchcancel"]) document.addEventListener(name, touched, { capture: true, passive: true });
    document.addEventListener("scroll", (scroll) => { if (scroll.target !== document) movedInside = performance.now(); }, true);
    if (wholePage.dataset.covered !== undefined) wholePage.dataset.shrinks = "";
  }
  const scrollOffset = (node) => standsInDocument(node) ? [scrollX, scrollY] : [node?.scrollLeft ?? 0, node?.scrollTop ?? 0];
  // What the host asks of a scroller by name, answered from the document that scrolls for it.
  const documentNumbers = {
    scrollLeft: () => scrollX, scrollTop: () => scrollY, scrollWidth: () => wholePage.clientWidth,
    scrollHeight: () => wholePage.scrollHeight, clientWidth: () => wholePage.clientWidth, clientHeight: () => innerHeight,
  };

  // A page its browser took the keyboard from - its own bar was pressed - is typed in no more, though the field is its
  // active element still.
  const isTypedIn = () => document.hasFocus() && !!document.activeElement?.matches?.('input, textarea, [contenteditable]:not([contenteditable="false"])');
  const staysPut = () => !inDocument && wholePage?.dataset?.covered !== undefined && (globalThis.visualViewport?.scale ?? 1) <= 1.01;
  let movedForTheKeyboard = false, keyboardGoes = null;
  const standStill = () => {
    if (!staysPut() || (scrollX === 0 && scrollY === 0)) return;
    if (isTypedIn()) movedForTheKeyboard = true;
    else if (!movedForTheKeyboard) scrollTo(0, 0);
  };
  // A browser that moved the page for its keyboard can refuse to scroll it back: it is cut to its start, once the keyboard
  // has gone.
  const standStillAfterTheKeyboard = () => {
    if (!movedForTheKeyboard) return standStill();
    clearTimeout(keyboardGoes);
    keyboardGoes = setTimeout(() => {
      if (isTypedIn()) return;
      movedForTheKeyboard = false;
      if (staysPut()) cutToTheStart();
    }, 300);
  };
  globalThis.addEventListener?.("scroll", () => {
    if (!inDocument) return standStill();
    if (isSeen(inDocument.scroller)) documentTop = scrollY;
    inDocument.scroller.dispatchEvent(new Event("scroll"));
  });
  document.addEventListener?.("focusout", () => setTimeout(standStillAfterTheKeyboard));
  globalThis.addEventListener?.("blur", standStillAfterTheKeyboard);
  globalThis.visualViewport?.addEventListener?.("resize", standStillAfterTheKeyboard);
  // The keys that scroll the page, where they would reach nothing: the browser scrolls the scroller the keyboard or the
  // last press is in, and a page's is an element inside the window. Keys coming fast add up to one way, as its own do.
  // Design: docs/design/platforms/web/input.md#the-keys-that-scroll-the-page
  const scrollers = ".stateui-scroller, .stateui-items";
  let pressedIn = null, aimed = null;
  document.addEventListener?.("pointerdown", (press) => { pressedIn = press.target?.closest?.(scrollers) ?? null; }, true);
  globalThis.addEventListener?.("keydown", (key) => {
    if (key.defaultPrevented || key.altKey || key.ctrlKey || key.metaKey || (key.shiftKey && key.key !== " ")) return;
    const at = key.target;
    if (menuIsOpen()) return;
    if (at === document.body ? pressedIn?.isConnected && pressedIn.checkVisibility()
      : key.key === " " || !at?.matches?.("button, a") || at.closest(`${scrollers}, [popover], [role="menu"]`)) return;
    const over = [...document.querySelectorAll("dialog[open]")].at(-1) ?? document;
    const room = (scroller) => scroller.clientWidth * scroller.clientHeight;
    const [scroller] = [...over.querySelectorAll("[data-page-scroller]")]
      .filter((each) => each.checkVisibility() && !each.closest("[inert]") && each.clientHeight < each.scrollHeight)
      .sort((one, other) => room(other) - room(one));
    if (!scroller) return;
    const reach = scroller.scrollHeight - scroller.clientHeight, page = scroller.clientHeight * 0.875;
    const by = { ArrowUp: -40, ArrowDown: 40, PageUp: -page, PageDown: page, " ": key.shiftKey ? -page : page, Home: -reach, End: reach }[key.key];
    if (by === undefined) return;
    key.preventDefault();
    const now = performance.now();
    const from = aimed?.scroller === scroller && now - aimed.since < 400 ? aimed.top : scroller.scrollTop;
    aimed = { scroller, since: now, top: Math.min(Math.max(from + by, 0), reach) };
    const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
    scroller.scrollTo({ top: aimed.top, behavior: still ? "instant" : "smooth" });
  });
  // Tab that takes the keyboard out of an open menu closes it: the keys are the page's again - as the focus moves, before the
  // next key comes, or as Tab is let go of where it leaves the focus on nothing.
  let tabbing = false;
  const leftTheMenu = (at) => {
    if (!at?.closest?.(".stateui-menu:popover-open")) {
      document.querySelectorAll(".stateui-menu:popover-open").forEach((menu) => menu.hidePopover());
    }
  };
  document.addEventListener?.("keydown", (key) => { tabbing = key.key === "Tab"; }, true);
  document.addEventListener?.("focusin", (focus) => { if (tabbing) leftTheMenu(focus.target); });
  document.addEventListener?.("keyup", (key) => {
    if (key.key !== "Tab") return;
    tabbing = false;
    leftTheMenu(key.target);
  });

  // A button can keep focus on a field. End bar editing even when the target takes no focus of its own.
  document.addEventListener?.("pointerdown", (down) => {
    const field = document.activeElement;
    const search = field?.closest?.(".stateui-bar-search-part");
    if (down.button === 0 && search && !search.contains(down.target)) field.blur();
  }, true);

  // A button pressed leaves the keyboard with the field typed in; a divider pressed leaves it wherever it stands, as a
  // platform's own split view does - the keyboard still reaches it by Tab.
  let dragButtonPress = null;
  document.addEventListener?.("mousedown", (down) => {
    dragButtonPress = null;
    const held = document.activeElement;
    if (down.target?.closest?.(".stateui-split-divider")) return down.preventDefault();
    const button = down.target?.closest?.("button");
    if (!button || !held?.matches?.("input, textarea, [contenteditable]")) return;
    if (!button.draggable) return down.preventDefault();
    // The browser needs the whole press to start a drag; return the keyboard once it lets go.
    dragButtonPress = { button, field: held };
  }, true);
  const endDragButtonPress = () => {
    const press = dragButtonPress;
    dragButtonPress = null;
    if (press?.field.isConnected && document.activeElement === press.button) press.field.focus({ preventScroll: true });
  };
  document.addEventListener?.("mouseup", endDragButtonPress, true);
  document.addEventListener?.("dragend", endDragButtonPress, true);
  globalThis.addEventListener?.("blur", () => { dragButtonPress = null; });

  // What the event being heard carries, as Swift reads it: its clicks, where the pointer is in the listening element,
  // the pointer's number, where it is on the page, its kind and its button, a wheel's turn and whether a key turned it
  // into a pinch, a pinch's scale, the listening element's width and height, and whether a click on a label passes to
  // its control; and the event itself, which a pointer is captured by.
  let event = [0, 0, 0];
  let happening = null;
  // A web view hears the user over its frame's own document where it is of the page's site: the pointer, a click and
  // the wheel there, told where they are in the view, heard again after every load. Coming and going it hears itself.
  const framesForward = new Set(["pointerdown", "pointermove", "pointerup", "pointercancel", "click", "wheel"]);

  // Whether a press still down is opening a menu now: a held finger, or a right click - a Mac's browser asks for the
  // menu as the button goes down. Its release comes beside the menu - the press went down before the menu stood -
  // which the browser's light dismiss would take for a press beside it and close the menu at once (WebKit does): so
  // such a menu closes by the page's own light dismiss, on a press beside it or Escape, and is the browser's again
  // once closed.
  let heldOpen = false;
  // Whether what heard the last asking for a menu showed one.
  let popoverShown = false;
  // What stood open beside the press under way as it went down - each popover and menu with the element it stands by -
  // till the press has done all it does: the popover's own button, pressed again, closes it and opens none anew.
  // Design: docs/design/platforms/web/pages.md#pressed-again
  let besidePress = [], pressDone = 0;
  const pressEnds = (wait) => { clearTimeout(pressDone); pressDone = setTimeout(() => { besidePress = []; }, wait); };
  globalThis.addEventListener?.("pointerdown", (down) => {
    clearTimeout(pressDone);
    besidePress = [...document.querySelectorAll("[popover]:popover-open")].filter((open) => !open.contains(down.target));
  }, true);
  globalThis.addEventListener?.("pointerup", () => pressEnds(500), true);
  globalThis.addEventListener?.("click", () => pressEnds(100), true);
  // The fragment of the page's address as its history last moved, and whether that move moved it - a link into the
  // page, not the way back: decided once a move, before any listener of the page's history hears it.
  let fragment = location.hash;
  let fragmentMoved = false;
  globalThis.addEventListener?.("popstate", () => {
    fragmentMoved = location.hash !== fragment;
    fragment = location.hash;
  });
  const standsPastItsPress = (menu) => {
    menu.popover = "manual";
    const beside = (down) => { if (!menu.contains(down.target)) menu.hidePopover(); };
    // Escape closes the submenu open in it first, which is the browser's own; then this menu alone, not the sheet under it.
    // One gone already, still hearing, leaves the key to the menu opened after it.
    const escape = (key) => {
      if (key.key !== "Escape" || key.defaultPrevented || typingOf(key) === 2 || asksAQuestion()) return;
      if (!menu.matches(":popover-open") || menu.querySelector(":popover-open")) return;
      key.preventDefault();
      key.stopPropagation();
      menu.hidePopover();
    };
    document.addEventListener("pointerdown", beside, true);
    document.addEventListener("keydown", escape, true);
    menu.addEventListener("toggle", function gone(toggle) {
      if (toggle.newState !== "closed") return;
      document.removeEventListener("pointerdown", beside, true);
      document.removeEventListener("keydown", escape, true);
      menu.removeEventListener("toggle", gone);
      menu.popover = "auto";
    });
  };
  // `handler` hears `named` over the frame's own document of the web view `node` - each document the frame loads -
  // each event told where it is on the page, until `forget` takes it off for `listener`.
  const forwardFromFrame = (listener, node, named, handler, options) => {
    const frame = node.querySelector(":scope > iframe");
    if (!frame) return;
    const told = (happened) => {
      const box = frame.getBoundingClientRect();
      handler(new Proxy(happened, {
        get: (event, name) => name === "clientX" ? event.clientX + box.left
          : name === "clientY" ? event.clientY + box.top
          : typeof event[name] === "function" ? event[name].bind(event) : event[name],
      }));
    };
    let heardIn = null;
    // A document the page cannot reach is heard by nobody: the one heard before is let go all the same.
    const listen = () => {
      let inner = null;
      try { inner = frame.contentDocument; } catch {}
      if (inner === heardIn) return;
      heardIn?.removeEventListener(named, told, options);
      heardIn = inner;
      inner?.addEventListener(named, told, options);
    };
    hang(listener, frame, "load", listen);
    letGo(listener, () => {
      heardIn?.removeEventListener(named, told, options);
      heardIn = null;
    });
    listen();
  };

  // Whether a press went down on a control of another element inside `node` - a button, a field, a view hearing its
  // own taps - whose press it is; one on the element's own parts is the element's.
  const pressedInside = (node, down) => {
    const inner = down.target?.closest?.("[data-control], [data-taps]");
    return !!inner && inner !== node && node.contains(inner);
  };

  // Follows the finger or the button `down` began in the page itself, till it lets go: a cell or a view around may take the
  // pointer for its own press, and `node` hears no more of it. Returns what ends the following.
  const followPress = (node, down, moved, over) => {
    const ended = new AbortController();
    const page = node.isConnected ? node.ownerDocument : node;
    const end = () => { ended.abort(); over(); };
    const hear = (named, handler) => page.addEventListener(named, (told) => {
      if (told.pointerId === down.pointerId) handler(told);
    }, { capture: true, signal: ended.signal });
    hear("pointermove", moved);
    for (const named of ["pointerup", "pointercancel"]) hear(named, end);
    // iOS's WebKit tells no cancel as it scrolls what holds the element.
    page.addEventListener("scroll", (scroll) => { if (scroll.target?.contains?.(node)) end(); },
      { capture: true, signal: ended.signal });
    return () => ended.abort();
  };

  // A click on a label beside its control, which the browser clicks the control for next.
  const passesToControl = (happened) => {
    const label = happened?.type === "click" ? happened.target?.closest?.("label") : null;
    const control = label?.control;
    return !!control && !control.disabled && !control.contains(happened.target);
  };
  // A wheel's turn in pixels, whatever the browser measured it in: lines of sixteen, or pages of the element.
  const pixels = (happened, delta, page) =>
    happened?.deltaMode === 1 ? delta * 16 : happened?.deltaMode === 2 ? delta * (page ?? 0) : delta;
  const hearing = (listener, element) => (happened) => {
    const box = element.getBoundingClientRect?.() ?? { left: 0, top: 0 };
    event = [happened?.detail ?? 0, (happened?.clientX ?? 0) - box.left, (happened?.clientY ?? 0) - box.top,
      happened?.pointerId ?? 0, happened?.clientX ?? 0, happened?.clientY ?? 0, pointers[happened?.pointerType] ?? pointers.mouse,
      happened?.button ?? 0, happened?.deltaY ?? 0, happened?.ctrlKey ? 1 : 0, happened?.scale ?? 1,
      box.width ?? 0, box.height ?? 0, passesToControl(happened) ? 1 : 0,
      pixels(happened, happened?.deltaX ?? 0, box.width), pixels(happened, happened?.deltaY ?? 0, box.height),
      happened?.timeStamp ?? 0, happened?.deltaMode ?? 0, happened?.deltaX ?? 0, happened?.rotation ?? 0,
      happened?.altKey ? 1 : 0, happened?.isComposing ? 1 : 0, happened?.target === element ? 1 : 0,
      captured && captured.node !== element && captured.pointerId === happened?.pointerId
        && captured.node.hasPointerCapture?.(captured.pointerId) ? 1 : 0];
    happening = happened;
    try {
      heard(listener);
    } finally {
      happening = null;
    }
  };
  const resized = typeof ResizeObserver === "undefined" ? null
    : new ResizeObserver((entries) => { for (const entry of entries) entry.target.stateuiResized?.(); });
  const doubles = (into, values) => new Float64Array(memory.buffer, into, values.length).set(values);

  // The application's own scripts: what they answer the application, and what they tell it.
  const scripts = (globalThis.StateUI ??= { acts: {}, told: new Map(), tell(name, words) { this.told.set(name, String(words ?? "")); this.heard?.(name); } });
  const hearers = new Map();
  let answer = "";
  scripts.heard = (name) => {
    for (const listener of hearers.get(name) ?? []) {
      answer = scripts.told.get(name) ?? "";
      heard(listener);
    }
  };

  // The files the user opens and saves, each kept under a number of its own - a `File`, or the handle of one the
  // browser saved - and what a file's act tells its listener: event 1 kept, 0 broken, the words `file_words` reads.
  // A page a test drives (`stateui.holdsFiles`) shows no dialog and launches nothing: the test answers from files
  // of its own, as the user would choose them, and reads what was launched.
  const files = [null];
  let fileAnswer = "";
  let requestAnswer = { words: "", body: new Uint8Array(0) };
  // What stops each request under way, by the listener waiting for it.
  const requestsUnderWay = new Map();
  let dragWords = "";
  // A private value, dragged now: its node, where the pointer stands on the page, and what tells its listener.
  let partDrag = null;
  const partKind = "application/x-stateui-local-value";
  // A view the browser's drag lifts is pictured as it is seen: a background letting through what stands behind it is
  // laid over those behind it, down to the first that hides what is under it, until the drag has taken its picture.
  // Safari on iOS lays the picture on a platter of its own - white, or black in the dark - whose corners showed past a
  // rounded view's: there the picture is a copy of the view on a square of what stands behind it, as large as its box.
  // Design: docs/design/platforms/web/input.md#a-drag-between-views
  const translucent = (color) => /^rgba\(|\/\s*(0?\.\d+|\d+%)\)$/.test(color);
  const behind = (from) => {
    const layers = [];
    for (let at = from; at; at = at.parentElement) {
      const color = getComputedStyle(at).backgroundColor;
      if (!color || color === "transparent" || /(,|\/)\s*0\)$/.test(color)) continue;
      layers.push(color);
      if (!translucent(color)) break;
    }
    if (!layers.length || translucent(layers.at(-1))) layers.push("Canvas");
    return layers;
  };
  const paint = (style, layers) => {
    style.backgroundImage = layers.slice(0, -1).map((c) => `linear-gradient(${c}, ${c})`).join(", ") || "none";
    style.backgroundColor = layers.at(-1);
  };
  const onAPlatter = () => /iPhone|iPad|iPod/.test(navigator.userAgent)
    || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
  const liftedAsSeen = (node, start) => {
    node.stateuiPictured?.();
    if (getComputedStyle(node).backgroundImage !== "none") return;
    const platter = onAPlatter();
    const own = behind(node);
    if (own.length === 1 && own[0] === getComputedStyle(node).backgroundColor && !platter) return;
    const was = [node.style.backgroundImage, node.style.backgroundColor];
    paint(node.style, own);
    // The background stands again once the picture is taken, or before the application writes another (`set_style`).
    node.stateuiPictured = () => {
      node.stateuiPictured = null;
      [node.style.backgroundImage, node.style.backgroundColor] = was;
    };
    setTimeout(() => node.stateuiPictured?.(), 0);
    if (!platter || !start.dataTransfer?.setDragImage) return;
    const box = node.getBoundingClientRect(), seen = getComputedStyle(node);
    const picture = document.createElement("div");
    picture.style.cssText = `position: fixed; left: ${-box.width - 64}px; top: 0; width: ${box.width}px;
      height: ${box.height}px; pointer-events: none; color: ${seen.color}; font-family: ${seen.fontFamily};`;
    paint(picture.style, behind(node.parentElement));
    const copy = node.cloneNode(true);
    for (const named of [copy, ...copy.querySelectorAll("[id], [data-identifier]")]) {
      named.removeAttribute("id");
      named.removeAttribute("data-identifier");
    }
    Object.assign(copy.style, { position: "absolute", inset: "0", margin: "0", transform: "none" });
    picture.append(copy);
    document.body.append(picture);
    start.dataTransfer.setDragImage(picture, start.clientX - box.left, start.clientY - box.top);
    setTimeout(() => picture.remove(), 0);
  };
  const settle = (listener, kept, words) => { fileAnswer = words; event = [kept ? 1 : 0]; heard(listener); };
  const chosen = (list) => list.map((file) => `${files.push(file) - 1}\u001F${file.name}`).join("\u001F");
  const testing = () => (globalThis.stateui?.holdsFiles ? globalThis.stateui : null);
  const fileOf = async (kept) => (kept?.getFile ? await kept.getFile() : kept);
  const typeOf = (name) => ({ txt: "text/plain", md: "text/markdown", html: "text/html", htm: "text/html",
    csv: "text/csv", json: "application/json", xml: "application/xml", pdf: "application/pdf", png: "image/png",
    jpg: "image/jpeg", jpeg: "image/jpeg", gif: "image/gif", svg: "image/svg+xml" })[name.split(".").pop().toLowerCase()] ?? "";
  // The address of a file handed to the browser - saved, or opened in a window: the relay holds the last one alone,
  // which the browser may still be reading, and lets the one before go.
  let handed = null;
  const handOver = (file) => {
    if (handed) URL.revokeObjectURL(handed);
    return (handed = URL.createObjectURL(file));
  };
  // A window opened now, while the user's press lets the page open one, and sent to the file once it is read.
  const openWindow = (address) => {
    const opened = window.open("", "_blank");
    if (!opened) return false;
    opened.opener = null;
    Promise.resolve(address).then((where) => { opened.location.href = where; });
    return true;
  };

  const relay = {
    start: (heardIndex, frameIndex) => {
      heard = table.get(heardIndex);
      frame = table.get(frameIndex);
      if (probe) {
        const [hear, draw] = [heard, frame];
        heard = (listener) => probe.into("event", () => hear(listener));
        frame = (time) => probe.into("frame", () => draw(time));
      }
    },
    body: () => body || (body = keep(document.body)),
    name_keys: (numbers, count, words, length) => {
      const list = new Float64Array(memory.buffer, numbers, count).slice();
      keyNumbers = Object.fromEntries(text(words, length).split("\u0000").map((name, at) => [name, list[at]]));
    },
    create: (tag, length) => keep(document.createElement(text(tag, length))),
    create_vector: (tag, length) => keep(document.createElementNS("http://www.w3.org/2000/svg", text(tag, length))),
    read_shape_bounds: (element, into) => {
      let box = { x: 0, y: 0, width: 0, height: 0 };
      try { box = elements[element]?.getBBox?.() ?? box; } catch {}
      doubles(into, [box.x, box.y, box.width, box.height]);
    },
    // A number let go of is no element's again: what reaches it does nothing.
    release: (element) => {
      const node = elements[element];
      if (!node) return;
      if (captured?.node === node) captured = null;
      // The field last typed into goes with it, or with what holds it: nothing keeps a field that left.
      if (typedLast && node.contains(typedLast)) typedLast = null;
      resized?.unobserve(node);
      node.stateuiNearness?.unobserve(node);
      node.stateuiDocuments?.forEach((address) => URL.revokeObjectURL(address));
      node.remove();
      delete elements[element];
    },
    // Keep a live subtree connected while its former ancestors are taken out, and remember its keyboard owner.
    begin_move: (element) => {
      const node = elements[element];
      if (!node?.isConnected || movingViews.has(node)) return 0;
      const focus = node.contains(document.activeElement) ? document.activeElement : null;
      const slot = document.createElement("span");
      slot.hidden = true;
      movingViews.set(node, { slot, focus });
      // Keep embedded documents connected while the old panel or its ancestors leave.
      if (document.body.moveBefore) document.body.moveBefore(node, null);
      return 1;
    },
    finish_move: (element, available) => {
      const node = elements[element], move = movingViews.get(node);
      if (!move) return;
      const { slot, focus } = move;
      const into = slot.parentNode;
      if (into) {
        if (into.moveBefore && into.isConnected && node.isConnected) into.moveBefore(node, slot);
        else into.insertBefore(node, slot);
        slot.remove();
      }
      movingViews.delete(node);
      if (available && focus?.isConnected && focus !== document.activeElement) focus.focus({ preventScroll: true });
    },
    insert: (parent, child, index) => {
      const into = elements[parent], node = elements[child];
      if (!into || !node) return;
      const at = into.children[index] ?? null;
      const moving = movingViews.get(node);
      if (moving) {
        if (at !== moving.slot) into.insertBefore(moving.slot, at);
        return;
      }
      if (at === node) return;
      // Moved among its siblings by the browser's own move where it has one: taken out and put in, a document in it is loaded anew.
      const place = (part, before) => {
        if (into.moveBefore && into.isConnected && part.parentNode === into) into.moveBefore(part, before);
        else into.insertBefore(part, before);
      };
      // An element holding the keyboard or a pointer stays where it is - moved, it would let either go - and what
      // stood before it moves after it instead.
      const pointerHolder = captured?.node.hasPointerCapture?.(captured.pointerId) ? captured.node : null;
      const held = [document.activeElement, pointerHolder].some((holder) => holder && node.contains(holder));
      if (at && held && node.parentNode === into
        && at.compareDocumentPosition(node) & Node.DOCUMENT_POSITION_FOLLOWING) {
        const after = node.nextSibling;
        for (let each = at; each !== node;) {
          const next = each.nextSibling;
          place(each, after);
          each = next;
        }
        return;
      }
      place(node, at);
    },
    detach: (element) => {
      const node = elements[element];
      if (node && !movingViews.has(node)) node.remove();
    },
    // Stands the element out of its layout's flow where it is drawn, at the size it is laid out, deaf to input and
    // out of what assistive technology meets: a view kept as it leaves. Where it is drawn is measured, never
    // worked out: a step of a hundred pixels says how far a pixel of its position moves it on the screen, whichever
    // ancestor that position is counted from and however that ancestor is moved or scaled.
    // Design: docs/design/platforms/web/layout.md#a-view-kept-as-it-leaves
    stand_out: (element) => {
      const node = elements[element];
      if (!node?.isConnected) return;
      const before = node.getBoundingClientRect(), computed = getComputedStyle(node), style = node.style;
      const [width, height] = [parseFloat(computed.width), parseFloat(computed.height)];
      const set = (name, value) => style.setProperty(name, value);
      set("width", `${Number.isNaN(width) ? node.offsetWidth : width}px`);
      set("height", `${Number.isNaN(height) ? node.offsetHeight : height}px`);
      for (const name of ["min-width", "min-height"]) set(name, "0");
      for (const name of ["max-width", "max-height"]) set(name, "none");
      for (const name of ["right", "bottom"]) set(name, "auto");
      set("position", "absolute");
      set("left", "0px");
      set("top", "0px");
      const nought = node.getBoundingClientRect();
      set("left", "100px");
      set("top", "100px");
      const stepped = node.getBoundingClientRect();
      const [across, down] = [(stepped.left - nought.left) / 100, (stepped.top - nought.top) / 100];
      set("left", `${across ? (before.left - nought.left) / across : 0}px`);
      set("top", `${down ? (before.top - nought.top) / down : 0}px`);
      set("pointer-events", "none");
      node.setAttribute("aria-hidden", "true");
      node.inert = true;
    },
    // What already stands is not written again; new words change the one text node in place.
    // Design: docs/design/platforms/web/runtime.md#what-already-stands
    set_text: (element, pointer, length) => {
      const node = elements[element];
      if (!node) return;
      const words = text(pointer, length);
      const only = node.firstChild?.nodeType === 3 && !node.firstChild.nextSibling ? node.firstChild : null;
      if (only) { if (only.data !== words) only.data = words; } else if (node.textContent !== words || node.firstElementChild) node.textContent = words;
    },
    set_attribute: (element, name, nameLength, value, valueLength) => {
      const [node, named, said] = [elements[element], text(name, nameLength), text(value, valueLength)];
      if (node && node.getAttribute(named) !== said) node.setAttribute(named, said);
    },
    remove_attribute: (element, name, length) => {
      const [node, named] = [elements[element], text(name, length)];
      if (node && node.getAttribute(named) !== null) node.removeAttribute(named);
    },
    set_style: (element, name, nameLength, value, valueLength) => {
      if (!elements[element]) return;
      const style = elements[element].style, property = text(name, nameLength);
      if (property.startsWith("background")) elements[element].stateuiPictured?.();
      valueLength > 0 ? style.setProperty(property, text(value, valueLength)) : style.removeProperty(property);
    },
    // Writing the same words again would move the user's caret to their end.
    set_value: (element, pointer, length) => {
      const field = elements[element], value = text(pointer, length);
      if (field && field.value !== value) field.value = value;
    },
    // Words the user did not type: written, the steps taken on the words before go with them.
    set_words: (element, pointer, length) => {
      const field = elements[element], value = text(pointer, length);
      if (!field || field.value === value) return;
      field.value = value;
      forgetTyping(field);
    },
    set_flag: (element, name, length, on) => { if (elements[element]) elements[element][text(name, length)] = on !== 0; },
    read_flag: (element, name, length) => (elements[element]?.[text(name, length)] ? 1 : 0),
    set_number: (element, name, length, value) => {
      const node = elements[element], named = text(name, length);
      if (!node) return;
      if (!standsInDocument(node) || !/^scroll(Left|Top)$/.test(named)) node[named] = value;
      else scrollTo({ [named === "scrollTop" ? "top" : "left"]: value, behavior: "instant" });
    },
    read_number: (element, name, length) => {
      const node = elements[element], named = text(name, length);
      return Number((standsInDocument(node) ? documentNumbers[named]?.() : undefined) ?? node?.[named] ?? NaN);
    },
    select: (element, start, length) => elements[element]?.setSelectionRange?.(start, start + length),
    read_value: (element) => (read = encoder.encode(elements[element]?.value ?? "")).length,
    copy_read: (into) => bytes(into, read.length).set(read),
    // What the relay hears for the host, read from one DOM event or more: `kind` a `WebListenerKind`.
    hear: (element, kind, listener) => {
      const node = elements[element];
      if (!node) return;
      if (kind === hearings.enter) {
        // An Enter that commits an input method's words is the method's: Safari tells it as the key of number 229.
        hang(listener, node, "keydown", (key) => {
          if (key.key === "Enter" && !key.isComposing && key.keyCode !== 229) heard(listener);
        });
      } else if (kind === hearings.within) {
        // The keyboard coming into the element or anything in it, or leaving it all: the event's one number 1 or 0.
        let within = node.contains(document.activeElement);
        const tell = (now) => {
          if (now === within) return;
          within = now;
          event = [now ? 1 : 0];
          heard(listener);
        };
        hang(listener, node, "focusin", () => tell(true));
        hang(listener, node, "focusout", (left) => tell(node.contains(left.relatedTarget)));
      } else if (kind === hearings.steps) {
        // A step up or down from the keyboard's arrows, its direction the event's one number.
        hang(listener, node, "keydown", (key) => {
          const by = key.key === "ArrowUp" ? 1 : key.key === "ArrowDown" ? -1 : 0;
          if (by === 0) return;
          key.preventDefault();
          event = [by];
          heard(listener);
        });
      } else if (kind === hearings.itemTap) {
        // A click on an item, but for one on a control inside it, which is the control's.
        hang(listener, node, "click", (click) => {
          const inner = click.target?.closest?.("button, input, select, textarea, a, label, [data-taps]");
          if (!inner || inner === node || !node.contains(inner)) hearing(listener, node)(click);
        });
      } else if (kind === hearings.press) {
        // A press on the element, the pointer the element's until it lets go: its phase - begun, moved, let go,
        // taken away - where it stands from the element's corner, the element's size, and whether a finger presses.
        // One begun on a control of another element inside - a button, a field, a view hearing its own taps - is
        // that control's; one on the element's own parts is the element's.
        let pressing = null;
        const tell = (phase, happened) => {
          const box = node.getBoundingClientRect();
          event = [phase, (happened.clientX ?? 0) - box.left, (happened.clientY ?? 0) - box.top, box.width, box.height,
            happened.pointerType === "touch" ? 1 : 0];
          heard(listener);
        };
        // A web view's own document of the page's site holds the press too.
        const on = (named, handler) => {
          hang(listener, node, named, handler);
          if (node.classList?.contains("stateui-frame")) forwardFromFrame(listener, node, named, handler);
        };
        // A scroll of what holds the element takes the press, as a browser scrolling a list under a finger may tell
        // no cancel of it - iOS's WebKit tells none.
        let downAt = null;
        const scrolled = (scroll) => {
          if (pressing === null || !scroll.target?.contains?.(node)) return;
          pressing = null;
          document.removeEventListener?.("scroll", scrolled, true);
          tell(3, downAt);
          downAt = null;
        };
        const done = () => {
          pressing = null;
          downAt = null;
          document.removeEventListener?.("scroll", scrolled, true);
        };
        // An element let go of while it is pressed takes its wait on the page's scroll with it.
        letGo(listener, () => { if (pressing !== null) done(); });
        on("pointerdown", (down) => {
          if (pressing !== null || (down.pointerType === "mouse" && down.button !== 0)) return;
          if (pressedInside(node, down)) return;
          pressing = down.pointerId;
          downAt = down;
          document.addEventListener?.("scroll", scrolled, true);
          // A pointer the browser no longer holds cannot be captured: the press is told all the same.
          capture(node, down.pointerId);
          tell(0, down);
        });
        on("pointermove", (moved) => { if (moved.pointerId === pressing) tell(1, moved); });
        on("pointerup", (up) => {
          if (up.pointerId !== pressing) return;
          // A press that opened a menu is the menu's, a long press its own: the lift taps nothing.
          const taken = downAt?.stateuiTaken || downAt?.stateuiHeld;
          done();
          tell(taken ? 3 : 2, up);
        });
        for (const named of ["pointercancel", "lostpointercapture"]) {
          on(named, (lost) => {
            if (lost.pointerId !== pressing) return;
            done();
            tell(3, lost);
          });
        }
      } else if (kind === hearings.closed) {
        // A popover the browser took down - a click beside it, Escape - or the program did.
        hang(listener, node, "toggle", (toggle) => { if (toggle.newState === "closed") heard(listener); });
      } else if (kind === hearings.dismiss) {
        // A modal dialog the user asked to close - Escape - closes only as the tree says.
        hang(listener, node, "cancel", (cancel) => { cancel.preventDefault(); heard(listener); });
      } else if (kind === hearings.key) {
        // A key going down before the element holding the keyboard has it, told as a shortcut's is: a view taking it
        // takes it there.
        hang(listener, node, "keydown", (key) => {
          // A menu or a question standing over the page holds the keyboard: its keys are its own, not the page's - a bare
          // one reaches no field and no button behind the menu either. Escape is the front popover's before a field's behind it.
          // Design: docs/design/platforms/web/input.md#a-shortcuts-key
          const within = (selector) => !!key.target?.closest?.(selector);
          if (asksAQuestion()) return;
          if (menuIsOpen()) {
            const bare = !key.ctrlKey && !key.metaKey && !key.altKey && !key.shiftKey && typingOf(key) !== 2;
            if (bare && !/^(Escape|Tab|F\d+)$/.test(key.key) && !within(".stateui-menu")) {
              key.preventDefault();
              key.stopPropagation();
            }
            return;
          }
          const front = frontPopover();
          if (key.key === "Escape" && front && !front.contains(key.target)) return;
          const named = keyNumbers[key.key] ?? 0;
          const [written, physical] = named === 0 ? keyCharacters(key) : [0, 0];
          if (named === 0 && written === 0 && physical === 0) return;
          event = [named, written, ((apple ? key.metaKey : key.ctrlKey) ? 1 : 0) | (key.shiftKey ? 2 : 0) | (key.altKey ? 4 : 0),
            physical, typingOf(key)];
          happening = key;
          try {
            heard(listener);
          } finally {
            happening = null;
          }
          // Taken, the key reaches nothing else: not the element holding the keyboard, not a shortcut.
          if (key.defaultPrevented) key.stopPropagation();
        }, true);
      } else if (kind === hearings.shortcut) {
        // A key pressed for a shortcut: the number of a key writing no character, or none; the character a letter's
        // or a digit's key writes, whatever is held; the keys held - the platform's own 1, Shift 2, Alt 4; and what
        // the field holding the keyboard does (`typingOf`).
        hang(listener, node, "keydown", (key) => {
          if (key.defaultPrevented || takenInFront(key)) return;
          const named = keyNumbers[key.key] ?? 0;
          const [written, physical] = named === 0 ? keyCharacters(key) : [0, 0];
          if (named === 0 && written === 0 && physical === 0) return;
          event = [named, written, ((apple ? key.metaKey : key.ctrlKey) ? 1 : 0) | (key.shiftKey ? 2 : 0) | (key.altKey ? 4 : 0),
            typingOf(key), physical];
          happening = key;
          try {
            heard(listener);
          } finally {
            happening = null;
          }
        });
      } else if (kind === hearings.listKey) {
        // An arrow up or down, or Return, pressed alone on the element itself - a list holding the keyboard, not a
        // control inside it - its key the event's one number; the host takes it or lets it go on.
        hang(listener, node, "keydown", (key) => {
          if (key.target !== node || key.altKey || key.ctrlKey || key.metaKey || key.shiftKey || key.isComposing) return;
          const told = key.key === "ArrowUp" ? 1 : key.key === "ArrowDown" ? 2 : key.key === "Enter" ? 3 : 0;
          if (told === 0) return;
          event = [told];
          happening = key;
          try {
            heard(listener);
          } finally {
            happening = null;
          }
          // Taken, the key reaches nothing else: not the window's main action stating Return.
          if (key.defaultPrevented) key.stopPropagation();
        });
      } else if (kind === hearings.activate) {
        // The keys that activate are a tap of a view taking taps now: a control has them for itself, a field its spaces.
        hang(listener, node, "keydown", (key) => {
          if (key.target !== node || !node.hasAttribute("data-taps") || key.defaultPrevented) return;
          if (key.key === "Enter" || key.key === " ") { key.preventDefault(); heard(listener); }
        });
      }
    },
    // The DOM event `name` on the element. A wheel, a touch's move, a drag's start and Safari's gestures may be taken
    // from the page - a pinch on a trackpad zooms it, a touch a layout took pans it, a picture under it is dragged away
    // else.
    listen: (element, name, length, listener) => {
      const named = text(name, length), node = elements[element];
      if (!node) return;
      // Those whose default a listener may take: a scroll, a pinch, a drag, a link's following.
      const takes = named === "wheel" || named === "touchmove" || named === "click" || named.startsWith("gesture");
      // A click on a control of another element inside - a button, a field, a view hearing its own taps - is that
      // control's, as its press is: the element hears none of it.
      const hears = hearing(listener, node);
      const handler = named === "click" ? (click) => { if (!pressedInside(node, click)) hears(click); } : hears;
      if (named === "dragstart") {
        // The element's own start is answered before what the element offers to a drag (`offer_drag`) begins one.
        hang(listener, node, named, (start) => { if (start.target === node) hears(start); }, { capture: true });
        hang(listener, node, named, (start) => { if (start.target !== node) hears(start); });
        return;
      }
      hang(listener, node, named, handler, { passive: !takes });
      if (node.classList?.contains("stateui-frame") && framesForward.has(named)) {
        forwardFromFrame(listener, node, named, handler, { passive: !takes });
      }
    },
    event_number: (index) => event[index] ?? 0,
    // The words the event being heard carries in its `detail` - a custom element's own.
    event_words: () => (read = encoder.encode(String(happening?.detail ?? ""))).length,
    // One watch a scroller for the elements in it coming near its view - within half its size - or going away: all
    // a frame saw in one call, how many and then each one's number and whether it came near.
    watch_nearness: (element, root, listener) => {
      const node = elements[element], scroller = elements[root];
      if (!node || !scroller || typeof IntersectionObserver === "undefined") return;
      scroller.stateuiNear ??= new IntersectionObserver((entries) => {
        const told = entries.flatMap((entry) => [entry.target.stateuiNumber, entry.isIntersecting ? 1 : 0]);
        event = [entries.length, ...told];
        heard(scroller.stateuiNearListener);
      }, { root: scroller, rootMargin: "50%" });
      scroller.stateuiNearListener = listener;
      node.stateuiNumber = element;
      node.stateuiNearness = scroller.stateuiNear;
      scroller.stateuiNear.observe(node);
    },
    // A popover over everything: under or beside the element `anchor` - beside for `side` - else at (x, y) in the
    // window, kept in the window whole.
    show_popover: (element, anchor, x, y, side) => {
      const menu = elements[element];
      if (!menu?.showPopover) return;
      // Opened from a sheet it stands in the sheet's dialog - a modal one takes the hand from everything outside it - and
      // from a popover in that one, which the browser would take down for one beside it.
      // Design: docs/design/platforms/web/pages.md#sheets
      if (!side && !menu.matches(":popover-open")) {
        const opener = elements[anchor] ?? happening?.target;
        const owner = opener?.closest?.(".stateui-popover:popover-open, dialog[open]") ?? document.body;
        if (menu.parentElement !== owner) owner.append(menu);
      }
      if (!side) menu.stateuiStandsBy = elements[anchor];
      popoverShown = true;
      if (heldOpen && !menu.matches(":popover-open")) standsPastItsPress(menu);
      if (!menu.matches(":popover-open")) menu.showPopover();
      const place = () => {
        const box = menu.getBoundingClientRect(), around = elements[anchor]?.getBoundingClientRect?.();
        const rtl = getComputedStyle(menu).direction === "rtl";
        let left = x, top = y;
        if (around && side) {
          left = rtl ? around.left - box.width - 4 : around.right + 4;
          top = around.top - 6;
          if (left + box.width > innerWidth - 8 || left < 8) left = rtl ? around.right + 4 : around.left - box.width - 4;
        } else if (around) {
          left = rtl ? around.right - box.width : around.left;
          top = around.bottom + 6;
          if (left + box.width > innerWidth - 8) left = around.right - box.width;
          if (top + box.height > innerHeight - 8) top = around.top - box.height - 6;
        }
        menu.style.left = `${Math.max(8, Math.min(left, innerWidth - box.width - 8))}px`;
        menu.style.top = `${Math.max(8, Math.min(top, innerHeight - box.height - 8))}px`;
      };
      place();
      // One coming with its page or its sheet stands by its anchor again where that one comes to rest.
      const sliding = ["[data-arriving], [data-returning]", "dialog[open]"]
        .flatMap((moving) => elements[anchor]?.closest?.(moving)?.getAnimations?.() ?? []);
      if (sliding.length > 0) {
        Promise.all(sliding.map((each) => each.finished.catch(() => {})))
          .then(() => { if (menu.matches(":popover-open")) place(); });
      }
    },
    // A menu held open in it goes first: the browser takes down with a popover only those of its own dismissal.
    hide_popover: (element) => {
      const shown = elements[element];
      shown?.querySelectorAll?.("[popover=manual]:popover-open").forEach((menu) => menu.hidePopover());
      try { shown?.hidePopover?.(); } catch {}
    },
    // The user holds the element down - a finger, a pen or the mouse's main button - `time` milliseconds no farther
    // than its reach from where it pressed: `fingerReach` for a finger, `reach` for the others. The long press's click
    // is the long press's: no tap of the element or of what holds it.
    listen_long_press: (element, time, fingerReach, reach, listener) => {
      const node = elements[element];
      if (!node) return;
      node.stateuiLongPress = time;
      node.setAttribute("data-holds", "");
      let waiting = null, pressed = null, held = false, unfollow = null;
      const stop = () => { clearTimeout(waiting); unfollow?.(); waiting = pressed = unfollow = null; };
      letGo(listener, stop);
      // A web view's own document of the page's site holds the press too.
      const on = (named, handler, options) => {
        hang(listener, node, named, handler, options);
        if (node.classList?.contains("stateui-frame")) forwardFromFrame(listener, node, named, handler, options);
      };
      on("pointerdown", (down) => {
        if (down.pointerType === "mouse" && down.button !== 0) return;
        stop();
        held = false;
        if (!node.hasAttribute("data-holds")) return;
        pressed = down;
        waiting = setTimeout(() => {
          stop();
          if (!node.hasAttribute("data-holds")) return;
          held = down.stateuiHeld = true;
          hearing(listener, node)(down);
        }, node.stateuiLongPress);
        unfollow = followPress(node, down, follow, stop);
      });
      const follow = (moved) => {
        if (!waiting || moved.pointerId !== pressed?.pointerId) return;
        const far = pressed.pointerType === "touch" ? fingerReach : reach;
        if (Math.hypot(moved.clientX - pressed.clientX, moved.clientY - pressed.clientY) > far) stop();
      };
      on("pointermove", follow);
      on("pointerup", stop);
      on("pointercancel", stop);
      on("click", (clicked) => {
        // The keyboard's own click, or a screen reader's, counts none and is no long press's.
        if (!held || clicked.detail === 0) return;
        held = false;
        clicked.stopImmediatePropagation();
        clicked.preventDefault();
      }, { capture: true });
    },
    long_press_time: (element, time) => { if (elements[element]) elements[element].stateuiLongPress = time; },
    // The user asks for the element's menu: its context menu, or a finger held `time` milliseconds no farther than
    // `reach` from where it pressed.
    listen_menu: (element, time, reach, listener) => {
      const node = elements[element];
      if (!node) return;
      // The long press is the menu's: no word of the view chosen by it, no callout of the browser's.
      node.setAttribute("data-holds-menu", "");
      // `lifted`: the finger whose press opened a menu and is over, by its number, and whether its click is still to come.
      let held = null, pressed = null, unfollow = null, lifted = null;
      // Of views in one another each with a menu, the asking is the nearest's that shows one, for the click or the press both
      // hear.
      const ask = (asked) => {
        if (asked.stateuiTaken || !node.hasAttribute("data-holds-menu")) return;
        [heldOpen, popoverShown] = [true, false];
        try { hearing(listener, node)(asked); } finally { heldOpen = false; }
        asked.stateuiTaken = popoverShown;
      };
      // A finger held asks by the time it is held and, on some browsers, by an event of its own: one press, one menu.
      hang(listener, node, "contextmenu", (asked) => {
        if (!node.hasAttribute("data-holds-menu")) return;
        asked.preventDefault();
        clearTimeout(held);
        if (pressed?.stateuiTaken || (asked.pointerType === "touch" && lifted?.pointer === asked.pointerId)) {
          asked.stateuiTaken = true;
          return;
        }
        ask(asked);
        if (pressed && asked.stateuiTaken) pressed.stateuiTaken = true;
      });
      const stop = () => { clearTimeout(held); unfollow?.(); held = pressed = unfollow = null; };
      letGo(listener, stop);
      // The click a browser sends as a finger that opened a menu lifts is the menu's; the keyboard's own click counts none.
      hang(listener, node, "click", (clicked) => {
        if (!lifted?.clicks || clicked.detail === 0) return;
        lifted.clicks = false;
        clicked.stopImmediatePropagation();
        clicked.preventDefault();
      }, { capture: true });
      hang(listener, node, "pointerdown", (down) => {
        lifted = null;
        if (down.pointerType !== "touch" || !node.hasAttribute("data-holds-menu")) return;
        stop();
        pressed = down;
        held = setTimeout(() => ask(down), time);
        unfollow = followPress(node, down, (moved) => {
          if (Math.hypot(moved.clientX - down.clientX, moved.clientY - down.clientY) > reach) clearTimeout(held);
        }, () => {
          if (down.stateuiTaken) lifted = { pointer: down.pointerId, clicks: true };
          stop();
        });
      });
    },
    // A frame shows an address, or a document written in place at an address of the page's own made for it - of the
    // page's own site, so it can be reached, and a step in the frame's history as any page shown is: the browser
    // takes a `srcdoc` written again in place of the one before. The frame holds each such address while its
    // history may lead back to it, and lets them go with itself.
    iframe_show: (element, kind, words, length) => {
      const frame = elements[element];
      if (!frame) return 0;
      frame.removeAttribute("srcdoc");
      if (kind === iFrameSources.address) {
        frame.src = text(words, length);
        return 0;
      }
      const address = URL.createObjectURL(new Blob([text(words, length)], { type: "text/html" }));
      (frame.stateuiDocuments ??= []).push(address);
      frame.src = address;
      return (read = encoder.encode(address)).length;
    },
    // What the page can know of a frame's document: 1 it is of the page's own site, 2 it can go back, 4 forward.
    iframe_state: (element) => {
      try {
        const inside = elements[element]?.contentWindow;
        if (!inside?.document) return 0;
        return 1 | (inside.navigation?.canGoBack ? 2 : 0) | (inside.navigation?.canGoForward ? 4 : 0);
      } catch {
        return 0;
      }
    },
    // The frame's document's address, where it is of the page's own site.
    iframe_address: (element) => {
      try { return (read = encoder.encode(elements[element]?.contentWindow?.location?.href ?? "")).length; } catch { return 0; }
    },
    // A step of the frame's own - back, forward, the page again - where its document is of the page's site.
    iframe_step: (element, step) => {
      try {
        const inside = elements[element].contentWindow;
        if (!inside.document) return 0;
        if (step === iFrameSteps.back) {
          if (!inside.navigation?.canGoBack) return 0;
          inside.history.back();
        } else if (step === iFrameSteps.forward) {
          if (!inside.navigation?.canGoForward) return 0;
          inside.history.forward();
        } else inside.location.reload();
        return 1;
      } catch {
        return 0;
      }
    },
    // A script run in the frame's document, its value as JSON; -1 where the document is of another site.
    iframe_evaluate: (element, script, length) => {
      try {
        const inside = elements[element].contentWindow;
        if (!inside.document) return -1;
        const value = inside.eval(text(script, length));
        return (read = encoder.encode(JSON.stringify(value) ?? "")).length;
      } catch {
        return -1;
      }
    },
    // One entry of the page's own in the browser's history, which the browser's way back takes away.
    push_history: () => {
      history.pushState({ stateui: true }, "");
      fragment = location.hash;
    },
    // Back over the page's own entry alone - never off the site from one the page did not put there: 1 where it went.
    back_history: () => (history.state?.stateui ? (history.back(), 1) : 0),
    // The browser's history moved: the way back, unless the fragment moved with it - a link into the page
    // (`listen_links`), whose entry is no page of the host's.
    listen_history: (listener) => hang(listener, window, "popstate", () => { if (!fragmentMoved) heard(listener); }),
    // Takes off what the relay hung for `listener`.
    forget: (listener) => {
      for (const off of hung.get(listener) ?? []) off();
      hung.delete(listener);
    },
    page_state: () => (document.visibilityState === "visible" ? 1 : 0) | (document.hasFocus() ? 2 : 0),
    listen_page: (changed, leaving) => {
      for (const name of ["focus", "blur"]) hang(changed, window, name, () => heard(changed));
      hang(changed, document, "visibilitychange", () => heard(changed));
      // A page the browser keeps to come back to (`persisted`) is hidden, not gone, and stands again as it shows.
      hang(leaving, window, "pagehide", (left) => heard(left.persisted ? changed : leaving));
      hang(changed, window, "pageshow", (shown) => { if (shown.persisted) heard(changed); });
      // What the page stands as when it starts, told once, after its window is made.
      const told = setTimeout(() => heard(changed), 0);
      letGo(changed, () => clearTimeout(told));
    },
    // A link into the application: the page's address where it carries a fragment - as the page starts, after its
    // window is made, and each time the fragment changes; `page_link` is that address, read as `copy_read` reads.
    listen_links: (listener) => {
      hang(listener, window, "hashchange", () => heard(listener));
      const told = setTimeout(() => heard(listener), 0);
      letGo(listener, () => clearTimeout(told));
    },
    // The focus came into an element of the page, wherever it was: the page coming back to the front tells it too.
    listen_focus: (listener) => hang(listener, document, "focusin", () => heard(listener)),
    page_link: () => (read = encoder.encode(location.hash.length > 1 ? location.href : "")).length,
    // The application's `stateui.json` beside the page, read as `copy_read` reads; empty where none stands there.
    application_file: () => (read = carried).length,
    // An act of the application's scripts, its promise's words told to `listener` - event 1 kept, 0 broken.
    call_script: (name, length, words, wordsLength, listener) => {
      const named = text(name, length), given = text(words, wordsLength);
      Promise.resolve()
        .then(() => {
          const act = scripts.acts[named];
          if (typeof act !== "function") throw new Error(`the page's scripts answer no act named ${named}`);
          return act(given);
        })
        .then((value) => { answer = value === undefined || value === null ? "" : String(value); event = [1]; heard(listener); },
          (error) => { answer = String(error?.message ?? error); event = [0]; heard(listener); });
    },
    script_words: () => (read = encoder.encode(answer)).length,
    listen_script: (name, length, listener) => {
      const named = text(name, length);
      if (!hearers.has(named)) hearers.set(named, []);
      hearers.get(named).push(listener);
      letGo(listener, () => {
        const left = hearers.get(named)?.filter((each) => each !== listener) ?? [];
        if (left.length > 0) hearers.set(named, left); else hearers.delete(named);
      });
      if (scripts.told.has(named)) {
        const told = setTimeout(() => { answer = scripts.told.get(named); heard(listener); }, 0);
        letGo(listener, () => clearTimeout(told));
      }
    },
    call_method: (element, name, length) => {
      try { elements[element]?.[text(name, length)]?.(); } catch (error) { console.error(error); }
    },
    // A context menu open under it goes first, as the browser takes down those of its own dismissal.
    show_modal: (element) => {
      const dialog = elements[element];
      if (!dialog || dialog.open) return;
      document.querySelectorAll?.(".stateui-menu[popover=manual]:popover-open").forEach((menu) => menu.hidePopover());
      // The browser scrolls a dialog it shows into sight, which the page's rows would go with.
      if (inDocument) giveTheScrollerBack();
      dialog.showModal?.();
    },
    close_modal: (element) => elements[element]?.close?.(),
    scroll_into_view: (element, alignment) => {
      const place = ["start", "center", "end", "nearest"][alignment] ?? "nearest";
      elements[element]?.scrollIntoView?.({ block: place, inline: place });
    },
    // The pointer the event being heard is of goes on telling the element, wherever it moves, until it lets go.
    capture_pointer: (element) => {
      if (happening?.pointerId === undefined) return;
      const node = elements[element];
      if (node) capture(node, happening.pointerId);
    },
    // The pointer of the press being heard goes on telling the element until it lets go, unless it went down on a
    // control inside, whose press it is.
    capture_press: (element) => {
      const node = elements[element];
      if (!node || happening?.pointerId === undefined || pressedInside(node, happening)) return;
      capture(node, happening.pointerId);
    },
    // The event being heard does what the page would do with it no more: scroll, zoom, select.
    take_event: () => happening?.preventDefault?.(),
    apple: () => (apple ? 1 : 0),
    // A page as narrow as a phone's, where the stylesheet stands a sheet from the bottom and slides a stack.
    narrow_page: () => (globalThis.matchMedia?.("(max-width: 600px)").matches ? 1 : 0),
    // Whether what the event being heard happened on, up to the element, scrolls up and down: a finger there is the
    // scroller's - or a menu or a popover stands open in the element, whose the finger is until it closes.
    scrolls_under: (element) => {
      const top = elements[element];
      if (top?.querySelector?.("[popover]:popover-open")) return 1;
      for (let at = happening?.target; at && at !== top; at = at.parentElement) {
        const overflow = getComputedStyle(at).overflowY;
        if ((overflow === "auto" || overflow === "scroll") && at.scrollHeight > at.clientHeight + 1) return 1;
      }
      return 0;
    },
    // Tells `listener` once the element's animations have run - soon, where nothing moves it.
    after_motion: (element, listener) => {
      const moving = elements[element]?.getAnimations?.() ?? [];
      Promise.all(moving.map((each) => each.finished.catch(() => {}))).then(() => { event = []; heard(listener); });
    },
    is_closed_popover: (element) => {
      const node = elements[element];
      return node?.isConnected && !node.matches(":popover-open") ? 1 : 0;
    },
    press_closed: (element) => {
      const node = elements[element];
      return node && besidePress.some((popover) => (popover === node || popover.stateuiStandsBy === node)
        && !popover.matches(":popover-open")) ? 1 : 0;
    },
    tell_closed: (element) => {
      const closed = Object.assign(new Event("toggle"), { oldState: "open", newState: "closed" });
      setTimeout(() => elements[element]?.dispatchEvent?.(closed), 0);
    },
    is_laid_out: (element) => {
      const node = elements[element];
      return node?.isConnected && node.getClientRects().length > 0 ? 1 : 0;
    },
    // Whether a bar's buttons, title and search field stand over one another or beyond its edges, as the user would see
    // them crowd.
    crowded: (element) => {
      const bar = elements[element];
      if (!bar?.isConnected || !bar.querySelectorAll || typeof getComputedStyle !== "function") return 0;
      const box = bar.getBoundingClientRect();
      const parts = [...bar.querySelectorAll("button, .stateui-bar-title, .stateui-bar-search")]
        .filter((part) => !part.parentElement.closest("button, .stateui-bar-search") && !part.closest("[hidden]")
          && getComputedStyle(part).visibility !== "hidden")
        .map((part) => part.getBoundingClientRect()).filter((r) => r.width > 0)
        .sort((a, b) => a.left - b.left);
      return parts.some((r, i) => r.left < box.left - 0.5 || r.right > box.right + 0.5
        || (i > 0 && r.left < parts[i - 1].right - 0.5)) ? 1 : 0;
    },
    // From where it stood to its place, on the sidebar's slide (`--stateui-slide`): a bar's button moving between
    // the bar's parts as the sidebar comes or goes.
    slide_from: (element, dx, dy) => {
      const node = elements[element];
      if (!node?.animate || still.matches || (dx === 0 && dy === 0)) return;
      const [time, ...curve] = getComputedStyle(node).getPropertyValue("--stateui-slide").trim().split(" ");
      const duration = time?.endsWith("ms") ? parseFloat(time) : parseFloat(time) * 1000;
      node.animate([{ transform: `translate(${dx}px, ${dy}px)` }, { transform: "none" }],
        { duration: duration || 320, easing: curve.join(" ") || "ease" });
    },
    // Out of the flow of its parent, as the style sheet stands it: placed over its siblings, not beside them.
    stands_over: (element) => {
      const node = elements[element];
      return node && getComputedStyle(node).position === "absolute" ? 1 : 0;
    },
    observe_size: (element, listener) => {
      const node = elements[element];
      if (!node) return;
      node.stateuiResized = () => heard(listener);
      resized?.observe(node);
    },
    read_box: (element, into) => {
      const node = elements[element];
      // The room the rows scroll in goes nowhere, nor does what holds it, though the document carries both away.
      if (standsInDocument(node)) return doubles(into, [0, 0, wholePage.clientWidth, innerHeight]);
      const box = node?.getBoundingClientRect?.() ?? { x: 0, y: 0, width: 0, height: 0 };
      const gone = inDocument?.path.includes(node);
      doubles(into, [box.x + (gone ? scrollX : 0), box.y + (gone ? scrollY : 0), box.width, box.height]);
    },
    read_size: (element, into) => {
      const node = elements[element];
      doubles(into, standsInDocument(node) ? [wholePage.clientWidth, innerHeight] : [node?.offsetWidth ?? 0, node?.offsetHeight ?? 0]);
    },
    // A view's own size offered a width, not a number for all its content takes: laid out so for the read alone, the
    // size and the bounds its layout wrote standing again after it. Its height is its content's by name: left to
    // the browser, a view standing in a layout's cell is stretched to the cell. The size is the browser's own to a
    // fraction of a pixel, as a place's is: words given a fraction less are cut short.
    read_fitting: (element, width, height, into) => {
      const node = elements[element];
      if (!node) return doubles(into, [0, 0]);
      // A holder standing hidden hides nothing from the read: a view's own size is its own, shown or not.
      const lifted = [];
      for (let holder = node.parentElement; holder; holder = holder.parentElement) {
        if (holder.hidden) { holder.hidden = false; lifted.push(holder); }
      }
      // A toolbar's natural width includes all its inline groups. Its current fitted form can hide them
      // behind More, including when a layout measures a wrapper around the toolbar.
      const fitted = [];
      if (Number.isNaN(width)) {
        const bars = node.matches?.(".stateui-toolbar") ? [node] : (node.querySelectorAll?.(".stateui-toolbar") ?? []);
        for (const bar of bars) {
          for (const part of bar.querySelectorAll(":scope > .stateui-bar-actions > *")) {
            const hidden = part.tagName === "BUTTON" && !bar.hasAttribute("data-placed-overflow");
            if (part.hidden !== hidden) {
              fitted.push([part, part.hidden]);
              part.hidden = hidden;
            }
          }
        }
      }
      // A scroller in it stands where it stood after the read: laid out at its content's size for the read, the
      // browser would leave it at its start.
      // A view holding no element - words, most of what is read - holds no scroller.
      const scrolled = [], stood = inDocument && node.contains(inDocument.scroller) ? scrollY : null;
      const inside = node.firstElementChild ? node.querySelectorAll(".stateui-scroller, .stateui-items") : [];
      for (const scroller of [node, ...inside]) {
        if ((scroller.scrollTop || scroller.scrollLeft) && scroller.matches(".stateui-scroller, .stateui-items")) {
          scrolled.push([scroller, scroller.scrollLeft, scroller.scrollTop]);
        }
      }
      // Safari takes a height said by name, on a view standing at a place of its own, for its holder's whole height; let
      // go of its lower edge, such a view is as tall as its content with none said.
      // Design: docs/design/platforms/web/layout.md#a-views-own-size
      const placed = ["absolute", "fixed"].includes(getComputedStyle(node).position);
      const style = node.style, names = ["width", "height", "max-width", "max-height", ...(placed ? ["bottom"] : [])];
      const held = names.map((name) => [name, style.getPropertyValue(name), style.getPropertyPriority(name)]);
      style.setProperty("width", "max-content");
      style.setProperty("height", placed ? "auto" : "max-content");
      if (placed) style.setProperty("bottom", "auto");
      style.setProperty("max-width", Number.isNaN(width) ? "none" : `${width}px`);
      style.setProperty("max-height", Number.isNaN(height) ? "none" : `${height}px`);
      const used = getComputedStyle(node), across = parseFloat(used.width), down = parseFloat(used.height);
      doubles(into, Number.isNaN(across) || Number.isNaN(down) ? [node.offsetWidth, node.offsetHeight] : [across, down]);
      for (const [name, value, priority] of held) {
        if (value) style.setProperty(name, value, priority);
        else style.removeProperty(name);
      }
      for (const [part, hidden] of fitted) part.hidden = hidden;
      for (const holder of lifted) holder.hidden = true;
      // In Safari even writing an unchanged offset on the other axis interrupts a bounce.
      for (const [scroller, left, top] of scrolled) {
        if (scroller.scrollLeft !== left) scroller.scrollLeft = left;
        if (scroller.scrollTop !== top) scroller.scrollTop = top;
      }
      if (stood !== null && scrollY !== stood) scrollTo({ left: 0, top: stood, behavior: "instant" });
    },
    // A child's place in its layout from the layout's own layout, never its drawing: a transform moves no place. Its
    // size is the browser's own to a fraction of a pixel - words given a whole pixel less break onto a second line.
    read_places: (pairs, count, into) => {
      if (count === 0) return;
      const list = new Int32Array(memory.buffer, pairs, count * 2);
      const read = new Float64Array(count * 4).fill(NaN);
      const size = (element) => {
        if (standsInDocument(element)) return [wholePage.clientWidth, innerHeight];
        const style = getComputedStyle(element), width = parseFloat(style.width), height = parseFloat(style.height);
        if (Number.isNaN(width) || Number.isNaN(height)) return [element.offsetWidth, element.offsetHeight];
        return [width, height];
      };
      for (let index = 0; index < count; index++) {
        const layout = elements[list[index * 2]], child = elements[list[index * 2 + 1]];
        // A popover, fixed to the page, has no offset parent and is its own child's.
        if (!layout || !child) continue;
        // Fixed to the page while the document scrolls, it stands where its layout stood it.
        if (inDocument?.over.includes(child)) {
          const box = child.getBoundingClientRect(), room = layout.getBoundingClientRect();
          read.set([box.left - room.left - scrollX, box.top - room.top - scrollY, ...size(child)], index * 4);
          continue;
        }
        if (!layout.offsetParent && child.offsetParent !== layout) continue;
        if (child === layout) {
          read.set([0, 0, ...size(layout)], index * 4);
        } else if (child.offsetParent !== undefined) {
          if (!child.offsetParent) continue;
          const inside = child.offsetParent === layout;
          read.set([child.offsetLeft - (inside ? 0 : layout.offsetLeft), child.offsetTop - (inside ? 0 : layout.offsetTop),
            ...size(child)], index * 4);
        } else {
          const box = child.getBoundingClientRect(), room = layout.getBoundingClientRect();
          if (box.width === 0 && box.height === 0) continue;
          read.set([box.left - room.left, box.top - room.top, box.width, box.height], index * 4);
        }
      }
      new Float64Array(memory.buffer, into, count * 4).set(read);
    },
    read_scroll: (element, into) => doubles(into, scrollOffset(elements[element])),
    scroll_to: (element, x, y) => {
      const node = elements[element];
      (standsInDocument(node) ? globalThis : node)?.scrollTo?.({ left: x, top: y, behavior: "instant" });
    },
    set_title: (pointer, length) => { document.title = text(pointer, length); },
    // The page's color under its window, kept for its next start - index.html wears it before the first paint.
    keep_page_color: (pointer, length) => {
      const color = text(pointer, length), page = document.documentElement?.style;
      if (color) page?.setProperty("--stateui-page", color); else page?.removeProperty("--stateui-page");
      try {
        const key = "stateui.page-color." + (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light");
        if (color) localStorage.setItem(key, color); else localStorage.removeItem(key);
      } catch {}
    },
    site_name: () => (read = encoder.encode(document.querySelector('meta[name="application-name"]')?.content ?? "")).length,
    request_frame: () => requestAnimationFrame((time) => frame(time)),
    // A browser counts a timer's delay in 32 bits and calls at once past them: a longer wait is asked for in parts,
    // each woken to find its time not come and ask for the rest.
    wake_after: (milliseconds) => {
      clearTimeout(wake);
      wake = setTimeout(() => heard(0), Math.min(milliseconds, 2147483647));
    },
    now: () => performance.now(),
    prefers_dark: () => (dark.matches ? 1 : 0),
    // The accent the page draws its controls in - the host's own, or the application's where it gave one - as
    // ARGB, in one number.
    accent_color: () => {
      const probe = document.createElement("span");
      probe.style.color = "var(--stateui-accent)";
      document.body.append(probe);
      const channels = getComputedStyle(probe).color.match(/[\d.]+/g)?.map(Number) ?? [0, 117, 255, 1];
      probe.remove();
      const [red, green, blue, alpha = 1] = channels;
      return ((Math.round(alpha * 255) << 24) | (red << 16) | (green << 8) | blue) | 0;
    },
    // The color the page writes words in where none is given - a span of nothing in its body - as ARGB.
    words_color: () => {
      const probe = document.createElement("span");
      document.body.append(probe);
      const channels = getComputedStyle(probe).color.match(/[\d.]+/g)?.map(Number) ?? [0, 0, 0, 1];
      probe.remove();
      const [red, green, blue, alpha = 1] = channels;
      return ((Math.round(alpha * 255) << 24) | (red << 16) | (green << 8) | blue) | 0;
    },
    // The application's accent over the host's own, as ARGB; none gives the host's back.
    use_accent_color: (argb, has) => {
      const root = document.documentElement;
      if (!has) return root.style.removeProperty("--stateui-accent");
      const channel = (shift) => (argb >>> shift) & 255;
      root.style.setProperty("--stateui-accent", `rgb(${channel(16)} ${channel(8)} ${channel(0)} / ${channel(24) / 255})`);
    },
    use_theme: (theme) => {
      const root = document.documentElement;
      if (root) root.style.colorScheme = theme === themes.light ? "light" : theme === themes.dark ? "dark" : "";
    },
    listen_appearance: (listener) => hang(listener, dark, "change", () => heard(listener)),
    // The user's locale as the browser has it, a zero byte apart: the language the user put first, the same filled
    // out with its likeliest script and region, the local zone, that language's hour cycle and first day of the week
    // (1 Monday to 7 Sunday) and its writing's direction - "" for what the browser does not say, a language
    // included - then each of the user's languages; `copy_read` reads them.
    locale_words: () => {
      const languages = navigator.languages?.length ? [...navigator.languages] : [navigator.language ?? ""];
      let filled = languages[0], cycle = "", first = "", direction = "";
      try {
        const locale = new Intl.Locale(languages[0]);
        filled = locale.maximize().toString();
        cycle = new Intl.DateTimeFormat(languages[0], { hour: "numeric" }).resolvedOptions().hourCycle ?? "";
        first = String((locale.getWeekInfo?.() ?? locale.weekInfo)?.firstDay ?? "");
        direction = (locale.getTextInfo?.() ?? locale.textInfo)?.direction ?? "";
      } catch {}
      const zone = Intl.DateTimeFormat().resolvedOptions().timeZone ?? "";
      return (read = encoder.encode([languages[0], filled, zone, cycle, first, direction, ...languages].join("\u0000")))
        .length;
    },
    listen_locale: (listener) => hang(listener, window, "languagechange", () => heard(listener)),
    listen_density: (listener) => {
      if (!density) followDensity();
      densities.add(listener);
      letGo(listener, () => {
        densities.delete(listener);
        if (densities.size === 0) unfollowDensity();
      });
    },
    reduces_motion: () => (still.matches ? 1 : 0),
    prefers_more_contrast: () => (contrast.matches ? 1 : 0),
    listen_accessibility: (listener) => {
      for (const query of [still, contrast]) hang(listener, query, "change", () => heard(listener));
    },
    // The browser's font size, which a rem follows: a box a rem wide, out of sight, says when it turns.
    listen_text_size: (listener) => {
      if (typeof ResizeObserver === "undefined" || !document.body) return;
      const rem = document.createElement("span");
      rem.setAttribute("aria-hidden", "true");
      rem.style.cssText = "position: absolute; visibility: hidden; pointer-events: none; width: 1rem; height: 0";
      document.body.appendChild(rem);
      let standing = null;
      const watch = new ResizeObserver(() => {
        const now = rem.getBoundingClientRect().width;
        if (standing !== null && now !== standing) heard(listener);
        standing = now;
      });
      watch.observe(rem);
      letGo(listener, () => { watch.disconnect(); rem.remove(); });
    },
    draw_canvas: (element, numbers, count, words, length) => {
      const canvas = elements[element];
      const g = canvas?.getContext?.("2d");
      if (!g) return;
      // An empty list's address need not stand on a double's boundary, which a view of none still asks for.
      const list = count > 0 ? new Float64Array(memory.buffer, numbers, count).slice() : new Float64Array(0);
      const texts = length > 0 ? text(words, length).split("\u0000") : [];
      const ratio = globalThis.devicePixelRatio || 1;
      const width = canvas.clientWidth, height = canvas.clientHeight;
      if (canvas.width !== Math.round(width * ratio)) canvas.width = Math.round(width * ratio);
      if (canvas.height !== Math.round(height * ratio)) canvas.height = Math.round(height * ratio);
      g.setTransform(ratio, 0, 0, ratio, 0, 0);
      g.clearRect(0, 0, width, height);
      let at = 0;
      const next = () => list[at++];
      const color = () => `rgb(${next()} ${next()} ${next()} / ${next()})`;
      while (at < list.length) {
        switch (next()) {
          case operations.save: g.save(); break;
          case operations.restore: g.restore(); break;
          case operations.translate: g.translate(next(), next()); break;
          case operations.rotate: g.rotate(next()); break;
          case operations.scale: g.scale(next(), next()); break;
          case operations.beginPath: g.beginPath(); break;
          case operations.move: g.moveTo(next(), next()); break;
          case operations.line: g.lineTo(next(), next()); break;
          case operations.cubic: g.bezierCurveTo(next(), next(), next(), next(), next(), next()); break;
          case operations.quadratic: g.quadraticCurveTo(next(), next(), next(), next()); break;
          case operations.close: g.closePath(); break;
          case operations.fill: g.fillStyle = color(); g.fill(); break;
          case operations.stroke: g.strokeStyle = color(); g.lineWidth = next(); g.stroke(); break;
          case operations.text: {
            const words = texts[next()] ?? "", x = next(), y = next(), w = next(), h = next();
            const size = next(), height = next();
            g.fillStyle = color();
            const edge = next(), anchor = next(), down = next();
            write(g, words, x, y, w, h, size, height, edge, anchor, down);
            break;
          }
          default: at = list.length;
        }
      }
    },
    local_date_time: (into) => {
      const now = new Date();
      doubles(into, [now.getFullYear(), now.getMonth() + 1, now.getDate(),
        now.getHours(), now.getMinutes(), now.getSeconds(), now.getMilliseconds()]);
    },
    // The offset at the day's noon in the zone itself, read from the zone's own name for it: "GMT+05:30", or "GMT"
    // for none. Noon there is noon UTC moved by the offset; where the offset changes between the two, the one at the
    // zone's noon is taken.
    utc_offset_at: (second) => Math.round(new Date(second * 1000).getTimezoneOffset() * -60),
    utc_offset: (zone, length, year, month, day) => {
      try {
        const named = length > 0 ? text(zone, length) : undefined;
        const format = new Intl.DateTimeFormat("en-US", { timeZone: named, timeZoneName: "longOffset" });
        const offsetAt = (instant) => {
          const words = format.formatToParts(instant).find((part) => part.type === "timeZoneName")?.value ?? "GMT";
          const found = /GMT([+-])(\d{1,2})(?::(\d{2}))?/.exec(words);
          return found ? (found[1] === "-" ? -1 : 1) * (Number(found[2]) * 60 + Number(found[3] ?? 0)) : 0;
        };
        // Today as it stands now; else the day at noon UTC - the year as it is written: `Date.UTC` reads 0 to 99 as
        // 19xx - and then at the zone's own noon.
        if (year <= 0) return offsetAt(Date.now());
        const at = new Date(0);
        at.setUTCFullYear(year, month - 1, day);
        at.setUTCHours(12, 0, 0, 0);
        const first = offsetAt(at.getTime());
        const there = offsetAt(at.getTime() - first * 60000);
        return there === first ? first : offsetAt(at.getTime() - there * 60000);
      } catch {
        return NaN;
      }
    },
    // The words and the address offered to the browser's share sheet; a page a test drives holds it for the test to
    // answer (`stateui.share`).
    share: (words, wordsLength, address, addressLength, listener) => {
      const offered = { text: wordsLength < 0 ? undefined : text(words, wordsLength),
        url: addressLength < 0 ? undefined : text(address, addressLength) };
      const test = testing();
      if (test) {
        test.share = { offered: [offered.text, offered.url].filter((each) => each !== undefined).join("\n"),
          answer: (shared) => settle(listener, true, shared ? "1" : "0") };
        return;
      }
      if (!navigator.share) return settle(listener, false, "this browser has no share sheet");
      navigator.share(offered).then(() => settle(listener, true, "1"), (error) => error?.name === "AbortError"
        ? settle(listener, true, "0") : settle(listener, false, String(error?.message ?? error)));
    },
    clipboard_write: (pointer, length, listener) => {
      try {
        if (!navigator.clipboard?.writeText) return settle(listener, false, "this page has no clipboard");
        navigator.clipboard.writeText(text(pointer, length)).then(() => settle(listener, true, ""),
          (error) => settle(listener, false, String(error?.message ?? error)));
      } catch (error) {
        settle(listener, false, String(error?.message ?? error));
      }
    },
    clipboard_read: (listener) => {
      if (!navigator.clipboard?.readText) return settle(listener, false, "this page has no clipboard - one served over https has");
      navigator.clipboard.readText().then((words) => settle(listener, true, words),
        (error) => settle(listener, false, String(error?.message ?? error)));
    },
    // The words are read now: the memory they stand in is the program's again once the call returns.
    announce: (pointer, length) => {
      const words = text(pointer, length);
      let region = document.getElementById("stateui-announcer");
      if (!region) {
        region = document.createElement("div");
        region.id = "stateui-announcer";
        region.className = "stateui-announcer";
        region.setAttribute("aria-live", "polite");
        region.setAttribute("role", "status");
        document.body.append(region);
      }
      region.textContent = "";
      setTimeout(() => { region.textContent = words; }, 50);
    },
    blur_field: () => {
      const held = document.activeElement;
      if (!held || !held.matches?.("input, textarea, [contenteditable]")) return 0;
      held.blur();
      return 1;
    },
    edit: (command) => {
      const field = typedLast;
      if (!field?.isConnected) return;
      field.focus();
      if (command === 4) {
        // The browser reads the clipboard only through its own permission: what it gives lands where the caret is -
        // in the field it was asked for, or nowhere once that field left.
        navigator.clipboard?.readText?.()
          .then((words) => {
            if (!field.isConnected) return;
            field.focus();
            if (document.activeElement === field) document.execCommand("insertText", false, words);
          })
          .catch(() => {});
      } else if (command === 6) {
        field.select?.();
      } else {
        document.execCommand(["undo", "redo", "cut", "copy", "", "delete"][command]);
      }
    },
    focus: (element) => {
      const node = elements[element];
      if (!node) return 0;
      const target = node.matches?.("button, input, select, textarea, [tabindex]") ? node
        : node.querySelector?.("button, input, select, textarea, [tabindex]") ?? node;
      target.focus?.();
      return node.contains?.(document.activeElement) ? 1 : 0;
    },
    unfocus: (element) => {
      const node = elements[element];
      if (node?.contains?.(document.activeElement)) document.activeElement.blur();
    },
    holds_focus: (element) => (elements[element]?.contains?.(document.activeElement) ? 1 : 0),
    stored: (key, length) => {
      try { return (read = encoder.encode(localStorage.getItem(text(key, length)) ?? "")).length; } catch { return 0; }
    },
    store: (key, keyLength, words, length) => {
      try { localStorage.setItem(text(key, keyLength), text(words, length)); return 1; } catch { return 0; }
    },
    // The files the page says the application's Images hold, a name a line; -1 where the page says none.
    pictures: () => {
      const names = globalThis.StateUI?.pictures;
      return Array.isArray(names) ? (read = encoder.encode(names.join("\n"))).length : -1;
    },
    // One file to open, or several, of the extensions `accept` lists - any where it lists none.
    open_files: (several, accept, length, listener) => {
      const extensions = text(accept, length);
      const test = testing();
      if (test) {
        test.fileDialog = { kind: "open", answer: (names) =>
          settle(listener, true, chosen(names.map((name) => test.files.get(name)).filter(Boolean))) };
        return;
      }
      const input = document.createElement("input");
      input.type = "file";
      input.multiple = several !== 0;
      if (extensions) input.accept = extensions;
      input.addEventListener("change", () => settle(listener, true, chosen([...input.files])));
      input.addEventListener("cancel", () => settle(listener, true, ""));
      input.click();
    },
    // A place to save `contents` in, `name` suggested and the kinds offered - each its caption, then its extensions:
    // the browser's save dialog where it has one, else a download of the file.
    save_file: (name, nameLength, kinds, kindsLength, contents, length, listener) => {
      const named = text(name, nameLength);
      const offered = text(kinds, kindsLength).split("\u001E").filter(Boolean).map((kind) => kind.split("\u001F"))
        .map(([caption, extensions]) => ({ description: caption,
          accept: { "application/octet-stream": extensions.split(" ").filter(Boolean).map((each) => "." + each) } }));
      const saved = bytes(contents, length).slice();
      const test = testing();
      if (test) {
        test.fileDialog = { kind: "save", answer: (names) => {
          if (names.length === 0) return settle(listener, true, "");
          const file = new File([saved], names[0], { type: typeOf(names[0]) });
          test.files.set(names[0], file);
          settle(listener, true, chosen([file]));
        } };
        return;
      }
      if (typeof showSaveFilePicker === "function") {
        // The place chosen, then the file written, then answered once: the user's cancel is the picker's alone - a
        // write that failed, even with an AbortError, is a failure.
        showSaveFilePicker({ suggestedName: named || undefined, types: offered.length ? offered : undefined })
          .then((handle) => ({ handle }), (picking) => ({ picking }))
          .then(async ({ handle, picking }) => {
            if (picking) return picking?.name === "AbortError" ? { cancelled: true } : { error: picking };
            try {
              const stream = await handle.createWritable();
              await stream.write(saved);
              await stream.close();
              return { handle };
            } catch (error) {
              return { error };
            }
          })
          .then(({ handle, cancelled, error }) => {
            if (cancelled) settle(listener, true, "");
            else if (error) settle(listener, false, String(error?.message ?? error));
            else settle(listener, true, chosen([handle]));
          });
        return;
      }
      const file = new File([saved], named || "download", { type: typeOf(named) });
      const link = document.createElement("a");
      link.href = handOver(file);
      link.download = file.name;
      link.click();
      const told = setTimeout(() => settle(listener, true, chosen([file])), 0);
      letGo(listener, () => clearTimeout(told));
    },
    // The file whole, or its first bytes where a most is given - a slice reads nothing past it: event 1 and its
    // length, its bytes read by `copy_read`.
    read_file: (file, maximum, listener) => {
      fileOf(files[file])
        .then((found) => {
          if (!found) throw new Error("the page holds no such file");
          return (maximum < 0 ? found : found.slice(0, maximum)).arrayBuffer();
        })
        .then((buffer) => { read = new Uint8Array(buffer); event = [1, read.length]; heard(listener); },
          (error) => settle(listener, false, String(error?.message ?? error)));
    },
    file_words: () => (read = encoder.encode(fileAnswer)).length,
    // A request through the browser's own `fetch`, its address read against the page's: event 1 and the status,
    // the headers and the body kept for `request_words` and `request_body`; 0 and why where no answer came.
    send_request: (address, addressLength, method, methodLength, headers, headersLength, body, bodyLength, listener) => {
      const named = text(headers, headersLength).split("\u001F");
      const asked = new Headers();
      for (let index = 0; index + 1 < named.length; index += 2) asked.append(named[index], named[index + 1]);
      const sent = bodyLength > 0 ? bytes(body, bodyLength).slice() : undefined;
      const stopping = new AbortController();
      requestsUnderWay.set(listener, stopping);
      // Read whole - the body too, which a stop still reaches - then answered once, outside what reads it, so
      // what the answer throws is never read as the request's failure.
      fetch(text(address, addressLength),
        { method: text(method, methodLength), headers: asked, body: sent, signal: stopping.signal })
        .then(async (response) => {
          const said = [];
          response.headers.forEach((value, name) => said.push(name, value));
          return { status: response.status, words: said.join("\u001F"), body: new Uint8Array(await response.arrayBuffer()) };
        })
        .then((answer) => ({ answer }), (error) => ({ error }))
        .then(({ answer, error }) => {
          requestsUnderWay.delete(listener);
          requestAnswer = answer ? { words: answer.words, body: answer.body }
            : { words: String(error?.message ?? error), body: new Uint8Array(0) };
          event = answer ? [1, answer.status] : [0];
          heard(listener);
        });
    },
    cancel_request: (listener) => requestsUnderWay.get(listener)?.abort(),
    request_words: () => (read = encoder.encode(requestAnswer.words)).length,
    request_body: () => (read = requestAnswer.body).length,
    // The file, or the address, opened in a window of its own; event 1 where the browser opened one.
    launch_file: (file, listener) => {
      const kept = files[file];
      const test = testing();
      let taken = !!kept;
      if (kept && test) test.launched.push(kept.name);
      else if (kept) taken = openWindow(fileOf(kept).then(handOver));
      const told = setTimeout(() => { event = [taken ? 1 : 0]; heard(listener); }, 0);
      letGo(listener, () => clearTimeout(told));
    },
    // An address whose scheme Swift let through (`WebFileToolkit.launches`).
    launch_address: (address, length, listener) => {
      const target = text(address, length);
      let taken = true;
      const test = testing();
      if (test) test.launched.push(target);
      else taken = openWindow(target);
      const told = setTimeout(() => { event = [taken ? 1 : 0]; heard(listener); }, 0);
      letGo(listener, () => clearTimeout(told));
    },
    // A drag: the element dragged carries `words` as plain text where `draggable`; it takes a drag of plain text where
    // `takes`, and of files from the system where `files` - its entering and leaving counted over its children - each
    // told to `listener`: event 0 started, 1 ended, 2 over, 3 left, 4 dropped words, 5 dropped files kept as the
    // relay keeps a chosen file, `drag_words` reading the words or the files. A private value, `part`,
    // carries its kind alone, its way told as event 6 began, 7 moved, 8 let go where its local surface took it,
    // 9 cancelled - where the pointer stands in the viewport, an end at the last point heard, where it began or over its
    // surface. A start already refused, the element's hand having it, is none.
    offer_drag: (element, words, length, draggable, takes, takesFiles, part, listener) => {
      const node = elements[element];
      if (!node) return;
      node.stateuiDragOff?.();
      const carried = draggable ? text(words, length) : null;
      const tell = (kind, said = "") => { dragWords = said; event = [kind]; heard(listener); };
      const handlers = {};
      if (part) {
        node.setAttribute("draggable", "true");
        const way = (kind, held) => { event = [kind, held.x, held.y]; heard(listener); };
        handlers.dragstart = (start) => {
          start.stopPropagation();
          if (start.defaultPrevented) return;
          start.dataTransfer.setData(partKind, "");
          start.dataTransfer.effectAllowed = "move";
          liftedAsSeen(node, start);
          const held = { node, x: start.clientX, y: start.clientY };
          // Let go, it only stands there: a move told now would propose anew what was never shown.
          held.at = (x, y, dropped) => {
            [held.x, held.y] = [x, y];
            if (!dropped) way(7, held);
          };
          partDrag = held;
          way(6, held);
        };
        handlers.dragend = (end) => {
          end.stopPropagation();
          const held = partDrag;
          if (!held || held.node !== node) return;
          partDrag = null;
          way(end.dataTransfer.dropEffect === "move" ? 8 : 9, held);
        };
      } else if (carried !== null) {
        node.setAttribute("draggable", "true");
        handlers.dragstart = (start) => {
          start.stopPropagation();
          if (start.defaultPrevented) return;
          start.dataTransfer.setData("text/plain", carried);
          start.dataTransfer.effectAllowed = "copy";
          liftedAsSeen(node, start);
          tell(0);
        };
        handlers.dragend = (end) => { end.stopPropagation(); tell(1); };
      } else {
        // Nothing of the browser's own either: a picture's or a link's drag would take the pointer away.
        node.setAttribute("draggable", "false");
      }
      if (takes || takesFiles) {
        let within = 0;
        const holds = (drag, type) => [...(drag.dataTransfer?.types ?? [])].includes(type);
        // A private value is no text and no file, whatever a browser offers beside it: it goes on to its own surface.
        const taken = (drag) => !holds(drag, partKind)
          && ((takesFiles && holds(drag, "Files")) || (takes && holds(drag, "text/plain")));
        handlers.dragenter = (drag) => {
          if (!taken(drag)) return;
          drag.preventDefault();
          drag.stopPropagation();
          if (within++ === 0) tell(2);
        };
        handlers.dragover = (drag) => {
          if (!taken(drag)) return;
          drag.preventDefault();
          drag.stopPropagation();
          drag.dataTransfer.dropEffect = "copy";
          tell(2);
        };
        handlers.dragleave = (drag) => {
          if (!taken(drag)) return;
          drag.stopPropagation();
          if (--within <= 0) { within = 0; tell(3); }
        };
        handlers.drop = (drag) => {
          if (!taken(drag)) return;
          drag.preventDefault();
          drag.stopPropagation();
          within = 0;
          if (takesFiles && drag.dataTransfer.files.length > 0) tell(5, chosen([...drag.dataTransfer.files]));
          else tell(4, drag.dataTransfer.getData("text/plain"));
        };
      }
      for (const [name, handler] of Object.entries(handlers)) node.addEventListener(name, handler);
      // Taken off by the next offer, or with the listener - whichever comes first; the other finds them gone.
      const off = () => {
        for (const [name, handler] of Object.entries(handlers)) node.removeEventListener(name, handler);
        if (partDrag?.node === node) partDrag = null;
        if (node.stateuiDragOff === off) node.stateuiDragOff = null;
      };
      node.stateuiDragOff = off;
      letGo(listener, off);
    },
    drag_words: () => (read = encoder.encode(dragWords)).length,
    // A local drop surface: it takes a part of its own dragged over it, telling the part where it stands.
    take_parts: (element, taking) => {
      const node = elements[element];
      if (!node || Boolean(node.stateuiLocalDropsOff) === Boolean(taking)) return;
      if (!taking) { node.stateuiLocalDropsOff(); return; }
      // A part's own surface is the one the host layer says owns it - no surface around it, nor one of another scope.
      const mine = (drag) => partDrag !== null && partDrag.node.stateuiPartOwner === node
        && [...(drag.dataTransfer?.types ?? [])].includes(partKind);
      // What the surface answers a part of its own over it: no drop where its proposal refuses the part.
      node.stateuiDropEffect = () => (node.stateuiRefusesParts ? "none" : "move");
      const over = (drag) => {
        if (!mine(drag)) return;
        drag.preventDefault();
        drag.dataTransfer.dropEffect = node.stateuiDropEffect();
        partDrag.at(drag.clientX, drag.clientY, drag.type === "drop");
      };
      node.addEventListener("dragenter", over);
      node.addEventListener("dragover", over);
      node.addEventListener("drop", over);
      node.stateuiLocalDropsOff = () => {
        for (const kind of ["dragenter", "dragover", "drop"]) node.removeEventListener(kind, over);
        node.stateuiLocalDropsOff = null;
      };
    },
    // The surface owning the part `element` drags, as the host layer says; 0 for none, which no surface takes.
    part_owner: (element, owner) => {
      const node = elements[element];
      if (node) node.stateuiPartOwner = elements[owner] ?? null;
    },
    // The surface's proposal refuses the part where it is dragged now: the browser shows no drop there.
    refuse_parts: (element, refusing) => {
      const node = elements[element];
      if (node) node.stateuiRefusesParts = Boolean(refusing);
    },
    touch_screen: () => (matchMedia("(pointer: coarse)").matches ? Math.min(screen.width, screen.height) : 0),
    // The visible part of the page against the page's own viewport, part by part: 0 the viewport's height, 1 the
    // visible part's top in it, 2 its height, 3 its scale - what a phone's keyboard over the page leaves visible.
    viewport_part: (part) => {
      const visible = window.visualViewport;
      return [innerHeight, visible?.offsetTop ?? 0, visible?.height ?? innerHeight, visible?.scale ?? 1][part] ?? 0;
    },
    listen_viewport: (listener) => {
      if (!window.visualViewport) return;
      for (const name of ["resize", "scroll"]) hang(listener, window.visualViewport, name, () => heard(listener));
    },
    // How far the keyboard stands over the page's foot, in CSS pixels: what the foot of the page's safe area keeps
    // clear of beside the system's own.
    use_keyboard: (height) => document.documentElement.style.setProperty("--stateui-keyboard", `${height}px`),
  };
  if (probe) {
    for (const [name, run] of Object.entries(relay)) relay[name] = (...given) => probe.relay(name, () => run(...given));
  }

  // What the program reads as its environment: the page address's STATEUI_ parameters, ?STATEUI_TALLY=1.
  const environment = [...new URLSearchParams(location.search)]
    .filter(([key]) => key.startsWith("STATEUI_")).map(([key, value]) => `${key}=${value}`);
  const strings = (list, pointers, buffer) => {
    for (const each of list) {
      const encoded = encoder.encode(each + "\0");
      data().setUint32(pointers, buffer, true);
      bytes(buffer, encoded.length).set(encoded);
      pointers += 4;
      buffer += encoded.length;
    }
    return 0;
  };
  const sizes = (list, count, size) => {
    data().setUint32(count, list.length, true);
    data().setUint32(size, list.reduce((sum, each) => sum + encoder.encode(each).length + 1, 0), true);
    return 0;
  };

  // What the program writes to its standard output and error, a line at a time to the console.
  const lines = { 1: "", 2: "" };
  const say = (descriptor, written) => {
    lines[descriptor] += written;
    const parts = lines[descriptor].split("\n");
    lines[descriptor] = parts.pop();
    for (const line of parts) {
      if (probe?.stages(line)) continue;
      descriptor === 2 ? console.error(line) : console.log(line);
    }
  };

  const system = {
    args_sizes_get: (count, size) => sizes(argv, count, size),
    args_get: (pointers, buffer) => strings(argv, pointers, buffer),
    environ_sizes_get: (count, size) => sizes(environment, count, size),
    environ_get: (pointers, buffer) => strings(environment, pointers, buffer),
    clock_res_get: (clock, into) => { data().setBigUint64(into, 1000n, true); return 0; },
    clock_time_get: (clock, precision, into) => {
      const milliseconds = clock === 0 ? Date.now() : performance.now();
      data().setBigUint64(into, BigInt(Math.round(milliseconds * 1e6)), true);
      return 0;
    },
    fd_write: (descriptor, vectors, count, written) => {
      if (descriptor !== 1 && descriptor !== 2) return EBADF;
      let total = 0;
      for (let index = 0; index < count; index++) {
        const pointer = data().getUint32(vectors + index * 8, true), length = data().getUint32(vectors + index * 8 + 4, true);
        say(descriptor, text(pointer, length));
        total += length;
      }
      data().setUint32(written, total, true);
      return 0;
    },
    fd_read: (descriptor, vectors, count, read) => {
      if (descriptor !== 0) return EBADF;
      data().setUint32(read, 0, true);
      return 0;
    },
    // The standard streams are characters, and descriptor 3 the one directory: the root, empty.
    fd_fdstat_get: (descriptor, into) => {
      if (descriptor > ROOT) return EBADF;
      bytes(into, 24).fill(0);
      data().setUint8(into, descriptor === ROOT ? DIRECTORY : CHARACTERS);
      data().setBigUint64(into + 8, ~0n & 0xffffffffffffffffn, true);
      data().setBigUint64(into + 16, ~0n & 0xffffffffffffffffn, true);
      return 0;
    },
    fd_filestat_get: (descriptor, into) => {
      if (descriptor > ROOT) return EBADF;
      bytes(into, 64).fill(0);
      data().setUint8(into + 16, descriptor === ROOT ? DIRECTORY : CHARACTERS);
      return 0;
    },
    fd_close: (descriptor) => (descriptor > ROOT ? EBADF : 0),
    fd_seek: (descriptor) => (descriptor > 2 ? EBADF : ESPIPE),
    fd_prestat_get: (descriptor, into) => {
      if (descriptor !== ROOT) return EBADF;
      data().setUint8(into, 0);
      data().setUint32(into + 4, 1, true);
      return 0;
    },
    fd_prestat_dir_name: (descriptor, into) => {
      if (descriptor !== ROOT) return EBADF;
      bytes(into, 1).set(encoder.encode("/"));
      return 0;
    },
    path_filestat_get: (descriptor, flags, path, length, into) => {
      if (!["", ".", "/"].includes(text(path, length))) return ENOENT;
      bytes(into, 64).fill(0);
      data().setUint8(into + 16, DIRECTORY);
      return 0;
    },
    path_open: () => ENOENT,
    poll_oneoff: (subscriptions, events, count, happened) => { data().setUint32(happened, 0, true); return ENOSYS; },
    random_get: (into, length) => {
      for (let at = 0; at < length; at += 65536) crypto.getRandomValues(bytes(into + at, Math.min(65536, length - at)));
      return 0;
    },
    sched_yield: () => 0,
    proc_exit: (code) => { throw new Exit(code); },
  };
  // Anything else the program asks of the system it has none of.
  const answered = new Proxy(system, {
    get: (functions, asked) => functions[asked] ?? (() => { console.warn(`WASI: ${String(asked)} is not answered`); return ENOSYS; }),
  });

  const page = {
    element: (number) => elements[number],
    numberOf: (node) => Number(Object.keys(elements).find((number) => elements[number] === node) ?? -1),
    text, bytes,
  };
  const loading = globalThis.document?.getElementById?.("stateui-loading");
  try {
    const identity = fetch(new URL("stateui.json", new URL(url, globalThis.location?.href ?? "file:///")), { cache: "no-store" })
      .then((answer) => (answer.ok ? answer.arrayBuffer() : new ArrayBuffer(0)), () => new ArrayBuffer(0));
    const response = await fetch(url, { cache: "no-store" });
    if (!response.ok) throw new Error(`${url} answered ${response.status}`);
    const module = await received(response, loading?.querySelector("progress"));
    carried = new Uint8Array(await identity);
    const { instance } = await WebAssembly.instantiate(module,
      { ...(imports ? imports(page) : {}), stateui_web: relay, wasi_snapshot_preview1: answered });
    memory = instance.exports.memory;
    table = instance.exports.__indirect_function_table;
    if (suspends) await WebAssembly.promising(instance.exports._start)();
    else instance.exports._start();
    if (loading) {
      loading.setAttribute("data-done", "");
      setTimeout(() => loading.remove(), 400);
    }
    exited?.(0);
  } catch (error) {
    if (error instanceof Exit && (exited || error.code === 0)) return exited?.(error.code);
    console.error(error);
    // The loading screen stands over the page: taken away, so the reason shows rather than a load with no end.
    loading?.remove();
    const shown = document.createElement("pre");
    shown.className = "stateui-failure";
    shown.textContent = `StateUI: ${name} did not start - ${error.message ?? error}`;
    document.body.append(shown);
    // A start that failed ends as one: whoever waits for the program's end - a test's runner - hears it failed.
    exited?.(1);
  }
}
