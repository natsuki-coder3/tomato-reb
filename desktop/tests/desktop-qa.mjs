// Run against a freshly built Windows executable; uses the real WebView and native player.
import { spawn, execFile } from "node:child_process";
import { mkdir, writeFile } from "node:fs/promises";
import { promisify } from "node:util";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const executable = path.resolve(
  root,
  "src-tauri/target/release/yumeplayer-desktop.exe",
);
const playerOnly = process.argv.includes("--player-only");
const executableIndex = process.argv.indexOf("--executable");
const executableOverride = executableIndex >= 0 ? process.argv[executableIndex + 1] : process.env.YUMEPLAYER_QA_EXECUTABLE;
let qaFolder = playerOnly ? "qa-player" : "qa";
if (executableOverride) {
  qaFolder = path.basename(executableOverride).toLowerCase() === "yumeplayer.exe"
    ? "qa-portable" : "qa-installed";
}
const output = path.resolve(root, "artifacts", qaFolder);
await mkdir(output, { recursive: true });
const port = 9400 + Math.floor(Math.random() * 500);
const child = spawn(executableOverride || executable, [], {
  env: {
    ...process.env,
    WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS: `--remote-debugging-port=${port}`,
    WEBVIEW2_USER_DATA_FOLDER: path.join(output, `profile-${Date.now()}`),
    YUMEPLAYER_DEMO_LOG: path.join(output, "mpv-demo.log"),
  },
  stdio: "ignore",
});
const checks = [];
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
async function until(fn, label, timeout = 45000) {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    try {
      const value = await fn();
      if (value) return value;
    } catch {}
    await wait(300);
  }
  throw Error(label + " timed out");
}
let socket;
try {
  const target = await until(async () => {
    const pages = await (
      await fetch(`http://127.0.0.1:${port}/json/list`)
    ).json();
    return pages.find((p) => p.type === "page" && p.webSocketDebuggerUrl);
  }, "WebView startup");
  socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    socket.onopen = resolve;
    socket.onerror = reject;
  });
  let id = 0;
  const outstanding = new Map();
  socket.onmessage = (event) => {
    const message = JSON.parse(event.data);
    const pending = outstanding.get(message.id);
    if (pending) {
      outstanding.delete(message.id);
      if (message.error) pending.reject(Error(message.error.message));
      else pending.resolve(message.result);
    }
  };
  function send(method, params = {}) {
    return new Promise((resolve, reject) => {
      const request = ++id;
      outstanding.set(request, { resolve, reject });
      socket.send(JSON.stringify({ id: request, method, params }));
    });
  }
  async function evaluate(expression) {
    const result = await send("Runtime.evaluate", {
      expression,
      awaitPromise: true,
      returnByValue: true,
    });
    if (result.exceptionDetails) throw Error(result.exceptionDetails.text);
    return result.result.value;
  }
  const click = (selector) =>
    evaluate(`document.querySelector(${JSON.stringify(selector)})?.click()`);
  const present = (selector) =>
    evaluate(`!!document.querySelector(${JSON.stringify(selector)})`);
  const text = (selector) =>
    evaluate(
      `document.querySelector(${JSON.stringify(selector)})?.textContent`,
    );
  const playerStatus = () => evaluate('window.__TAURI_INTERNALS__.invoke("player_status")');
  const setControl = (selector, value) => evaluate(`(() => { const target = document.querySelector(${JSON.stringify(selector)}); target.value = ${JSON.stringify(String(value))}; target.dispatchEvent(new Event("change", { bubbles: true })); })()`);
  const mpvProcessCount = async () => {
    const { stdout } = await promisify(execFile)("powershell.exe", [
      "-NoProfile", "-Command",
      `@(Get-CimInstance Win32_Process -Filter "ParentProcessId = ${child.pid} AND Name = 'mpv.exe'" -ErrorAction Stop).Count`,
    ], { timeout: 30000 });
    if (!/^\d+$/.test(stdout.trim())) throw Error(`Invalid process count: ${stdout.trim()}`);
    return Number(stdout.trim());
  };
  const screenshot = async (name) => {
    const shot = await send("Page.captureScreenshot", { format: "png" });
    await writeFile(
      path.join(output, `${name}.png`),
      Buffer.from(shot.data, "base64"),
    );
  };
  const nativeScreenshot = async (name, title) => {
    try {
      await promisify(execFile)("powershell.exe", [
        "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
        path.join(root, "tests", "capture-window.ps1"),
        "-ProcessId", String(child.pid), "-Title", title,
        "-OutputPath", path.join(output, `${name}.png`),
      ], { timeout: 45000 });
    } catch (error) {
      throw Error(`Native capture failed (${error.code ?? error.signal ?? "unknown"}): ${error.stderr || error.stdout || error.message}`);
    }
  };
  async function check(name, callback) {
    try {
      const result = await callback();
      checks.push({ name, status: "passed", result });
      console.log("PASS", name, result ?? "");
    } catch (error) {
      const detail = await text("#player-notice").catch(() => null);
      const toast = await text("#toast").catch(() => null);
      checks.push({ name, status: "failed", reason: error.message, detail, toast });
      console.log("FAIL", name, error.message, detail ?? "", toast ?? "");
      await screenshot(`failure-${checks.length}`).catch(() => {});
    }
  }
  await until(() => present("#view"), "UI startup");
  await check("Window fits display work area", async () => {
    const dimensions = await evaluate('({ width: window.outerWidth, height: window.outerHeight, availableWidth: screen.availWidth, availableHeight: screen.availHeight })');
    if (dimensions.width > dimensions.availableWidth + 16 || dimensions.height > dimensions.availableHeight + 16) {
      throw Error(`Window exceeds available display area: ${JSON.stringify(dimensions)}`);
    }
    return dimensions;
  });
  if (!playerOnly) {
  await check("Home real catalogue", async () => {
    await until(() => present(".hero,.rail .card"), "Home");
    await until(() => evaluate('Array.from(document.querySelectorAll(".poster img")).some(i=>i.complete && i.naturalWidth>0)'), "Home images", 20000);
    await wait(1000);
    await screenshot("home");
    return await evaluate('document.querySelectorAll(".card").length');
  });
  await check("Search and catalog", async () => {
    await click('[data-nav="catalog"]');
    await until(() => present(".grid .card"), "Catalog");
    await screenshot("catalog");
    await click('[data-nav="search"]');
    await until(() => present("#query"), "Search field");
    await evaluate(
      `(()=>{const input=document.querySelector('#query');input.value='tqq';input.dispatchEvent(new Event('input',{bubbles:true}))})()`,
    );
    await until(
      async () => (await text(".grid"))?.includes("Quintessential"),
      "TQQ search",
    );
    await screenshot("search");
  });
  await check("Details, seasons and favorite", async () => {
    await click(".grid .card-click");
    await until(() => present(".episode-grid .episode"), "Details");
    await screenshot("detail");
    const seasons = await evaluate(
      'document.querySelector("#season").options.length',
    );
    await click('[data-action="favorite"]');
    await click('[data-nav="favorites"]');
    await until(() => present(".grid .card"), "Favorite saved");
    return { seasons };
  });
  await check("History page", async () => {
    await click('[data-nav="watching"]');
    await until(() => present(".page-heading h1"), "History");
    return await text(".page-heading h1");
  });
  }
  await check("Preferences persist in UI", async () => {
    await click('[data-nav="settings"]');
    await until(() => present('[data-setting="fullscreen"]'), "Settings");
    await evaluate(
      `(()=>{const el=document.querySelector('[data-setting="fullscreen"]');el.checked=false;el.dispatchEvent(new Event('change'))})()`,
    );
    await click('[data-nav="home"]');
    await click('[data-nav="settings"]');
    if (
      await evaluate(
        "document.querySelector('[data-setting=\"fullscreen\"]').checked",
      )
    )
      throw Error("Preference not saved");
    await screenshot("settings");
  });
  await check("Native HLS playback and controls", async () => {
    await click('[data-action="demo"]');
    await until(() => present("#player-notice"), "Player view", 10000);
    await wait(3000);
    console.log("Player notice", await text("#player-notice"), "Toast", await text("#toast"));
    await until(
      async () => {
        const elapsed = await text("#elapsed");
        return elapsed && elapsed !== "0:00";
      },
      "Native playback",
      75000,
    );
    const before = await text("#elapsed");
    await click("#play-pause");
    await wait(1500);
    const paused = await evaluate(
      'document.querySelector("#play-pause").title',
    );
    if (paused !== "Reproduzir") throw Error("Pause did not propagate");
    await click("#play-pause");
    await evaluate(
      `(()=>{const seek=document.querySelector('#seek');seek.value='20';seek.dispatchEvent(new Event('change'))})()`,
    );
    await until(async () => {
      const elapsed = await text("#elapsed");
      return elapsed && /0:2[0-9]/.test(elapsed);
    }, "Seek");
    const hardware = await text("#player-notice");
    await screenshot("player-controls");
    return { before, hardware };
  });
  await check("Native player window capture", async () => {
    await click("#play-pause");
    await until(() => evaluate('document.querySelector("#play-pause").title === "Reproduzir"'), "Pause for capture", 15000);
    try {
      await nativeScreenshot("native-player", "YumePlayer Desktop");
    } finally {
      await click("#play-pause");
    }
  });
  await check("Picture-in-Picture and fullscreen controls", async () => {
    await click('[data-action="pip"]');
    await until(
      async () => (await text("#player-notice"))?.includes("flutuante"),
      "PiP",
    );
    await wait(700);
    await nativeScreenshot("native-pip", "YumePlayer");
    await click('[data-action="pip"]');
    await click('[data-action="fullscreen"]');
    await until(() => evaluate('window.__TAURI_INTERNALS__.invoke("plugin:window|is_fullscreen", { label: "main" })'), "Enter fullscreen");
    await click('[data-action="fullscreen"]');
    await until(async () => !(await evaluate('window.__TAURI_INTERNALS__.invoke("plugin:window|is_fullscreen", { label: "main" })')), "Exit fullscreen");
  });
  await check("HLS quality switch preserves position; volume, speed and subtitles", async () => {
    await until(() => evaluate('!document.querySelector("#edition-track").hidden'), "HLS variants");
    const initial = await playerStatus();
    const alternative = initial.editions.find((edition) => edition.id !== initial.current_edition && edition.title.includes("480x270"));
    if (!alternative) throw Error("Expected a lower-bitrate HLS variant");
    await setControl("#edition-track", alternative.id);
    const switched = await until(async () => {
      const status = await playerStatus();
      return status.current_edition === alternative.id && status.position >= initial.position - 2 && status.position > 0 && status;
    }, "Quality switch at saved position", 75000);
    await setControl("#volume", 37);
    await setControl("#speed", 1.25);
    await until(async () => {
      const status = await playerStatus();
      return Math.abs(status.volume - 37) < 1 && Math.abs(status.speed - 1.25) < 0.01;
    }, "Volume and speed");
    const subtitle = switched.tracks.find((track) => track.type === "sub");
    if (!subtitle || !switched.tracks.some((track) => track.type === "audio" && track.selected)) throw Error("Expected audio and subtitle tracks");
    await setControl("#subtitle-track", 0);
    await until(async () => !(await playerStatus()).tracks.some((track) => track.type === "sub" && track.selected), "Disable subtitles");
    await setControl("#subtitle-track", subtitle.id);
    await until(async () => (await playerStatus()).tracks.some((track) => track.id === subtitle.id && track.type === "sub" && track.selected), "Enable subtitles");
    await setControl("#volume", 85);
    await setControl("#speed", 1);
    return { from: initial.position, to: switched.position, edition: alternative.id, hardware: switched.hwdec };
  });
  await check("DLNA discovery screen", async () => {
    await click('[data-action="cast"]');
    await until(async () => {
      const message = await text("#devices");
      return message && !message.includes("Procurando");
    }, "SSDP discovery");
    await screenshot("cast");
    await click('[data-action="modal-close"]');
  });
  await check("Close player", async () => {
    await click('.player-title [data-action="back"]');
    await until(() => present('[data-action="demo"]'), "Exit playback");
    if (await mpvProcessCount() !== 0) throw Error("mpv still running after playback closed");
  });
  await check("Rapid close and reopen", async () => {
    await click('[data-action="demo"]');
    await until(() => present("#video-surface"), "First player open");
    await click('.player-title [data-action="back"]');
    await until(() => present('[data-action="demo"]'), "Close during loading");
    await click('[data-action="demo"]');
    await until(async () => (await text("#elapsed")) && (await text("#elapsed")) !== "0:00", "Reopened video", 75000);
    const processes = await mpvProcessCount();
    if (processes !== 1) throw Error(`Expected one current mpv process, found ${processes}`);
    await click('.player-title [data-action="back"]');
    await until(() => present('[data-action="demo"]'), "Final close");
    if (await mpvProcessCount() !== 0) throw Error("mpv remained running after reopening");
  });
} catch (error) {
  checks.push({ name: "Launch", status: "failed", reason: String(error) });
} finally {
  socket?.close();
  child.kill();
  await writeFile(
    path.join(output, "results.json"),
    JSON.stringify(checks, null, 2),
  );
  if (checks.some((check) => check.status === "failed")) process.exitCode = 1;
}
