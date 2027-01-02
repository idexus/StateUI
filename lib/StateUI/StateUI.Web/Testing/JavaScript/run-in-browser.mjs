// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Runs a WebAssembly program of the Web host's suite in a browser - the tests that need the browser's own layout,
// focus, dialogs and input: the conformance suite, and the host's tests that run a host - and ends with the program's
// exit code:
//
//   node run-in-browser.mjs <browser> <program.wasm> [arguments...]
//
// It serves the page on this machine's loopback alone - the host's relay and style sheet, the suite's pictures and
// its driver (browser.mjs) - and drives the browser, headless, over its DevTools pipe: it says what the page writes
// to its console, and answers what the program asks of it - the user's input as the browser takes it, a file of the
// repository read, the verdicts held to their file or written there with STATEUI_UPDATE_EXPORTS=1.
//
// Each test named in a comma-separated list - a class, or a class's test - runs in a program of its own, on a tab
// of its own: a host makes the UI thread's executor MainActor's, and XCTest then starts every later test from a job
// of that executor, inside the drain running it - where every drain the test asks for returns at once, and no
// `await` of an application's handler ever goes on. A new tab takes nothing a run emulated to the next: a touch
// screen, which Chromium gives back as the machine's own pointer, not the desktop's the tab began with.
import { spawn } from "child_process";
import fs from "fs";
import http from "http";
import os from "os";
import path from "path";
import { fileURLToPath } from "url";

const [browser, program, ...args] = process.argv.slice(2);
const here = path.dirname(fileURLToPath(import.meta.url));
const testing = path.resolve(here, "..");
const host = path.resolve(testing, "..");
const repository = path.resolve(host, "../../..");
const exports = path.join(repository, "lib/StateUI/exports");
// The pictures the suite holds, by name, as the stateui tool writes an application's into its page.
const images = path.join(testing, "Tests/Resources/Images");
const pictures = fs.readdirSync(images, { recursive: true, withFileTypes: true })
  .filter((entry) => entry.isFile() && !entry.name.startsWith("."))
  .map((entry) => path.relative(images, path.join(entry.parentPath ?? entry.path, entry.name)).split(path.sep).join("/"))
  .sort();
const width = 1280, height = 800;
// The motion the page's user asks for, whatever the machine's setting: none less, as the suites are written.
const motion = { name: "prefers-reduced-motion", value: "no-preference" };

// The page's files, by their address.
const files = {
  "/stateui-web.js": path.join(host, "JavaScript/stateui-web.js"),
  "/stateui-web.css": path.join(host, "JavaScript/stateui-web.css"),
  "/browser.mjs": path.join(here, "browser.mjs"),
  "/program.wasm": program,
};
const types = { ".js": "text/javascript", ".mjs": "text/javascript", ".css": "text/css", ".wasm": "application/wasm",
  ".png": "image/png", ".svg": "image/svg+xml", ".html": "text/html" };
// The runs: each test named apart, every other argument handed to each.
const [named = "", ...others] = args;
const runs = named.split(",").filter(Boolean);
if (runs.length === 0) runs.push("");
let run = 0;
let worst = 0;
const runArgs = () => [runs[run], ...others].filter(Boolean);
const pageFor = (handed) => `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<link rel="stylesheet" href="./stateui-web.css">
<script>globalThis.StateUI = { acts: {}, told: new Map(), tell(name, words) { this.told.set(name, String(words ?? "")); this.heard?.(name); } };
globalThis.StateUI.pictures = ${JSON.stringify(pictures)};</script>
<script type="module">
  import { start } from "./stateui-web.js";
  import { driver, exited } from "./browser.mjs";
  start("./program.wasm", { imports: driver, args: ${JSON.stringify(handed)}, suspends: true, exited });
</script></head><body></body></html>`;

