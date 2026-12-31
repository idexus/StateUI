// Run against a local Studio Web head: node panel-menu.mjs http://127.0.0.1:8460/.
// CHROMIUM names the browser. STUDIO_SCREENSHOTS optionally receives the inspected viewports.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdtemp, mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";

const address = process.argv[2] ?? "http://127.0.0.1:8460/";
const executable = process.env.CHROMIUM ?? (process.platform === "darwin"
  ? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" : "chromium");
const profile = await mkdtemp(join(tmpdir(), "studio-panel-menu-"));
const browser = spawn(executable, ["--headless=new", "--remote-debugging-port=0", "--lang=en-US",
  "--no-first-run", "--no-default-browser-check", `--user-data-dir=${profile}`, address], { stdio: "ignore" });
const closed = new Promise((resolve) => browser.once("close", resolve));
let socket;

async function until(read) {
  const end = Date.now() + 20000;
  while (Date.now() < end) {
    const value = await read();
    if (value) return value;
    await sleep(50);
  }
  throw Error("Studio did not reach the expected browser state within 20 seconds");
}

// The checks use a rendered hit target and the browser's accessibility tree independently.
function panelMenus() {
  const point = e => { const r = e.getBoundingClientRect(); return { x: r.x + r.width / 2, y: r.y + r.height / 2 }; };
  const reached = e => {
    const {x, y} = point(e);
    return e.checkVisibility({ opacityProperty: true, visibilityProperty: true })
      && !e.closest('[inert], [aria-hidden="true"]') && e.contains(document.elementFromPoint(x, y));
  };
  return [...document.querySelectorAll('[data-identifier^="studio.panel."]')].map(panel => {
    const buttons = [...panel.querySelectorAll("button")];
    const menus = buttons.filter(e => (e.matches('[data-identifier^="studio.menu."]')
      || e.querySelector('[data-glyph="more"]')) && reached(e));
    return { id: panel.dataset.identifier, menus: menus.map(e => {
      const r = e.getBoundingClientRect(), style = getComputedStyle(e);
      const glyph = e.querySelector('img, [data-glyph="more"]')?.getBoundingClientRect();
      let top = r.top, bottom = r.bottom;
      for (let holder = e.parentElement; holder; holder = holder.parentElement) {
        if (["hidden", "clip", "auto", "scroll"].includes(getComputedStyle(holder).overflowY)) {
          const box = holder.getBoundingClientRect();
          top = Math.max(top, box.top); bottom = Math.min(bottom, box.bottom);
        }
      }
      return { paintedWidth: glyph?.width ?? 0, visibleHeight: Math.max(0, bottom - top), label: e.getAttribute("aria-label"), ...point(e), width: r.width, height: r.height,
        background: style.backgroundColor, border: style.borderTopWidth };
    }) };
  });
}

try {
  const port = await until(async () => (await readFile(join(profile, "DevToolsActivePort"), "utf8")
    .catch(() => "")).split("\n")[0]);
  const target = await until(async () => (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json())
    .find(t => t.type === "page" && t.url.startsWith(address)));
  socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => { socket.onopen = resolve; socket.onerror = reject; });
  let sequence = 0;
  const waiting = new Map();
  socket.onmessage = ({ data }) => {
    const result = JSON.parse(data), call = waiting.get(result.id);
    if (!call) return;
    waiting.delete(result.id);
    if (result.error) call.reject(Error(result.error.message)); else call.resolve(result.result);
  };
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    const id = ++sequence;
    waiting.set(id, {resolve, reject}); socket.send(JSON.stringify({id, method, params}));
  });
  const read = async expression => {
    const answer = await send("Runtime.evaluate", { expression, returnByValue: true });
    if (answer.exceptionDetails) throw Error(answer.exceptionDetails.exception?.description ?? answer.exceptionDetails.text);
    return answer.result.value;
  };
  const click = async ({ x, y }) => {
    for (const [type, buttons] of [["mousePressed", 1], ["mouseReleased", 0]])
      await send("Input.dispatchMouseEvent", { type, x, y, button: "left", buttons, clickCount: 1 });
  };
  const escape = async () => {
    for (const type of ["keyDown", "keyUp"])
      await send("Input.dispatchKeyEvent", { type, key: "Escape", code: "Escape", windowsVirtualKeyCode: 27 });
  };

  await send("Emulation.setEmulatedMedia", {features:[{name:"prefers-reduced-motion", value:"reduce"}]});
  for (const [width, height] of [[1440, 900], [840, 880], [390, 740]]) {
    await send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: false });
    await until(() => read(`window.innerWidth === ${width} && !!document.querySelector('[data-identifier^="studio.menu."]')`));
    await send("Input.dispatchMouseEvent", {type:"mouseMoved", x: 1, y: 1});
    let previous;
    const panels = await until(async () => {
      const now = await read(`(${panelMenus})()`), measured = JSON.stringify(now);
      const stable = now.length > 0 && measured === previous;
      previous = measured;
      return stable && now;
    });
    assert.ok(panels.length > 0);
    const ax = await send("Accessibility.getFullAXTree");
    const owners = ax.nodes.filter(n => !n.ignored && n.role?.value === "button"
      && ["Panel menu", "More"].includes(n.name?.value));
    assert.equal(owners.length, panels.length, `one accessible menu in each panel at ${width}px`);
    for (const panel of panels) {
      assert.equal(panel.menus.length, 1, `one visible and clickable overflow in ${panel.id} at ${width}px`);
      const menu = panel.menus[0];
      assert.equal(menu.label, "Panel menu");
      assert.match(menu.background, /^rgba\([^,]+,[^,]+,[^,]+, 0\)$/, "transparent at rest");
      assert.equal(menu.border, "0px");
      assert.ok(menu.paintedWidth >= 12, "the overflow glyph is visible inside the button");
      assert.ok(menu.visibleHeight >= menu.height - 1, "the whole button is visible within the header");
      assert.ok(menu.width >= 28 && menu.height >= 28, "the transparent button retains its hit area");
      await click(menu);
      const entries = await until(() => read(`document.querySelector(':popover-open')?.innerText.split('\\n').filter(Boolean)`));
      assert.equal(new Set(entries).size, entries.length, "each top-level command appears once");
      for (const command of ["Split right", "Split down", "Close tab", "Close panel"])
        assert.ok(entries.includes(command), `${panel.id} offers ${command}`);
      if (entries.includes("Save")) {
        for (const command of ["Lock", "Open beside", "Open preview", "Open separately"])
          assert.ok(entries.includes(command), `document menu offers ${command}`);
      } else {
        for (const command of ["Add Tasks", "Help"]) assert.ok(entries.includes(command), `tool menu offers ${command}`);
      }
      if (panels.length === 4 && entries.includes("Help"))
        for (const command of ["Move tab to", "Move panel to"]) assert.ok(entries.includes(command));
      const shortcuts = await read(`[...document.querySelector(':popover-open').querySelectorAll('[aria-keyshortcuts]')].map(e=>e.getAttribute('aria-keyshortcuts')).filter(Boolean)`);
      assert.equal(new Set(shortcuts).size, shortcuts.length);
      await escape();
      await until(() => read("!document.querySelector(':popover-open')"));
    }
    if (process.env.STUDIO_SCREENSHOTS) {
      await mkdir(process.env.STUDIO_SCREENSHOTS, {recursive:true});
      await send("Input.dispatchMouseEvent", {type:"mouseMoved", x:1, y:1});
      const {data} = await send("Page.captureScreenshot", {format:"png"});
      await writeFile(join(process.env.STUDIO_SCREENSHOTS, `studio-web-${width}.png`), Buffer.from(data, "base64"));
    }
    console.log(`${width}×${height}: ${panels.length} transparent panel menus, each reachable once.`);
  }
} finally {
  socket?.close(); browser.kill();
  await closed;
  await rm(profile, {recursive:true, force:true});
}
