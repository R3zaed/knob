# How to use Knob

[Русская версия](GUIDE.md)

Knob is a round controller with a screen. It controls the music in your car over Bluetooth. The app on the head unit (HMI) sends
it the track name, cover art and volume. The interface is in Russian, so the labels are translated below.

- [In short](#in-short)
- [First connection](#first-connection)
- [Track screen](#track-screen)
- [Volume](#volume)
- [Source menu](#source-menu)
- [Radio](#radio)
- [Bluetooth from a phone](#bluetooth-from-a-phone)
- [Phone call](#phone-call)
- [Settings](#settings)
- [The app](#the-app)
- [Updates](#updates)
- [If something is wrong](#if-something-is-wrong)

## In short

| To do this | Do that |
|---|---|
| Change the volume | turn the ring |
| Pause or resume | tap the middle button on the screen |
| Next track | ⏭ button or swipe left |
| Previous track | ⏮ button or swipe right |
| Open the menu | swipe up or down |
| Close the menu | swipe up or down again |

The ring only turns, it does not press. Everything else is done by touching the screen.

## First connection

<img src="images/knob-connecting.png" width="220" alt="The controller is waiting for a connection">

Is the board new, without our firmware? Write it first on the [flashing page](https://r3zaed.github.io/knob/flash/).

1. Turn the controller on. The screen says “Подключение…” (Connecting).
2. Open the Knob app on the head unit and grant access under “Разрешения” (Permissions). Lines turn green when done.
3. In the “Найденные шайбы” (Controllers found) column, tap your controller.

<img src="images/app-devices.png" width="640" alt="The app has found the controller">

When the green “Подключено” (Connected) appears, you can leave the app: it keeps working in the background. Next time the
controller connects by itself.

<img src="images/app-link.png" width="640" alt="The controller is connected">

To choose another controller, tap “Сменить шайбу” (Change controller).

## Track screen

<img src="images/knob-track.png" width="260" alt="Track screen">

The source is at the top, the title and artist are below it, and the cover art is the background. Long titles scroll by themselves.

## Volume

<table>
<tr>
<th width="50%">Blue arc</th>
<th width="50%">Orange arc</th>
</tr>
<tr>
<td align="center"><img src="images/knob-volume.png" width="240" alt="The ring changes the volume"></td>
<td align="center"><img src="images/knob-volume-readonly.png" width="240" alt="The volume is only displayed"></td>
</tr>
<tr>
<td valign="top">The ring changes the car volume.</td>
<td valign="top">The volume is only displayed: the app is not allowed to change it. This happens on GWM after a regular installation, see <a href="GWM.en.md">the way with volume control</a>.</td>
</tr>
</table>

The arc appears when you turn the ring and disappears after a couple of seconds.

## Source menu

Swipe up or down on the screen.

<table>
<tr>
<th width="33%">Menu</th>
<th width="33%">Choosing</th>
<th width="33%">Unavailable</th>
</tr>
<tr>
<td align="center"><img src="images/knob-menu.png" width="220" alt="Source menu"></td>
<td align="center"><img src="images/knob-menu-select.png" width="220" alt="Radio selected"></td>
<td align="center"><img src="images/knob-menu-unavailable.png" width="220" alt="Phone not connected"></td>
</tr>
</table>

- **Menu.** The centre shows what is playing now.
- **Choosing.** Turn the ring, then tap the centre.
- **Unavailable.** The icon is crossed out and the reason is shown, here “phone not connected”.

You can also tap an icon directly. While the menu is open, the ring moves the selection and does not change the volume. If you do
nothing, the menu closes after 8 seconds.

Which sources appear depends on the head unit. In the pictures: “Радио” is Radio, “Музыка” is Music.

## Radio

<img src="images/knob-radio.png" width="260" alt="Radio screen">

While the radio (“Радио”) is playing, the screen shows the frequency or the station name, and the buttons control the radio itself:

- the middle button pauses the radio and turns it back on;
- ⏭ and ⏮ (or swipes left and right) switch to the next and previous found station.

Run the station search once on the car radio screen to fill the list. Until then the buttons search for a station themselves, and the
frequency is not shown after such a search. Favourites of the radio app are not available to the controller.

GWM is slightly different:

- ⏭ and ⏮ search for the next station on the air, which takes a couple of seconds. The name changes once the radio has found it;
- instead of a pause the sound is muted, and the app needs permission to change the volume for that;
- turning the radio on from the menu does not open the radio screen on the head unit.

## Bluetooth from a phone

<img src="images/knob-bluetooth.png" width="260" alt="Music from a phone">

The buttons and swipes control the player on the phone. The car does not pass the cover art over Bluetooth, so a picture is shown instead.

## Phone call

During a call through the car the screen shows “Звонок” (Call) instead of the music, and “Входящий звонок” (Incoming call) while it
rings. The ring changes the call volume if the app is allowed to change the volume.

The middle button turns the microphone off and on during the call. This is a new feature and we have not tried it on a live call yet: the
first time, ask the other person whether they can hear you. The microphone comes back on by itself after the call. The other buttons and
source selection do nothing during a call. You cannot answer or end a call from the controller. The app does not ask for the caller’s
number or name.

## Settings

Open the menu and tap the gear at the bottom.

<table>
<tr>
<th width="50%">Settings</th>
<th width="50%">Mode</th>
</tr>
<tr>
<td align="center"><img src="images/knob-settings.png" width="240" alt="Controller settings"></td>
<td align="center"><img src="images/knob-mode.png" width="240" alt="Mode selection"></td>
</tr>
<tr>
<td valign="top">Controller and app versions, and the HMI connection state.</td>
<td valign="top">Opened with “Расширенные настройки” (Advanced settings).</td>
</tr>
</table>

**Макс. громкость** (Max volume) keeps the ring from going louder than the level you choose, for example not to startle passengers.

<img src="images/knob-limit.png" width="220" alt="Choosing the limit"> <img src="images/knob-volume-limit.png" width="220" alt="Volume at the limit">

Tap this button, turn the ring to the level you want and press “Готово” (Done). The forbidden part of the scale turns red. To remove
the limit, turn the ring until it says “Полная” (Full). The limit applies only to the ring of the controller: the steering wheel
buttons and the car screen can still go louder. It does not affect call volume.

Need to go louder just once? When the ring reaches the limit, a “Предел” (Limit) box appears. Double-tap it and the ring goes further.
The limit comes back by itself when you turn the volume down.

**The mode** tells the app which sources your car has: GWM, or NONAME for any other device. In NONAME the app finds the radio and
Bluetooth by itself. The mode is detected automatically, change it only if the menu shows the wrong sources. The arrow at the bottom goes back.

## The app

<img src="images/app-update.png" width="420" alt="Checking for updates in the app">

The update check (“Проверить обновления”) is at the very top of the left column. The controller connection and permissions come next.
Further down you can change the mode and report a problem (“Сообщить о проблеме”). Leave the backup update server field (“Запасной сервер
обновлений”) empty unless you were asked to fill it in.

## Updates

The app checks for updates several times a day and when you open it. To check now, tap “Проверить обновления”.

- **App.** The head unit may ask you to confirm the installation.
- **Controller.** The firmware is sent over Bluetooth and takes about three minutes. Keep the controller nearby and do not turn it off. If
  the connection drops, the transfer continues from the same place. The controller restarts at the end.

<img src="images/knob-update.png" width="220" alt="The controller is being updated">

## If something is wrong

| What you see | What to do |
|---|---|
| “Подключение…” (Connecting) for a long time | Check that Bluetooth is on and the Knob app is running on the head unit. |
| The controller is not in the list | Move it closer. Check that everything under “Разрешения” is green: Android 9 cannot search for Bluetooth devices without location access. |
| No track name | Start the music and check notification access (“Доступ к уведомлениям”) in the app. |
| The volume arc is orange | The app is not allowed to change the volume. Everything else works as usual. |
| The screen is off | Without a connection it dims after 30 seconds and turns off after a minute and a half. Touch it or turn the ring. |

If that does not help, tap “Сообщить о проблеме” in the app and point your phone camera at the code. A form opens with the versions
already filled in. You need a GitHub account. Reports are public, so please do not include personal data.

<img src="images/app-feedback.png" width="360" alt="Feedback code, blurred in this picture">

---

The track, cover art and device addresses in the pictures are made up.