const held = { taken: 0, stopped: 0 };
const server = http.createServer((request, response) => {
  const address = decodeURIComponent(new URL(request.url, "http://localhost").pathname);
  // The request cases' server (`HostDriver.served()`): 201 - 404 for `/missing` - the method, `X-Asked` and the
  // cookie said back, the body sent back; `/session` sets a cookie; `/held` held five seconds or until its client
  // closes it (`HostDriver.heldRequests()`, counted at `/stateui-held`).
  if (address === "/stateui-held") {
    response.writeHead(200, { "Content-Type": "text/plain", "Cache-Control": "no-store" });
    return response.end(`${held.taken} ${held.stopped}`);
  }
  if (address.startsWith("/stateui-served/")) {
    const body = [];
    request.on("data", (chunk) => body.push(chunk));
    request.on("end", () => {
      const answer = () => {
        response.writeHead(address.endsWith("/missing") ? 404 : 201, {
          "X-Method": request.method, "X-Asked": request.headers["x-asked"] ?? "",
          "X-Cookie": request.headers.cookie ?? "", "Content-Type": "text/plain", "Cache-Control": "no-store",
          ...(address.endsWith("/session") ? { "Set-Cookie": "stateui-session=kept; Path=/" } : {}),
        });
        response.end(Buffer.concat(body));
      };
      if (!address.endsWith("/held")) return answer();
      held.taken += 1;
      const later = setTimeout(answer, 5000);
      response.on("close", () => {
        if (response.writableEnded) return;
        clearTimeout(later);
        held.stopped += 1;
      });
    });
    return;
  }
  const file = address === "/" ? null
    : files[address] ?? (address.startsWith("/Images/") ? path.join(testing, "Tests/Resources", address) : undefined);
  if (file === undefined || (file && !fs.existsSync(file))) {
    response.writeHead(404, { "Cache-Control": "no-store" });
    return response.end();
  }
  response.writeHead(200, { "Content-Type": file ? types[path.extname(file)] ?? "application/octet-stream" : "text/html",
    "Cache-Control": "no-store" });
  response.end(file ? fs.readFileSync(file) : pageFor(runArgs()));
});
// Node's parser takes no method it does not know: a request cases' custom method is answered from the request's own
// line, as the served route answers any other.
server.on("clientError", (error, socket) => {
  const [method = "", target = ""] = (error.rawPacket?.toString("latin1") ?? "").split("\r\n")[0].split(" ");
  if (!target.startsWith("/stateui-served/")) return socket.destroy();
  socket.end(`HTTP/1.1 201 Created\r\nX-Method: ${method}\r\nX-Asked: \r\nX-Cookie: \r\n`
    + "Content-Type: text/plain\r\nCache-Control: no-store\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
});
await new Promise((done) => server.listen(0, "127.0.0.1", done));
const query = ["STATEUI_UPDATE_EXPORTS", "STATEUI_STALE_ONLY"].filter((name) => process.env[name])
  .map((name) => `${name}=${encodeURIComponent(process.env[name])}`).join("&");
const url = `http://127.0.0.1:${server.address().port}/${query ? `?${query}` : ""}`;

// The browser, its DevTools on descriptors 3 and 4: a message a JSON text ended by NUL. Its pointer is a desktop's, a
// mouse that hovers, whatever the machine has - a guest with no mouse says none (hover type 2, pointer type 4: fine).
// It samples no allocation: where it does, in a process it picks at random, the page crashes.
// Design: docs/design/platforms/web/runtime.md#the-conformance-run
const profile = fs.mkdtempSync(path.join(os.tmpdir(), "stateui-conformance-"));
const chrome = spawn(browser, [
  "--headless=new", "--remote-debugging-pipe", `--user-data-dir=${profile}`, `--window-size=${width},${height}`,
  "--no-first-run", "--no-default-browser-check", "--hide-scrollbars", "--mute-audio",
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
  "--blink-settings=primaryHoverType=2,availableHoverTypes=2,primaryPointerType=4,availablePointerTypes=4",
  "--disable-features=GwpAsanMalloc,GwpAsanPartitionAlloc", "--enable-logging=stderr", "about:blank",
], { stdio: ["ignore", "ignore", "pipe", "pipe", "pipe"] });
// What the browser said last, kept to be told if its page crashes: the run's log carries nothing of it otherwise.
const said = [];
chrome.stderr.on("data", (data) => {
  said.push(...data.toString().split("\n").filter((line) => line.length > 0));
  said.splice(0, Math.max(0, said.length - 40));
});
const [, , , toBrowser, fromBrowser] = chrome.stdio;

let next = 0;
const replies = new Map();
const handlers = new Map();
let pending = "";
fromBrowser.on("data", (chunk) => {
  pending += chunk.toString("utf8");
  let end;
  while ((end = pending.indexOf("\0")) >= 0) {
    const message = JSON.parse(pending.slice(0, end));
    pending = pending.slice(end + 1);
    if (message.id !== undefined) {
      replies.get(message.id)?.(message);
      replies.delete(message.id);
    } else {
      handlers.get(message.method)?.(message.params, message.sessionId);
    }
  }
});

/** Sends `method` to the browser - to the page's session, where one is given - and answers its result. */
function send(method, params = {}, sessionId = undefined) {
  const id = ++next;
  return new Promise((done, failed) => {
    replies.set(id, (reply) => (reply.error ? failed(new Error(`${method}: ${reply.error.message}`)) : done(reply.result)));
    toBrowser.write(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }) + "\0");
  });
}

