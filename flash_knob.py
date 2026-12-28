#!/usr/bin/env python3
"""Первая прошивка контроллера Knob по USB / First flashing of the Knob controller over USB.

Нужны Python 3.10+ и esptool / Requires Python 3.10+ and esptool:
    python -m pip install "esptool>=5.6"

    python flash_knob.py                    прошить / flash
    python flash_knob.py restore ФАЙЛ.bin   вернуть сохранённую прошивку / write a saved backup back

Подходит только плата Guition JC3636F118 (ESP32-S31, 16 МБ). Перед записью вся память сохраняется в файл.
Only for the Guition JC3636F118 board (ESP32-S31, 16 MB). The whole flash is saved to a file first.
Дальше контроллер обновляется сам через приложение / Afterwards the controller updates itself through the app.
"""
import argparse, atexit, base64, hashlib, json, os, subprocess, sys, tempfile, time, urllib.request
from pathlib import Path

SITE = "https://r3zaed.github.io/knob"
CHIP, FLASH = "esp32s31", 16 * 1024 * 1024
IMAGE_OFFSET, TABLE_OFFSET = 0x2000, 0x8000
COREDUMP = (0xA20000, 0x10000)
APP_NAME = b"knob_fw"


def say(ru, en):
    print(f"{ru}\n  {en}", flush=True)


def stop(ru, en):
    sys.exit(f"ОШИБКА: {ru}\n  ERROR: {en}")


def find_port():
    from serial.tools import list_ports
    ports = [p.device for p in list_ports.comports() if p.vid == 0x303A]
    if len(ports) != 1:
        stop(f"найдено контроллеров: {len(ports)}. Подключите один кабелем с передачей данных или укажите --port. "
             "Если контроллер подключён, но не виден, переверните штекер USB на его стороне",
             f"controllers found: {len(ports)}. Connect exactly one with a data cable or pass --port. "
             "If it is connected but not found, turn the USB plug over on the controller side")
    return ports[0]


