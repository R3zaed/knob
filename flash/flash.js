// Известная особенность Linux: если до страницы с портом работала программа на pyserial, порт остаётся в режиме, при котором
// Chrome сразу сообщает «The device has been lost». Лечится переподключением кабеля — это и советует eBefore.
//
// Первая прошивка контроллера Knob из браузера. Делает то же, что flash_knob.py. Ничего никуда не отправляет.
import { ESPLoader, Transport } from "./esptool-js-0.8.1.js";

const CHIP = "ESP32-S31", FLASH = 16 * 1024 * 1024, FLASH_NAME = "16MB", USB_VENDOR = 0x303a;
const IMAGE_OFFSET = 0x2000, TABLE_OFFSET = 0x8000, APP_OFFSET = 0x20000, COREDUMP = [0xa20000, 0x10000];
const APP_NAME = "knob_fw", CHUNK = 0x40000, BAUD = 460800;
const CHANNEL = new URLSearchParams(location.search).get("channel") === "stable" ? "stable" : "test";
const SITE = new URL("../v1/", location.href);

const TEXT = {
  ru: {
    title: "Прошивка Шайбы",
    intro: "Эта страница первый раз записывает прошивку на новую плату Guition JC3636F118. Дальше контроллер обновляется сам через приложение.",
    unsupported: "Этот браузер не умеет работать с USB. Откройте страницу на компьютере в Chrome или Edge.",
    step1: "Подключите контроллер к компьютеру кабелем с передачей данных.",
    step2: "Нажмите «Прошить» и выберите в списке «USB JTAG/serial debug unit».",
    step3: "Не отключайте кабель и не закрывайте страницу, пока не появится «Готово».",
    backup: "Сначала сохранить нынешнюю прошивку в файл. Это ещё 1–2 минуты, зато её можно будет вернуть.",
    flip: "Не шьётся или контроллера нет в списке? Выньте кабель из контроллера, переверните штекер другой стороной и вставьте снова.",
    flash: "Прошить", force: "Всё равно прошить",
    restoreTitle: "Вернуть сохранённую прошивку",
    restoreText: "Выберите файл knob-backup-….bin, который эта страница сохранила раньше. Память контроллера будет переписана целиком.",
    restore: "Вернуть", logTitle: "Подробный журнал", repo: "Описание проекта и инструкция",
    download: "Скачиваю прошивку…", connect: "Подключаюсь к контроллеру…", check: "Проверяю контроллер…",
    reading: (p) => `Сохраняю нынешнюю прошивку: ${p} %`, writing: (v, p) => `Записываю прошивку ${v}: ${p} %. Не отключайте кабель.`,
    restoring: (p) => `Возвращаю прошивку: ${p} %. Не отключайте кабель.`,
    prepare: "Готовлю запись, подождите…", starting: "Прошивка записана и проверена. Жду запуска…",
    saved: (n) => `Копия сохранена: ${n}. Скачать ещё раз`,
    done: (v) => `Готово: контроллер запустился с прошивкой ${v}.\nТеперь выберите его в приложении на головном устройстве.`,
    doneNoLog: (v) => `Прошивка ${v} записана и проверена, но увидеть запуск не удалось.\nОтключите контроллер и подключите снова: на экране должно появиться «Подключение…».`,
    restored: "Готово: сохранённая прошивка возвращена.",
    installed: "На этом контроллере прошивка Knob уже есть, обычно она обновляется через приложение.\nЕсли прошлая запись прервалась или экран не включается, запишите её ещё раз.",
    eChip: (c) => `Это другое устройство: ${c}. Нужна плата Guition JC3636F118 с чипом ${CHIP}. Ничего не записано.`,
    eFlash: (s) => `Память контроллера ${s}, а нужно ${FLASH_NAME}: это другое устройство. Ничего не записано.`,
    eDownload: "Не удалось скачать прошивку. Проверьте интернет и попробуйте ещё раз. Контроллер не тронут.",
    eImage: "Скачанный файл повреждён. Обновите страницу и попробуйте ещё раз. Контроллер не тронут.",
    eFile: "Нужен файл копии размером ровно 16 МБ. Ничего не записано.",
    eBusy: "Порт занят. Закройте другие программы и вкладки, которые работают с контроллером, и попробуйте ещё раз.",
    eBefore: "Связь с контроллером не удалась, прошивка не менялась. Выньте кабель из контроллера, переверните штекер другой стороной, вставьте и повторите.",
    ePick: "Контроллер не выбран. Если его нет в списке, выньте кабель из контроллера, переверните штекер другой стороной и вставьте снова.",
    eDuring: "Запись прервалась, и контроллер сейчас может не включаться. Это поправимо: подключите кабель снова, нажмите «Прошить» и дождитесь конца.",
    eDuringRestore: "Запись прервалась, и контроллер сейчас может не включаться. Это поправимо: подключите кабель снова и повторите возврат.",
  },
  en: {
    title: "Flash the Knob",
    intro: "This page writes the firmware to a new Guition JC3636F118 board for the first time. After that the controller updates itself through the app.",
    unsupported: "This browser cannot work with USB devices. Open the page in Chrome or Edge on a computer.",
    step1: "Connect the controller to the computer with a data cable.",
    step2: "Press “Flash” and choose “USB JTAG/serial debug unit” in the list.",
    step3: "Do not unplug the cable or close the page until you see “Done”.",
    backup: "Save the current firmware to a file first. It takes 1–2 more minutes, but you will be able to put it back.",
    flip: "It does not flash, or the controller is not in the list? Unplug the cable from the controller, turn the plug over and plug it in again.",
    flash: "Flash", force: "Flash anyway",
    restoreTitle: "Put a saved firmware back",
    restoreText: "Choose the knob-backup-….bin file that this page saved earlier. The whole controller memory will be overwritten.",
    restore: "Restore", logTitle: "Detailed log", repo: "Project description and guide",
    download: "Downloading the firmware…", connect: "Connecting to the controller…", check: "Checking the controller…",
    reading: (p) => `Saving the current firmware: ${p}%`, writing: (v, p) => `Writing firmware ${v}: ${p}%. Do not unplug the cable.`,
    restoring: (p) => `Restoring the firmware: ${p}%. Do not unplug the cable.`,
    prepare: "Preparing to write, please wait…", starting: "The firmware is written and verified. Waiting for it to start…",
    saved: (n) => `Backup saved: ${n}. Download again`,
    done: (v) => `Done: the controller is running firmware ${v}.\nNow select it in the app on the head unit.`,
    doneNoLog: (v) => `Firmware ${v} is written and verified, but its start was not seen.\nUnplug the controller and plug it in again: the screen should say “Подключение…” (Connecting).`,
    restored: "Done: the saved firmware is back.",
    installed: "This controller already has the Knob firmware, which normally updates through the app.\nIf the last write was interrupted or the screen stays dark, write it again.",
    eChip: (c) => `This is a different device: ${c}. You need a Guition JC3636F118 board with the ${CHIP} chip. Nothing was written.`,
    eFlash: (s) => `The controller has ${s} of memory instead of ${FLASH_NAME}: it is a different device. Nothing was written.`,
    eDownload: "The firmware could not be downloaded. Check the internet connection and try again. The controller was not touched.",
    eImage: "The downloaded file is damaged. Reload the page and try again. The controller was not touched.",
    eFile: "A backup file of exactly 16 MB is required. Nothing was written.",
    eBusy: "The port is busy. Close other programs and tabs that use the controller and try again.",
    eBefore: "The connection to the controller failed, the firmware was not changed. Unplug the cable from the controller, turn the plug over, plug it in and retry.",
    ePick: "No controller was selected. If it is not in the list, unplug the cable from the controller, turn the plug over and plug it in again.",
    eDuring: "Writing was interrupted and the controller may not start now. This can be fixed: plug the cable in again, press “Flash” and wait until it finishes.",
    eDuringRestore: "Writing was interrupted and the controller may not start now. This can be fixed: plug the cable in again and repeat the restore.",
  },
};

