// Verify window placement and private browsing in installed Crest.
import assert from "node:assert/strict";
import { execFile, spawn } from "node:child_process";
import { mkdtemp, readFile, rm, unlink } from "node:fs/promises";
import { createServer } from "node:http";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import { promisify } from "node:util";

// Settle a wait by its deadline, so a window that never answers still reaches cleanup.
const within = (promise, deadline, message) => {
  let timer;
  const timeout = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error(message)), Math.max(0, deadline - Date.now()));
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
};

const profile = await mkdtemp(join(tmpdir(), "crest-alpha-"));
const executable = process.argv[2] ?? join(process.env.LOCALAPPDATA, "Crest", "Application", "chrome.exe");
let browser;
let socket;

async function debugTargets() {
  const port = await readFile(join(profile, "DevToolsActivePort"), "utf8").catch(() => "");
  if (!port) return [];
  return fetch(`http://127.0.0.1:${Number(port.split("\n")[0])}/json/list`,
    { signal: AbortSignal.timeout(2000) }).then(response => response.json()).catch(() => []);
}

async function openWindow(allowsSetup) {
  await unlink(join(profile, "DevToolsActivePort")).catch(error => {
    if (error.code !== "ENOENT") throw error;
  });
  browser = spawn(executable, [
    "--no-first-run", "--no-default-browser-check", "--disable-backgrounding-occluded-windows",
    "--remote-debugging-port=0", `--user-data-dir=${profile}`,
  ], { env: { ...process.env, CREST_ISOLATED_SESSION: "1" }, stdio: "inherit" });
  let failure;
  browser.on("error", error => { failure = error; });
  const deadline = Date.now() + 90_000;
  while (Date.now() < deadline) {
    if (failure || browser.exitCode !== null) throw failure ?? new Error(`Crest exited with ${browser.exitCode}`);
    const list = await debugTargets();
    const target = list.find(page => page.url.split("/")[2] === "crest-desktop" && page.url.startsWith("chrome://"));
    if (target) {
      socket = new WebSocket(target.webSocketDebuggerUrl);
      break;
    }
    await delay(250);
  }
  if (!socket) throw new Error("Crest did not open its desktop WebUI");
  const settles = Date.now() + 45_000;
  await within(new Promise((resolve, reject) => {
    socket.onopen = resolve;
    socket.onerror = () => reject(new Error("Could not connect to the installed window"));
  }), settles, "The installed window did not accept a connection");
  const answers = new Map();
  const connected = socket;
  connected.onmessage = ({ data }) => {
    const message = JSON.parse(data);
    answers.get(message.id)?.(message);
    answers.delete(message.id);
  };
  let sent = 0;
  const evaluate = expression => new Promise(resolve => {
    const id = ++sent;
    answers.set(id, resolve);
    connected.send(JSON.stringify({ id, method: "Runtime.evaluate", params: { expression, awaitPromise: true, returnByValue: true } }));
  });
  // The window's page may still be loading, or load again, when the target first lists: the
  // engine then answers with an error and no value, so ask again until it settles.
  let ready, detail;
  while (ready === undefined && Date.now() < settles) {
    const message = await within(evaluate(`(() => {
      const failure = document.querySelector(".boot-failure");
      if (failure) return failure.textContent;
      const setup = document.querySelector(".setup-window");
      if (!setup) return document.querySelector(".browser-window") ? true : undefined;
      if (${allowsSetup}) {
        const next = [...setup.querySelectorAll(".setup-button.primary:enabled")]
          .findLast(button => button.offsetWidth && !button.closest("[inert]"));
        next?.click();
      }
    })()`), settles, "The installed interface did not respond").catch(error => ({ error: error.message }));
    const value = message.result?.result?.value;
    if (value === true || typeof value === "string") ready = value;
    else {
      detail = JSON.stringify(message.error ?? message.result?.exceptionDetails ?? message.result);
      await delay(500);
    }
  }
  if (ready !== true) throw new Error(`The installed interface failed to open: ${ready ?? detail ?? "it did not finish opening"}`);
  return async expression => {
    const message = await within(evaluate(expression), Date.now() + 5_000, "The browser window did not answer");
    if (message.error || message.result.exceptionDetails) {
      throw new Error(JSON.stringify(message.error ?? message.result.exceptionDetails));
    }
    return message.result.result.value;
  };
}