const ended = (code) => {
  server.close();
  chrome.kill();
  // The browser may still be writing its profile as it goes: what it leaves is the system's temporary folder's.
  try { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 3 }); } catch {}
  process.exit(code);
};
// A run that hears nothing for so long has stopped.
let heardLast = Date.now();
setInterval(() => {
  if (Date.now() - heardLast < Number(process.env.STATEUI_SILENCE ?? 300_000)) return;
  console.error("conformance: the page said nothing for too long");
  ended(2);
}, 10_000).unref();

// The tab the run stands on, and its session.
let targetId;
let sessionId;
const page$ = (method, params) => send(method, params, sessionId);
// The page reads and writes the clipboard as a user who allowed it does: an Edit menu's paste reads it.
await send("Browser.grantPermissions", { permissions: ["clipboardReadWrite", "clipboardSanitizedWrite"] });

// Whether the run's tests said how they went: a program ending before they do - its loop never started - has failed.
let summarized = false;
handlers.set("Runtime.consoleAPICalled", ({ type, args: values }) => {
  heardLast = Date.now();
  const line = values.map((value) => value.value ?? value.description ?? "").join(" ");
  if (/^\s*Executed \d+ tests?,/.test(line)) summarized = true;
  (type === "error" || type === "warning" ? process.stderr : process.stdout).write(line + "\n");
});
handlers.set("Runtime.exceptionThrown", ({ exceptionDetails }) => {
  process.stderr.write(`exception: ${exceptionDetails.exception?.description ?? exceptionDetails.text}\n`);
});
// The page leaving its document - a way back past its own history - ends the program with it.
handlers.set("Page.frameNavigated", ({ frame }) => {
  if (frame.parentId || frame.url === url || frame.url === "about:blank") return;
  console.error(`conformance: the page left for ${frame.url}`);
  ended(3);
});
handlers.set("Inspector.targetCrashed", () => {
  console.error("conformance: the page crashed");
  for (const line of said) console.error(`browser: ${line}`);
  ended(3);
});

