<img src="images/knob-icon.png" width="160" alt="Шайба">

# Шайба \ Knob

[Русский](#русский) · [English](#english)

<p>
<img src="images/knob-track.png" width="200" alt="Track">
<img src="images/knob-volume.png" width="200" alt="Volume">
<img src="images/knob-menu.png" width="200" alt="Menu">
</p>

## Русский

Шайба — контроллер для мультимедиа автомобиля: громкость, треки, обложка и выбор источника. Здесь лежат готовые сборки
приложения для головного устройства и прошивки контроллера. Исходный код не публикуется.

**[Как пользоваться: обзор с картинками](GUIDE.md)**

### Состояние

Идёт тестирование. Приложение и контроллер обновляются сами: новая версия появляется здесь, и устройства её забирают.

### Установка

**Контроллер.** Нужна плата Guition JC3636F118 (ESP32-S31). На новой стоит заводская прошивка, поэтому первый раз её
меняют по USB с компьютера:

1. Подключите плату кабелем с передачей данных.
2. Откройте **[страницу прошивки](https://r3zaed.github.io/knob/flash/)** в Chrome или Edge.
3. Нажмите «Прошить» и дождитесь надписи «Готово».

Страница сначала сохранит нынешнюю прошивку в файл, там же её можно вернуть.

Не шьётся или контроллера нет в списке? Переверните штекер USB на стороне контроллера.

Если нет доступа к порту в Linux, выполните `sudo usermod -aG dialout $USER` и войдите в систему заново.

<details>
<summary>Другой способ: скрипт на Python</summary>

Нужен [Python](https://www.python.org/downloads/) 3.10 или новее и одна библиотека, `esptool`. Скачайте
[flash_knob.py](flash_knob.py) и выполните в папке с ним:

Windows и macOS:

```
python -m pip install "esptool>=5.6"
python flash_knob.py
```

Linux:

```
python3 -m venv knob-venv
knob-venv/bin/pip install "esptool>=5.6"
knob-venv/bin/python flash_knob.py
```

Скрипт тоже сначала сохранит нынешнюю прошивку в файл. Вернуть её: `python flash_knob.py restore ФАЙЛ.bin`.

</details>

**Приложение.** Скачайте APK из папки [v1/files](v1/files) и поставьте его на головное устройство через adb:

```
adb install -r knob-companion-….apk
adb shell pm grant dev.knob.companion android.permission.ACCESS_COARSE_LOCATION
adb shell cmd notification allow_listener dev.knob.companion/dev.knob.companion.media.MediaSourceMonitor
```

После такой установки на GWM громкость на контроллере только показывается, а обновление приложения нужно подтверждать на экране.

**GWM с регулировкой громкости.** Есть [отдельный способ установки](GWM.md): ручка меняет громкость, приложение обновляется само. Он
записывает приложение в системный раздел магнитолы и подходит только для GWM на Android 9. Сначала прочитайте там про риск.

### Сообщить о проблеме

В приложении нажмите «Сообщить о проблеме» и наведите камеру телефона на код: откроется
[форма](../../issues/new?template=report.yml), где версии уже заполнены. Отзывы видны всем, поэтому не пишите в них
VIN, номера телефонов и адреса.

### Что отправляет приложение

Приложение скачивает отсюда обновления. Отчётов и сведений о вас или машине оно на этот сайт не отправляет.

### Лицензии

Состав сторонних компонентов — в [THIRD_PARTY.md](THIRD_PARTY.md).

## English

A round controller for in-car media: volume, tracks, cover art and source selection. This repository holds ready-made
builds of the head unit app and the controller firmware. The source code is not published.

**[How to use it: a guide with pictures](GUIDE.en.md)**

### Status

Testing is in progress. The app and the controller update themselves: a new version appears here and the devices pick it up.

### Installation

**Controller.** You need a Guition JC3636F118 board (ESP32-S31). A new board runs the factory firmware, so the first time it
is replaced over USB from a computer:

1. Connect the board with a data cable.
2. Open the **[flashing page](https://r3zaed.github.io/knob/flash/)** in Chrome or Edge.
3. Press “Flash” (“Прошить”) and wait for “Done” (“Готово”).

The page saves the current firmware to a file first, and can put it back later.

It does not flash, or the controller is not in the list? Turn the USB plug over on the controller side.

If Linux denies access to the port, run `sudo usermod -aG dialout $USER` and log in again.

<details>
<summary>Another way: a Python script</summary>

You need [Python](https://www.python.org/downloads/) 3.10 or newer and one library, `esptool`. Download
[flash_knob.py](flash_knob.py) and run this in the folder with it:

Windows and macOS:

```
python -m pip install "esptool>=5.6"
python flash_knob.py
```

Linux:

```
python3 -m venv knob-venv
knob-venv/bin/pip install "esptool>=5.6"
knob-venv/bin/python flash_knob.py
```

The script also saves the current firmware to a file first. To put it back: `python flash_knob.py restore FILE.bin`.

</details>

**App.** Download the APK from [v1/files](v1/files) and install it on the head unit with adb:

```
adb install -r knob-companion-….apk
adb shell pm grant dev.knob.companion android.permission.ACCESS_COARSE_LOCATION
adb shell cmd notification allow_listener dev.knob.companion/dev.knob.companion.media.MediaSourceMonitor
```

Installed this way on GWM, the volume is only displayed on the controller, and app updates have to be confirmed on the screen.

**GWM with volume control.** There is [another way to install](GWM.en.md): the ring changes the volume and the app updates itself. It writes
the app to the system partition of the head unit and is only for GWM with Android 9. Read about the risk there first.

### Report a problem

In the app, tap “Сообщить о проблеме” (Report a problem) and point your phone camera at the code. It opens a
[form](../../issues/new?template=report.yml) with the versions already filled in. Reports are public, so please do not
include VINs, phone numbers or addresses.

### What the app sends

The app downloads updates from here. It sends no reports and no information about you or your car to this site.

### Licenses

Third-party components are listed in [THIRD_PARTY.md](THIRD_PARTY.md).