async function shell(evaluate, ...args) {
  const [status, data] = await evaluate(`new Promise(resolve => {
    const previous = window.crestCoreReply;
    window.crestCoreReply = (id, status, data) => {
      if (id !== -1) return previous(id, status, data);
      window.crestCoreReply = previous;
      resolve([status, data ? JSON.parse(atob(data)) : null]);
    };
    chrome.send("crestCore", ${JSON.stringify([-1, ...args])});
  })`);
  assert.equal(status, 0, `The shell rejected ${args.join(" ")}`);
  return data;
}

async function waitForFrame(evaluate, maximized) {
  const deadline = Date.now() + 5_000;
  do {
    const { window, frame } = await shell(evaluate, "hello");
    if (frame.maximized === maximized) return window;
    await delay(100);
  } while (Date.now() < deadline);
  throw new Error(`The frame did not reach the requested maximized state (${maximized})`);
}

// The outer frame belongs to the native Views widget, so move it through
// Windows. Only the smoke process's first ordinary window is open here.
async function moveAndResize(pid) {
  const script = String.raw`
    $ErrorActionPreference = 'Stop'
    Add-Type @'
    using System;
    using System.Runtime.InteropServices;
    public static class SmokeWindow {
      [StructLayout(LayoutKind.Sequential)]
      public struct Rect {
        public int Left, Top, Right, Bottom;
        public int[] Bounds() {
          return new[] { Left, Top, Right - Left, Bottom - Top };
        }
      }
      [StructLayout(LayoutKind.Sequential)]
      public struct MonitorInfo {
        public int Size;
        public Rect Monitor, Work;
        public int Flags;
      }
      [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
      [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out Rect rect);
      [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr hwnd);
      [DllImport("user32.dll")] public static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint flags);
      [DllImport("user32.dll", ExactSpelling = true)]
      public static extern bool GetMonitorInfoW(IntPtr monitor, ref MonitorInfo info);
      [DllImport("user32.dll")] public static extern bool SetWindowPos(
          IntPtr hwnd, IntPtr after, int x, int y, int width, int height, uint flags);
    }
'@
    $hwnd = (Get-Process -Id ${pid}).MainWindowHandle
    $context = [SmokeWindow]::SetThreadDpiAwarenessContext([IntPtr](-4))
    if ($hwnd -eq [IntPtr]::Zero -or $context -eq [IntPtr]::Zero) { throw 'No DPI-aware Crest window' }
    $before = New-Object 'SmokeWindow+Rect'
    $after = New-Object 'SmokeWindow+Rect'
    $monitor = New-Object 'SmokeWindow+MonitorInfo'
    $monitor.Size = [Runtime.InteropServices.Marshal]::SizeOf($monitor)
    if (-not [SmokeWindow]::GetWindowRect($hwnd, [ref]$before) -or
        -not [SmokeWindow]::GetMonitorInfoW([SmokeWindow]::MonitorFromWindow($hwnd, 2), [ref]$monitor)) {
      throw 'Could not measure the first window and its monitor'
    }
    $scale = [SmokeWindow]::GetDpiForWindow($hwnd) / 96
    $left, $top, $workWidth, $workHeight = $monitor.Work.Bounds()
    $x = [int]($left + 40 * $scale)
    $y = [int]($top + 32 * $scale)
    $width = [int][Math]::Min(760 * $scale, $workWidth - 64 * $scale)
    $height = [int][Math]::Min(520 * $scale, $workHeight - 56 * $scale)
    if ($width -lt 640 * $scale -or $height -lt 420 * $scale) {
      throw 'The work area cannot fit the smoke rectangle'
    }
    if (-not [SmokeWindow]::SetWindowPos($hwnd, [IntPtr]::Zero, $x, $y, $width, $height, 20) -or
        -not [SmokeWindow]::GetWindowRect($hwnd, [ref]$after)) {
      throw 'Could not move and resize the first window'
    }
    @{ before = $before.Bounds(); after = $after.Bounds(); expected = @($x, $y, $width, $height) } |
      ConvertTo-Json -Compress
  `;
  const { stdout } = await promisify(execFile)("powershell.exe", [
    "-NoProfile", "-NonInteractive", "-EncodedCommand", Buffer.from(script, "utf16le").toString("base64"),
  ], { timeout: 20_000, windowsHide: true });
  const { before, after, expected } = JSON.parse(stdout);
  assert.deepEqual(after, expected, "Windows did not apply the requested rectangle");
  assert.notDeepEqual(after.slice(0, 2), before.slice(0, 2), "The window did not move");
  assert.notDeepEqual(after.slice(2), before.slice(2), "The window did not resize");
}