def release(port):
    """pyserial оставляет порту Linux режим «чтение не ждёт», и Chrome потом считает устройство потерянным: страница
    прошивки не работала бы до переподключения кабеля. Возвращаем обычный режим."""
    try:
        import termios
    except ImportError:
        return                              # Windows
    try:
        fd = os.open(port, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
        try:
            mode = termios.tcgetattr(fd)
            mode[6][termios.VMIN], mode[6][termios.VTIME] = 1, 0
            termios.tcsetattr(fd, termios.TCSANOW, mode)
        finally:
            os.close(fd)
    except (OSError, termios.error):
        pass                                # порт уже отключён


def esptool(port, *args, quiet=False):
    r = subprocess.run([sys.executable, "-m", "esptool", "--chip", CHIP, "--port", port, "--baud", "460800", *map(str, args)],
                       capture_output=quiet, text=True)
    if r.returncode:
        if quiet:
            print(r.stdout[-1500:], r.stderr[-500:])
        stop("esptool завершился с ошибкой, см. выше. Закройте программы, которые держат порт, и повторите",
             "esptool failed, see above. Close programs that use the port and try again")
    return r.stdout


def read(port, offset, size):
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / "x.bin"
        esptool(port, "read-flash", hex(offset), hex(size), f, quiet=True)
        return f.read_bytes()


def check_board(port):
    out = esptool(port, "flash-id", quiet=True)
    if "16MB" not in out:
        stop("у платы не 16 МБ памяти — это другое устройство", "the board does not have 16 MB of flash, it is a different device")


def installed(port):
    """Работающая прошивка Knob уже стоит? Одной разметки мало: после прерванной записи она есть, а прошивка не запускается."""
    table = read(port, TABLE_OFFSET, 0xC00)
    return b"ota_0" in table and b"ota_1" in table and running_version(port) is not None


def load_image(path, channel):
    if path:
        data = Path(path).read_bytes()
        name = Path(path).name
    else:
        say("Скачиваю прошивку…", "Downloading the firmware…")
        try:
            env = json.load(urllib.request.urlopen(f"{SITE}/v1/{channel}/manifest", timeout=30))
            full = json.loads(base64.b64decode(env["payload"]))["fw"]["full"]
            name = full["file"]
            data = urllib.request.urlopen(f"{SITE}/v1/files/{name}", timeout=60).read()
        except (OSError, KeyError, ValueError) as e:
            stop(f"не удалось скачать прошивку: {e}", f"download failed: {e}")
        if hashlib.sha256(data).hexdigest() != full["sha256"]:
            stop("скачанный файл повреждён, повторите", "the downloaded file is damaged, try again")
    app = data[0x20000 - IMAGE_OFFSET:][:112]
    if data[:1] != b"\xE9" or app[80:80 + len(APP_NAME)] != APP_NAME:
        stop(f"{name} — не полный образ Knob", f"{name} is not a full Knob image")
    return data, app[48:80].split(b"\0")[0].decode()


def running_version(port, seconds=12):
    """Версия из журнала запуска; None — не дождались."""
    import serial
    end, buf = time.time() + seconds, b""
    while time.time() < end:
        try:
            with serial.Serial(port, 115200, timeout=0.5) as s:
                while time.time() < end:
                    buf += s.read(4096)
                    if b"ota: ready: firmware " in buf and b"started" in buf:
                        return buf.split(b"ota: ready: firmware ")[1].split()[0].decode()
        except (OSError, serial.SerialException):
            time.sleep(0.5)           # порт пропадает на время перезагрузки
    return None


def flash(a):
    image, version = load_image(a.image, a.channel)
    port = a.port or find_port()
    atexit.register(release, port)
    check_board(port)
    if installed(port) and not a.force:
        say("Прошивка Knob уже стоит, дальше контроллер обновляется через приложение. Всё равно записать: --force",
            "Knob firmware is already installed, it updates through the app. To write anyway: --force")
        return
    if a.no_backup:
        say("Копия памяти не сохраняется (--no-backup).", "No backup is made (--no-backup).")
    else:
        backup = Path(time.strftime("knob-backup-%Y%m%d-%H%M%S.bin"))
        say(f"Сохраняю нынешнюю прошивку в {backup}, это 1–2 минуты…", f"Saving the current flash to {backup}, 1–2 minutes…")
        esptool(port, "read-flash", 0, hex(FLASH), backup)
        if backup.stat().st_size != FLASH:
            stop("копия неполная, запись не начата", "the backup is incomplete, nothing was written")
    say(f"Записываю прошивку {version}. Не отключайте кабель.", f"Writing firmware {version}. Do not unplug the cable.")
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / "full.bin"
        f.write_bytes(image)
        esptool(port, "erase-region", *map(hex, COREDUMP), quiet=True)
        esptool(port, "write-flash", hex(IMAGE_OFFSET), f)
    got = running_version(port)
    if got == version:
        say(f"Готово: контроллер запустился с прошивкой {version}. Теперь выберите его в приложении на головном устройстве.",
            f"Done: the controller is running firmware {version}. Now select it in the app on the head unit.")
    else:
        stop(f"запись прошла, но запуск не подтверждён (в журнале: {got}). Отключите и подключите контроллер: на экране должно быть «Подключение»",
             f"written, but the start was not confirmed (log says: {got}). Reconnect the controller, the screen should say «Подключение» (Connecting)")


def restore(a):
    data = Path(a.file)
    if data.stat().st_size != FLASH:
        stop("нужен файл копии размером ровно 16 МБ", "a backup file of exactly 16 MB is required")
    port = a.port or find_port()
    atexit.register(release, port)
    check_board(port)
    say("Возвращаю сохранённую прошивку, это несколько минут. Не отключайте кабель.",
        "Writing the backup, this takes a few minutes. Do not unplug the cable.")
    esptool(port, "write-flash", "0x0", data)
    say("Готово.", "Done.")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--port", help="COM5, /dev/ttyACM0, /dev/cu.usbmodem…")
    sub = ap.add_subparsers(dest="cmd")
    for p in (ap, sub.add_parser("flash")):
        p.add_argument("--image", help="полный образ с диска вместо скачивания / local full image")
        p.add_argument("--channel", default="test", choices=("test", "stable"))
        p.add_argument("--no-backup", action="store_true", help="не сохранять копию / skip the backup")
        p.add_argument("--force", action="store_true", help="записать, даже если Knob уже стоит / write even if installed")
    sub.add_parser("restore").add_argument("file")
    a = ap.parse_args()
    try:
        import esptool as _, serial as _s  # noqa: F401
    except ImportError:
        stop('нет библиотеки esptool. Как её поставить, написано в README, раздел «Установка»',
             'the esptool library is missing. See “Installation” in the README')
    restore(a) if a.cmd == "restore" else flash(a)


if __name__ == "__main__":
    main()