const $ = (id) => document.getElementById(id);
let lang = (navigator.language || "").startsWith("ru") ? "ru" : "en";
let status = null;                       // [вид, ключ, …аргументы] — чтобы перевести при смене языка
let savedName = null, busy = false;

class Stop extends Error {               // понятный отказ: ключ текста и его аргументы
  constructor(key, ...args) { super(key); this.key = key; this.args = args; }
}

function text(key, ...args) {
  const t = TEXT[lang][key];
  return typeof t === "function" ? t(...args) : t;
}
function render() {
  document.documentElement.lang = lang;
  document.querySelectorAll("[data-t]").forEach((e) => { e.textContent = text(e.dataset.t); });
  document.querySelectorAll("[data-lang]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.lang === lang)));
  if (status) { $("status").className = `note ${status[0]}`; $("status").textContent = text(...status.slice(1)); }
  if (savedName) $("savedLink").textContent = text("saved", savedName);
}
function show(kind, ...t) { $("work").hidden = false; status = [kind, ...t]; render(); }
function progress(done, total) {
  const p = Math.floor((100 * done) / total);
  $("bar").value = p;
  return p;
}
function log(line) {
  // Адрес Bluetooth платы в журнал не пишем: его могут приложить к отзыву.
  $("log").textContent += line.replace(/([0-9a-f]{2}:){5}[0-9a-f]{2}/gi, "XX:XX:XX:XX:XX:XX") + "\n";
}
const terminal = { clean() {}, writeLine: log, write: log };

const ascii = (bytes) => new TextDecoder("latin1").decode(bytes);
const cstr = (bytes) => ascii(bytes).split("\0")[0];
const appName = (app) => cstr(app.subarray(80, 112));
const appVersion = (app) => cstr(app.subarray(48, 80));

async function download() {
  show("", "download");
  let full, data;
  try {
    const get = async (path) => {
      const r = await fetch(new URL(path, SITE), { cache: "no-cache" });
      if (!r.ok) throw new Error(`${path}: ${r.status}`);
      return r;
    };
    const envelope = await (await get(`${CHANNEL}/manifest`)).json();
    full = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(envelope.payload), (c) => c.charCodeAt(0)))).fw.full;
    data = new Uint8Array(await (await get(`files/${full.file}`)).arrayBuffer());
  } catch (e) {
    log(String(e));
    throw new Stop("eDownload");
  }
  const sum = [...new Uint8Array(await crypto.subtle.digest("SHA-256", data))].map((b) => b.toString(16).padStart(2, "0")).join("");
  const app = data.subarray(APP_OFFSET - IMAGE_OFFSET);
  if (sum !== full.sha256 || data[0] !== 0xe9 || appName(app) !== APP_NAME) throw new Stop("eImage");
  return { data, version: appVersion(app) };
}