// What the program asks the controller: the user's input, a file. Each answer is words, or null for none.
const keys = {
  Enter: { key: "Enter", code: "Enter", windowsVirtualKeyCode: 13, text: "\r" },
  Escape: { key: "Escape", code: "Escape", windowsVirtualKeyCode: 27 },
  Tab: { key: "Tab", code: "Tab", windowsVirtualKeyCode: 9 },
  Backspace: { key: "Backspace", code: "Backspace", windowsVirtualKeyCode: 8 },
  Delete: { key: "Delete", code: "Delete", windowsVirtualKeyCode: 46 },
  ArrowUp: { key: "ArrowUp", code: "ArrowUp", windowsVirtualKeyCode: 38 },
  ArrowDown: { key: "ArrowDown", code: "ArrowDown", windowsVirtualKeyCode: 40 },
  PageDown: { key: "PageDown", code: "PageDown", windowsVirtualKeyCode: 34 },
  PageUp: { key: "PageUp", code: "PageUp", windowsVirtualKeyCode: 33 },
  Space: { key: " ", code: "Space", windowsVirtualKeyCode: 32, text: " " },
  ArrowLeft: { key: "ArrowLeft", code: "ArrowLeft", windowsVirtualKeyCode: 37 },
  ArrowRight: { key: "ArrowRight", code: "ArrowRight", windowsVirtualKeyCode: 39 },
  Home: { key: "Home", code: "Home", windowsVirtualKeyCode: 36 },
  End: { key: "End", code: "End", windowsVirtualKeyCode: 35 },
};
async function answer(message) {
  // The mouse: pressed, released, moved - its button, the left unless one is named, held down where `held` - or its
  // wheel turned.
  if (message.mouse) {
    const { mouse: type, x, y, count = 1, held = false, deltaX = 0, deltaY = 0, button = "left" } = message;
    const pressing = type === "mousePressed" || type === "mouseReleased" || held;
    await page$("Input.dispatchMouseEvent", { type, x, y, button: pressing ? button : "none",
      buttons: type === "mousePressed" || held ? (button === "right" ? 2 : 1) : 0, clickCount: pressing ? count : 0, deltaX, deltaY,
      modifiers: message.modifiers ?? 0 });
    return "";
  }
  if (message.touch) {
    await page$("Input.dispatchTouchEvent", { type: message.touch,
      touchPoints: (message.points ?? []).map(([x, y], id) => ({ x, y, id })) });
    return "";
  }
  // The user's languages, a comma apart, the first the browser's own, and the local zone; "" for the machine's.
  if (message.languages !== undefined) {
    const { userAgent } = await send("Browser.getVersion");
    const first = message.languages.split(",")[0];
    await page$("Emulation.setUserAgentOverride", { userAgent, ...(first ? { acceptLanguage: message.languages } : {}) });
    await page$("Emulation.setLocaleOverride", {});
    if (first) await page$("Emulation.setLocaleOverride", { locale: first });
    await page$("Emulation.setTimezoneOverride", { timezoneId: message.zone ?? "" });
    return "";
  }
  // The screen's density: `density` device pixels to a CSS pixel - the window `width` wide where one is given - as a
  // window moved to another screen meets.
  if (message.density !== undefined) {
    await page$("Emulation.setDeviceMetricsOverride", { width: message.width ?? width, height, deviceScaleFactor: message.density, mobile: false });
    return "";
  }
  // The window's pointer a touch screen's - none that hovers, a coarse one - for the rest of the run.
  if (message.touchScreen) {
    await page$("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 5 });
    return "";
  }
  // What stands over the window's edges, in CSS pixels - a phone's notch and home indicator - as `env(safe-area-inset-*)`
  // gives it.
  if (message.safeTop !== undefined) {
    await page$("Emulation.setSafeAreaInsetsOverride", { insets: {
      top: message.safeTop, left: message.safeLeft ?? 0, bottom: message.safeBottom ?? 0, right: message.safeRight ?? 0,
    } });
    return "";
  }
  // The colors the window shows at points, as "red,green,blue,alpha" of each in turn: the pixel each stands in, of
  // one picture of the rectangle of whole pixels around them - a picture cut between pixels blends its neighbors,
  // and one begun past the window's edge is no picture of it. A point past the picture shows nothing.
  if (message.pixel) {
    const [xs, ys] = [message.pixel.map(([x]) => x), message.pixel.map(([, y]) => y)];
    const [left, top] = [Math.max(0, Math.floor(Math.min(...xs))), Math.max(0, Math.floor(Math.min(...ys)))];
    const [width, height] = [Math.max(1, Math.floor(Math.max(...xs)) - left + 1), Math.max(1, Math.floor(Math.max(...ys)) - top + 1)];
    const { data } = await page$("Page.captureScreenshot", { format: "png", clip: { x: left, y: top, width, height, scale: 1 } });
    const places = JSON.stringify(message.pixel.map(([x, y]) => [x - left, y - top]));
    const { result } = await page$("Runtime.evaluate", { awaitPromise: true, returnByValue: true, expression: `(async () => {
      const picture = await createImageBitmap(await (await fetch("data:image/png;base64,${data}")).blob());
      const painter = new OffscreenCanvas(picture.width, picture.height).getContext("2d");
      painter.drawImage(picture, 0, 0);
      const { data, width, height } = painter.getImageData(0, 0, picture.width, picture.height);
      return ${places}.map(([x, y]) => {
        const [column, row] = [Math.floor(x * devicePixelRatio), Math.floor(y * devicePixelRatio)];
        if (column < 0 || row < 0 || column >= width || row >= height) return "0,0,0,0";
        const at = (row * width + column) * 4;
        return [data[at], data[at + 1], data[at + 2], data[at + 3]].join(",");
      }).join(",");
    })()` });
    return result.value ?? null;
  }
  // The box the pixels of one color stand in, inside a rectangle of the window, as "left,top,width,height" in CSS
  // pixels from the rectangle's corner; "" where none is near the color.
  if (message.ink) {
    const [[x, y], [width, height]] = message.ink;
    const [red, green, blue] = message.color.split(",").map(Number);
    const { data } = await page$("Page.captureScreenshot", { format: "png", clip: { x, y, width, height, scale: 1 } });
    const { result } = await page$("Runtime.evaluate", { awaitPromise: true, returnByValue: true, expression: `(async () => {
      const picture = await createImageBitmap(await (await fetch("data:image/png;base64,${data}")).blob());
      const painter = new OffscreenCanvas(picture.width, picture.height).getContext("2d");
      painter.drawImage(picture, 0, 0);
      const { data, width, height } = painter.getImageData(0, 0, picture.width, picture.height);
      let [left, top, right, bottom] = [width, height, -1, -1];
      for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
        const at = (y * width + x) * 4;
        const near = Math.abs(data[at] - ${red}) < 64 && Math.abs(data[at + 1] - ${green}) < 64
          && Math.abs(data[at + 2] - ${blue}) < 64;
        if (near) [left, top, right, bottom] = [Math.min(left, x), Math.min(top, y), Math.max(right, x), Math.max(bottom, y)];
      }
      const scale = width / ${width};
      return right < 0 ? "" : [left, top, right - left + 1, bottom - top + 1].map((n) => n / scale).join(",");
    })()` });
    return result.value ?? null;
  }
  // What assistive technology meets of the element `accessible` selects, as the browser's accessibility tree holds
  // it: its role and name, a space apart; "" where the tree leaves it out, null where nothing is selected.
  if (message.accessible !== undefined) {
    const { result } = await page$("Runtime.evaluate", { expression: `document.querySelector(${JSON.stringify(message.accessible)})` });
    if (!result.objectId) return null;
    const { nodes } = await page$("Accessibility.getPartialAXTree", { objectId: result.objectId, fetchRelatives: false });
    const node = nodes[0];
    if (message.activeDescendant) {
      return node?.properties?.find(p => p.name === "activedescendant")?.value.relatedNodes?.[0]?.idref ?? "";
    }
    return !node || node.ignored ? "" : [node.role?.value, node.name?.value].filter(Boolean).join(" ");
  }
  // The page's garbage collected now, so what nothing holds any more goes - what a test's `WeakRef` asks after.
  if (message.collect) {
    await page$("HeapProfiler.collectGarbage");
    return "";
  }
  if (message.insertText !== undefined) {
    await page$("Input.insertText", { text: message.insertText });
    return "";
  }
  // The browser's font size in pixels, as its settings change it with the page open.
  if (message.fontSize !== undefined) {
    await page$("Page.setFontSizes", { fontSizes: { standard: message.fontSize } });
    return "";
  }
  // Words an input method composes, marked, its caret after them: what a commit by `insertText` then replaces.
  if (message.compose !== undefined) {
    const at = message.compose.length;
    await page$("Input.imeSetComposition", { text: message.compose, selectionStart: at, selectionEnd: at });
    return "";
  }
  if (message.key) {
    const key = keys[message.key];
    if (!key) throw new Error(`no key ${message.key}`);
    await page$("Input.dispatchKeyEvent", { type: "keyDown", ...key, modifiers: message.modifiers ?? 0 });
    await page$("Input.dispatchKeyEvent", { type: "keyUp", ...key, text: undefined, modifiers: message.modifiers ?? 0 });
    return "";
  }
  if (message.read !== undefined) {
    const file = path.join(repository, message.read);
    return fs.existsSync(file) ? fs.readFileSync(file, "utf8") : null;
  }
  // A verdicts' file under exports: written with STATEUI_UPDATE_EXPORTS=1, read back otherwise, for the program to
  // hold its own to.
  if (message.hold !== undefined) {
    const file = path.join(exports, message.hold);
    if (!file.startsWith(exports + path.sep)) throw new Error(`${message.hold} stands outside ${exports}`);
    if (process.env.STATEUI_UPDATE_EXPORTS === "1") {
      fs.mkdirSync(path.dirname(file), { recursive: true });
      fs.writeFileSync(file, message.text);
      return message.text;
    }
    return fs.existsSync(file) ? fs.readFileSync(file, "utf8") : "";
  }
  throw new Error(`nothing answers ${JSON.stringify(message)}`);
}

/** Opens the run's tab on the page, closing the last run's: its window, its desktop's pointer, its motion. */
async function openTab() {
  const last = targetId;
  ({ targetId } = await send("Target.createTarget", { url: "about:blank" }));
  ({ sessionId } = await send("Target.attachToTarget", { targetId, flatten: true }));
  if (last) await send("Target.closeTarget", { targetId: last });
  await page$("Runtime.addBinding", { name: "stateuiDriver" });
  await page$("Runtime.enable");
  await page$("Page.enable");
  await page$("Emulation.setFocusEmulationEnabled", { enabled: true });
  await page$("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: false });
  await page$("Emulation.setEmulatedMedia", { features: [motion] });
  await page$("Page.navigate", { url });
}

handlers.set("Runtime.bindingCalled", async ({ name, payload }) => {
  if (name !== "stateuiDriver") return;
  heardLast = Date.now();
  const { number, message, exit } = JSON.parse(payload);
  if (exit !== undefined) {
    if (!summarized) console.error(`conformance: ${runs[run] || "the run"} ended before its tests said how they went`);
    worst = Math.max(worst, summarized ? exit : 1);
    summarized = false;
    run += 1;
    if (run >= runs.length) return ended(worst);
    // The next test in a program of its own, on a tab of its own.
    await openTab();
    return;
  }
  const asked = run;
  let words;
  try {
    words = await answer(message);
  } catch (error) {
    console.error(`conformance: ${error.message}`);
    words = null;
  }
  try {
    await page$("Runtime.evaluate", { expression: `stateuiAnswered(${number}, ${JSON.stringify(words)})` });
  } catch (error) {
    // A program that ended before its answer came hears it nowhere: the page has moved on to the next test.
    if (run !== asked) return;
    console.error(`conformance: ${error.message}`);
    ended(3);
  }
});
await openTab();
