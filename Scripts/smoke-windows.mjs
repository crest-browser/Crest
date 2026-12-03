// Verify that an installed Crest keeps its maximized window and restore bounds across a relaunch.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdtemp, readFile, rm, unlink } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { setTimeout as delay } from "node:timers/promises";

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
    const port = await readFile(join(profile, "DevToolsActivePort"), "utf8").catch(() => "");
    if (port) {
      const list = await fetch(`http://127.0.0.1:${Number(port.split("\n")[0])}/json/list`,
        { signal: AbortSignal.timeout(2000) }).then(response => response.json()).catch(() => []);
      const target = list.find(page => page.url.split("/")[2] === "crest-desktop" && page.url.startsWith("chrome://"));
      if (target) {
        socket = new WebSocket(target.webSocketDebuggerUrl);
        break;
      }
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

async function quit(evaluate) {
  const exited = new Promise(resolve => browser.once("exit", resolve));
  await shell(evaluate, "quit");
  assert.equal(await within(exited, Date.now() + 30_000, "Crest did not quit"), 0);
  socket.close();
  socket = undefined;
}

try {
  const bounds = "[screenX, screenY, outerWidth, outerHeight]";
  let evaluate = await openWindow(true);
  const window = await waitForFrame(evaluate, false);
  const restored = await evaluate(bounds);
  await shell(evaluate, "window", "maximize", "");
  await waitForFrame(evaluate, true);
  await quit(evaluate);

  evaluate = await openWindow(false);
  assert.equal(await waitForFrame(evaluate, true), window);
  await shell(evaluate, "window", "maximize", "");
  await waitForFrame(evaluate, false);
  assert.deepEqual(await evaluate(bounds), restored);
  await quit(evaluate);
  console.log("Installed Crest restored the maximized browser window and its unmaximized bounds.");
} finally {
  socket?.close();
  if (browser?.pid && browser.exitCode === null) {
    const stop = spawn("taskkill", ["/T", "/F", "/PID", String(browser.pid)], { stdio: "inherit" });
    await new Promise(resolve => stop.once("exit", resolve));
  }
  await rm(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
}