const bounds = "[screenX, screenY, outerWidth, outerHeight]";

async function waitForBounds(evaluate, accepts) {
  const deadline = Date.now() + 5_000;
  let measured;
  do {
    measured = await evaluate(bounds);
    if (accepts(measured)) return measured;
    await delay(100);
  } while (Date.now() < deadline);
  throw new Error(`Unexpected browser bounds ${JSON.stringify(measured)}`);
}

async function quit(evaluate) {
  const exited = new Promise(resolve => browser.once("exit", resolve));
  await shell(evaluate, "quit");
  assert.equal(await within(exited, Date.now() + 30_000, "Crest did not quit"), 0);
  socket.close();
  socket = undefined;
}

async function verifyPrivateNavigation(evaluate) {
  const title = "Installed Crest private browsing";
  const server = createServer((_request, response) => {
    response.writeHead(200, { "Content-Type": "text/html; charset=utf-8", Connection: "close" });
    response.end(`<!doctype html><title>${title}</title><h1>${title}</h1>`);
  });
  try {
    await new Promise((resolve, reject) => {
      server.once("error", reject);
      server.listen(0, "127.0.0.1", resolve);
    });
    const url = `http://127.0.0.1:${server.address().port}/private`;
    await shell(evaluate, "window", "private", url);
    const deadline = Date.now() + 15_000;
    do {
      const pages = await debugTargets();
      const privateWindow = pages.some(page => page.url.startsWith("chrome://crest-desktop/") &&
        new URL(page.url).searchParams.get("kind") === "private");
      if (privateWindow && pages.some(page => page.url === url && page.title === title)) return;
      await delay(100);
    } while (Date.now() < deadline);
    throw new Error("The installed Private Window did not load its first page");
  } finally {
    await new Promise(resolve => server.close(resolve));
  }
}

try {
  let evaluate = await openWindow(true);
  const window = await waitForFrame(evaluate, false);
  const initial = await evaluate(bounds);
  await moveAndResize(browser.pid);
  const restored = await waitForBounds(evaluate, measured =>
    (measured[0] !== initial[0] || measured[1] !== initial[1]) &&
    (measured[2] !== initial[2] || measured[3] !== initial[3]));
  assert.equal(await waitForFrame(evaluate, false), window);
  await shell(evaluate, "window", "maximize", "");
  assert.equal(await waitForFrame(evaluate, true), window);
  await quit(evaluate);

  evaluate = await openWindow(false);
  assert.equal(await waitForFrame(evaluate, true), window);
  await shell(evaluate, "window", "maximize", "");
  assert.equal(await waitForFrame(evaluate, false), window);
  await waitForBounds(evaluate, measured => measured.every((value, index) => value === restored[index]));
  await verifyPrivateNavigation(evaluate);
  await quit(evaluate);
  console.log(`Installed Crest restored window ${window}, maximized, with Restore Down bounds ${JSON.stringify(restored)}.`);
  console.log("Installed Crest loaded the first page in a Private Window.");
} finally {
  socket?.close();
  if (browser?.pid && browser.exitCode === null) {
    const stop = spawn("taskkill", ["/T", "/F", "/PID", String(browser.pid)], { stdio: "inherit" });
    await new Promise(resolve => stop.once("exit", resolve));
  }
  await rm(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
}