async function open(port) {
  show("", "connect");
  const transport = new Transport(port, false);
  const loader = new ESPLoader({ transport, baudrate: BAUD, terminal });
  try {
    await loader.main();
    show("", "check");
    if (loader.chip.CHIP_NAME !== CHIP) throw new Stop("eChip", loader.chip.CHIP_NAME);
    const size = await loader.detectFlashSize();
    if (size !== FLASH_NAME) throw new Stop("eFlash", size || "?");
  } catch (e) {
    await close(loader);
    throw e;
  }
  return loader;
}
const within = (ms, promise) => Promise.race([promise, new Promise((_, bad) => setTimeout(() => bad(new Error("timeout")), ms))]);

async function close(loader) {
  try { await within(5000, loader.after("hard_reset", false)); } catch (e) { log(String(e)); }
  try { await within(5000, loader.transport.disconnect()); } catch (e) { log(String(e)); }
}

/** Длинная работа с памятью: кабель выдернули — ошибка сразу, а не когда библиотека перестанет ждать ответа. */
async function untilLost(loader, work) {
  const lost = new Promise((_, bad) => loader.transport.setDeviceLostCallback(() => bad(new Error("device lost"))));
  try {
    return await Promise.race([work, lost]);
  } finally {
    loader.transport.setDeviceLostCallback(null);
  }
}

async function hasKnob(loader) {
  const table = ascii(await loader.readFlash(TABLE_OFFSET, 0xc00));
  return table.includes("ota_0") && table.includes("ota_1") && appName(await loader.readFlash(APP_OFFSET, 0x1000)) === APP_NAME;
}

async function backup(loader) {
  const all = new Uint8Array(FLASH);
  for (let at = 0; at < FLASH; at += CHUNK) {
    show("", "reading", progress(at, FLASH));
    all.set(await untilLost(loader, loader.readFlash(at, CHUNK)), at);
  }
  const d = new Date(), two = (n) => String(n).padStart(2, "0");
  savedName = `knob-backup-${d.getFullYear()}${two(d.getMonth() + 1)}${two(d.getDate())}-${two(d.getHours())}${two(d.getMinutes())}.bin`;
  const a = $("savedLink");
  if (a.href) URL.revokeObjectURL(a.href);
  a.href = URL.createObjectURL(new Blob([all], { type: "application/octet-stream" }));
  a.download = savedName;
  $("saved").hidden = false;
  render();
  a.click();
}

