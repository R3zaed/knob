# Knob on GWM: volume control from the ring

[По-русски](GWM.md)

After the ordinary installation the ring only shows the volume on GWM: Android does not let the app change it. This installer puts the
app into the system partition of the head unit. The ring then controls the sound, and the app updates itself.

> **This is experimental.** It has been installed on two GWM cars so far. If the head unit absolutely has to work tomorrow, wait.

## Risk

- The installer gets root on the head unit and writes to its system partition. It adds only Knob and does not change other apps.
- If the head unit does not boot afterwards, this installer cannot bring it back: you will need a service centre. The warranty may be
  refused. You do this at your own risk.
- The app gets the right to change the volume and to update itself. It takes new versions from this repository and installs them without
  asking, only with the same signature.

If you do not agree with any of this, install the app [the ordinary way](https://github.com/R3zaed/knob#installation). Everything except
volume control will work.

## Will it work on your head unit

You need a GWM head unit with **Android 9** and the **GWM_V3 / r8a7795** platform. The installer checks this itself and stops on any other
device without writing anything. Step 2 does not change the head unit.

## What you need

- The controller with its firmware. Not flashed yet? Use the [flashing page](https://r3zaed.github.io/knob/flash/).
- A Linux laptop with `adb`. On Ubuntu and Debian: `sudo apt install adb`. Windows and macOS have not been tested.
- The laptop and the head unit on the same Wi-Fi network, and network debugging (ADB) enabled on the head unit. How to enable it depends on
  its firmware.
- The address of the head unit. It is shown in its Wi-Fi settings. The port is usually `5555`.
- About 15 minutes in a parked car with the ignition on. The head unit will restart.

Download [knob-gwm-install.zip](https://r3zaed.github.io/knob/gwm/knob-gwm-install.zip), unpack it and open a terminal in the
`knob-gwm-install` folder. Replace `192.168.0.50:5555` with your address in the commands below. The installer speaks Russian; the lines that
matter are explained here.

## 1. Connect

```bash
adb connect 192.168.0.50:5555
```

```bash
adb -s 192.168.0.50:5555 get-state
```

The answer must be `device`. If it is `unauthorized`, confirm debugging on the head unit screen.

## 2. Check the head unit

```bash
./install.sh status --device 192.168.0.50:5555
```

This command only reads. Before the installation it is normal to see warnings (`ВНИМАНИЕ`) that the package is not found or the rights are
not granted. If a line starts with `ОШИБКА:` (error), do not continue.

## 3. Install

```bash
./install.sh install --device 192.168.0.50:5555
```

The installer shows its plan and asks for confirmation: type `yes`. It then writes the app, restarts the head unit and checks the result.
This takes about two minutes. Do not turn off the ignition and do not close the terminal.

It worked if the output ends with:

```
[ок] флаг PRIVILEGED
[ок] android.car.permission.CAR_CONTROL_AUDIO_VOLUME: granted=true
[ок] android.permission.INSTALL_PACKAGES: granted=true
[ок] SELinux: Enforcing
[ок] приложение запущено и работает
== ГОТОВО: …
```

## 4. Grant access

So that the app can find the controller over Bluetooth:

```bash
adb -s 192.168.0.50:5555 shell pm grant dev.knob.companion android.permission.ACCESS_COARSE_LOCATION
```

So that it can see what is playing:

```bash
adb -s 192.168.0.50:5555 shell cmd notification allow_listener dev.knob.companion/dev.knob.companion.media.MediaSourceMonitor
```

Also turn on Bluetooth and location in the head unit settings: Android 9 cannot search for Bluetooth devices without location.

## 5. Try it

1. Set your usual volume: after a restart it is almost at zero.
2. Open Knob and choose the controller. “Подключено” (Connected) should appear.
3. Turn the ring. A blue arc and changing sound mean it works. An orange arc means the volume is only shown.
4. Set “Макс. громкость” (Max volume) in the controller settings, so it does not get too loud by accident.

Everything else is in the [guide with pictures](https://github.com/R3zaed/knob/blob/main/GUIDE.en.md).

## If something is wrong

| What you see | What to do |
|---|---|
| `магнитола … не отвечает` | Check Wi-Fi, the address and network debugging |
| `это не похоже на IVI GWM`, `не Android 9` | The head unit is not suitable, nothing was written |
| `включена проверка целостности`, `отказался работать от root`, `remount не удался` | This firmware does not allow it, nothing was written. Use the ordinary installation |
| `контрольная сумма … не совпала` | The file is damaged, download the archive again |
| `IVI не вернулся за 300 с` | Wait until the head unit has booted and repeat step 2 |
| `проверка прав не прошла` | Usually an old copy of Knob is in the way. Run the command below the table and repeat step 2 |
| `приложение установлено, но падает при запуске` | Report it to us and include the lines below this message. You can remove the app meanwhile, see below |
| The installation stopped halfway | Repeat step 3, it is safe |

Installing the new version over an old copy:

```bash
adb -s 192.168.0.50:5555 install -r knob-companion.apk
```

If Android says that the signature does not match, remove the old copy first: `adb -s 192.168.0.50:5555 uninstall dev.knob.companion`.

It did not help? [Write to us](https://github.com/R3zaed/knob/issues/new/choose): what you did and the last lines from the terminal.
Reports are public, so remove addresses, serial numbers and track names.

## Remove

```bash
./install.sh uninstall --device 192.168.0.50:5555
```

Type `yes`: the installer removes the app from the system partition and restarts the head unit. Removal has not been tested on a car yet.
Use the same laptop you installed from: it keeps a record of the original state.

A firmware update of the head unit may remove the app. In that case install it again.