async function write(loader, data, address, label) {
  $("bar").removeAttribute("value");
  show("", "prepare");
  await new Promise((r) => setTimeout(r, 50));      // сжатие занимает страницу на секунду — дать ей показать текст
  await untilLost(loader, loader.writeFlash({
    fileArray: [{ data, address }], flashMode: "keep", flashFreq: "keep", flashSize: "keep", eraseAll: false, compress: true,
    reportProgress: (_, done, total) => show("", ...label, progress(done, total)),
  }));
}

/** Версия из журнала запуска; null — не увидели. Порт на время перезагрузки может пропасть. */
async function runningVersion(port, ms = 15000) {
  const end = Date.now() + ms;
  let seen = "";
  while (Date.now() < end) {
    const now = (await navigator.serial.getPorts()).find((p) => p.getInfo().usbVendorId === USB_VENDOR) || port;
    try {
      await now.open({ baudRate: 115200 });
      const reader = now.readable.getReader();
      const timer = setTimeout(() => reader.cancel().catch(() => {}), Math.max(0, end - Date.now()));
      try {
        for (;;) {
          const { value, done } = await reader.read();
          if (done) break;
          seen += ascii(value);
          const m = seen.match(/ota: ready: firmware (\S+)/);
          if (m && seen.slice(m.index).includes("started")) return m[1];
        }
      } finally {
        clearTimeout(timer);
        await reader.cancel().catch(() => {});
        reader.releaseLock();
      }
    } catch (e) {
      log(String(e));
    } finally {
      await now.close().catch(() => {});
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  return null;
}

async function run(job, brokenKey) {
  if (busy) return;
  let port;
  try {
    port = await navigator.serial.requestPort({ filters: [{ usbVendorId: USB_VENDOR }] });
  } catch (e) {
    log(String(e));
    $("bar").value = 0;
    return show("bad", "ePick");         // список закрыли, ничего не выбрав
  }
  busy = true;
  const state = { writing: false };
  const controls = [$("flash"), $("force"), $("restore"), $("backup"), $("file")];
  controls.forEach((c) => { c.disabled = true; });
  $("again").hidden = true;
  $("log").textContent = "";
  $("bar").value = 0;
  try {
    await job(port, state);
  } catch (e) {
    log(String((e && e.stack) || e));
    if (e instanceof Stop) show("bad", e.key, ...e.args);
    else if (state.writing) show("bad", brokenKey);
    else show("bad", e && e.name === "InvalidStateError" || /Failed to open/i.test(String(e)) ? "eBusy" : "eBefore");
  } finally {
    busy = false;
    controls.forEach((c) => { c.disabled = false; });
  }
}

const flashJob = (force) => async (port, state) => {
  const image = await download();
  const loader = await open(port);
  try {
    if (!force && await hasKnob(loader)) {
      show("", "installed");
      $("again").hidden = false;
      return;
    }
    if ($("backup").checked) await backup(loader);
    state.writing = true;
    // Старый отчёт о сбое от заводской прошивки: стираем, то есть заполняем 0xFF.
    await write(loader, new Uint8Array(COREDUMP[1]).fill(0xff), COREDUMP[0], ["prepare"]);
    await write(loader, image.data, IMAGE_OFFSET, ["writing", image.version]);
    state.writing = false;
  } finally {
    await close(loader);
  }
  show("", "starting");
  const got = await runningVersion(port);
  $("bar").value = 100;
  show("ok", got === image.version ? "done" : "doneNoLog", image.version);
};

const restoreJob = async (port, state) => {
  const file = $("file").files[0];
  if (!file || file.size !== FLASH) throw new Stop("eFile");
  const data = new Uint8Array(await file.arrayBuffer());
  const loader = await open(port);
  try {
    state.writing = true;
    await write(loader, data, 0, ["restoring"]);
    state.writing = false;
  } finally {
    await close(loader);
  }
  $("bar").value = 100;
  show("ok", "restored");
};

document.querySelectorAll("[data-lang]").forEach((b) => b.addEventListener("click", () => { lang = b.dataset.lang; render(); }));
$("flash").addEventListener("click", () => run(flashJob(false), "eDuring"));
$("force").addEventListener("click", () => run(flashJob(true), "eDuring"));
$("restore").addEventListener("click", () => run(restoreJob, "eDuringRestore"));
addEventListener("beforeunload", (e) => { if (busy) e.preventDefault(); });
if (!("serial" in navigator)) {
  $("unsupported").hidden = false;
  ["flash", "restore"].forEach((id) => { $(id).disabled = true; });
}
render();
