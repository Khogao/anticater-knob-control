# Knob Console

![Anticater Knob](assets/logo-wordmark.svg)

Turns an Anticater VK-01 knob into a per-app shortcut controller on macOS: volume
everywhere, tab switching in the browser, brush size in Photoshop, and so on.

This is a fork of [dreamug/anticater-knob-control](https://github.com/dreamug/anticater-knob-control).
The original Chinese README is kept as [README.zh-CN.md](README.zh-CN.md); it describes
upstream behaviour, not this fork.

## What this fork changes

- **English UI.** Every string in the window, menu bar menu, overlays and diagnostic
  report is translated. Chinese key names in existing config files are still accepted.
- **Automatic per-app switching.** An app's mapping applies as soon as that app is
  frontmost. Upstream needs a triple press to lock onto one app. The old behaviour is
  still available: turn off *Auto-switch by frontmost app* in *Listening tools* or the
  menu bar menu.
- **Works with knobs that enumerate as a keyboard.** See below.
- **Show console reopens the window.** Upstream only activated the app, so a closed
  window could not be brought back.

## Windows

[`windows/`](windows/) holds a separate Windows app with the same idea, written in Go:
tray icon, settings window, per-app mappings chosen by the foreground window. It shares
no code with the macOS app. Its settings window is a web page embedded in the exe
([`ui/`](ui/)), laid out like the macOS app and meant to be reused by a Linux app. It compiles but has not been run on Windows yet; its
[README](windows/README.md) (Vietnamese) has the build steps, a first-run checklist and
the list of unverified points.

## Linux

[`linux/`](linux/) holds a Linux app for KDE Plasma (Wayland or X11), written in Go like
the Windows app and sharing its config format and settings page: it grabs the knob's input
nodes, sends actions through a uinput device, learns the active window from a small KWin
script, and sits in the system tray. Its [README](linux/README.md) (Vietnamese) has the
install script and the list of unverified points; it has run on Fedora 44 / Plasma 6.8 but
not yet with a real knob. The earlier config-only route through
[xremap](https://github.com/xremap/xremap) is kept in [`linux/xremap/`](linux/xremap/).

## Knobs that enumerate as a keyboard

Upstream was written for a VK-01 whose Bluetooth interface reports itself as a mouse,
which a normal app can open exclusively. The unit this fork was tested with reports
`usagePage=0x0001 usage=0x0006` (keyboard) over USB, the 2.4G dongle and Bluetooth
alike, and macOS only lets root seize keyboard-class devices: the seize fails with
`0xe00002c1`.

So when the seize fails, this fork:

1. Opens the knob again with a fresh HID manager, without a seize. Reusing the manager
   whose seize failed delivered no input at all.
2. Installs a session event tap that drops the volume, mute and brightness keys macOS
   generates for the knob. A key is the knob's when one of the knob's HID reports
   carries the same timestamp; on the tested unit the two match to the millisecond.
   Only the mapped action runs.

The tap and a second, listen-only HID manager run on their own thread and compare the
events' own timestamps. Comparing arrival times on the main thread did not work: while
actions run, the main thread lags by hundreds of milliseconds and the knob's keys were
let through.

Volume keys on a real keyboard still work; they are held for about 50 ms while the app
checks whether the knob produced them.

**Tested** with a VK-01 (`05AC:022C`, Bluetooth LE, macOS 15, MonitorControl running):
the app receives the knob's input, runs the frontmost app's mapping, and hold + rotate
no longer changes the display brightness. **Not separately confirmed:** that a remapped
plain rotation leaves the system volume untouched; it goes through the same code path.

## Requirements

- macOS 14 or later
- Xcode Command Line Tools (`xcode-select --install`)
- An Anticater VK-01 with vendor/product ID `05AC:022C`

## Build and run

```bash
./run-gui.sh
```

or

```bash
./build-gui.sh
open build/ANTICATERKnobControl.app
```

The app icon is `assets/AppIcon.icns`, bundled by `build-gui.sh`. It and the Windows `.ico`
are generated from `assets/logo.svg`, an original knob mark drawn for this project (it does
not use Anticater's own logo). `assets/make-icons.swift` regenerates both; pass a colour to
recolour the mark:

```bash
swift assets/make-icons.swift assets/logo.svg FF9124
```

`assets/logo-wordmark.svg` is the icon with the project name, used at the top of this README.

## Permissions

The app needs two permissions in System Settings → Privacy & Security:

- **Input Monitoring** to read the knob.
- **Accessibility** to send shortcuts, scroll, and block the knob's native keys.

Click *Start listening*, allow Input Monitoring, use *Permissions → Request
Accessibility*, then quit and reopen the app.

The build is ad-hoc signed unless you have an Apple Development certificate, so every
rebuild is a new app as far as macOS is concerned. The switches in System Settings
still look enabled but belong to the old build. After a rebuild, clear them and grant
again:

```bash
tccutil reset ListenEvent cc.codex.anticater-knob-control
tccutil reset Accessibility cc.codex.anticater-knob-control
```

To keep the permissions across rebuilds without an Apple Development certificate, make
a self-signed code-signing certificate named `Anticater Knob Local`, once only (two
certificates of that name make `codesign` refuse to choose). `build-gui.sh`
signs with it when it is in the login keychain. Tested on macOS 15.8: a rebuilt app
installed over the old one kept both permissions.

```bash
cd "$(mktemp -d)"
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout k.pem -out c.pem \
  -subj "/CN=Anticater Knob Local" \
  -addext "basicConstraints=critical,CA:false" \
  -addext "keyUsage=critical,digitalSignature" \
  -addext "extendedKeyUsage=critical,codeSigning"
# Made with Homebrew's OpenSSL 3. -legacy: without it, the file is one `security import`
# rejects. macOS's own /usr/bin/openssl (LibreSSL) has no -legacy and was not tried.
openssl pkcs12 -export -legacy -inkey k.pem -in c.pem -out c.p12 -passout pass:tmp
security import c.p12 -k ~/Library/Keychains/login.keychain-db -P tmp -T /usr/bin/codesign
rm k.pem c.pem c.p12
```

The first build signed this way is a new app once more: reset and grant one last time.

## Using it

- The sidebar lists *Global default* and each configured app. *Discovered apps* lets
  you add more; *Add current app* adds whatever is frontmost.
- Each profile maps five gestures: rotate left, rotate right, press, hold + rotate
  left, hold + rotate right.
- Action types: shortcut, key (including media keys), mouse click, scroll, shell
  command, no action.
- Media key names: `volume_up`, `volume_down`, `mute`, `brightness_up`,
  `brightness_down`, `play_pause`, `next_track`, `previous_track`.
- Volume is set through Core Audio. When the output device has no software volume
  (a DisplayPort or HDMI monitor), the app sends the real volume key instead, so macOS
  or a tool such as MonitorControl handles it.
- Because the knob's own keys are blocked, hold + rotate only changes the brightness
  if a profile maps it to `brightness_up` / `brightness_down`.
- Hold + rotate is recognized both as the knob's default brightness codes and as F13 /
  Shift + F13. The second form is what the Windows app needs (Windows shows its
  brightness flyout for the default codes whatever an app does), so a knob reassigned
  for Windows in the vendor's configuration app (hold + rotate right → F13, hold +
  rotate left → Shift + F13) keeps working here. The setting lives in the knob. The
  knob's F13 is dropped by the event tap so it reaches no other app.
  Built and run on a Mac (macOS 15.8, Bluetooth): the knob sends the Shift after the
  F13 of the same report, so the direction is decided once the whole report is in.
- *Quick pick* on each gesture row assigns a common action in one click: media and
  brightness keys, zoom, scrolling, tabs, undo / redo, copy / paste, arrow keys.
- *Quick templates* fill a profile for browsers, code editors, media, design and video
  timelines.
- A *title rule* is a profile used only while the selected app's front window has some
  text in its title. A browser window is titled after its tab, so a rule for Chrome,
  Safari or Edge with the text `YouTube` applies on a YouTube tab only. Select the app,
  type the text under the app list and click *Add title rule for selected app*. Gestures
  the rule leaves at *no action* use the app's own profile. In the config file the key is
  `bundle ID|text`, as in the Windows app.
  **Not yet run on a Mac.**
- The app starts listening when it opens, once Input Monitoring is allowed.
- *Open at login* (menu bar icon, or *Listening tools*) adds the app to the macOS login
  items, so it opens and listens after you log in. It can also be removed under System
  Settings → General → Login Items. **Not yet run on a Mac.**
- *Save config* writes `~/Library/Application Support/ANTICATER Knob Control/app-mapping.json`.
- The *Knob light* card at the top of each profile is laid out like the *Knob lights*
  card of the Windows settings page. For an app or a title rule it holds *Colour in this
  app* (and *Use the automatic colour* to drop it); for *Global default* it holds the
  colour for apps without their own (used only while the brand-colour switch is off),
  *Change the light when you switch apps*, the brand-colour switch, the brightness and
  the green correction. The Windows card has a green level in percent where this one
  has a switch, and no wait setting. The colour is one for
  the whole knob, sent over Bluetooth with the vendor's colour command (the one the
  Windows and Linux apps send). One difference from Windows, on purpose: nothing is
  sent while you pick a colour. The knob keeps the colour after losing power, so each
  send may be a write to its flash memory; a colour goes out on a click of *Show on the
  knob* or *Turn light off* (clicks closer than two seconds are dropped), or by itself
  with *Change the light when you switch apps* on, as described below. macOS asks for
  Bluetooth access on the first send. A knob on USB or the 2.4G dongle is not handled,
  and there are no effects on macOS. Sending a colour was tested with a knob over
  Bluetooth (macOS 15.8); **the card itself has not yet been run on a Mac.**
- *Change the light when you switch apps* sends the colour of the app in front: the
  colour set for it or for one of its title rules, otherwise its brand colour or one
  made from its bundle ID (or, with that switched off, the colour of *Global default*).
  It is off by default. Every change of colour is one more send, so a colour goes out
  only after the app has stayed in front for the wait (2 s unless changed) and only
  when it differs from the last one, at most once every 10 s and 60 times an hour
  (`minInterval`, `maxPerHour` in the `light` section of the config). These numbers are
  guesses, not measured values: how many writes the knob's flash takes is not known.
  The diagnostic report counts the automatic sends. **Not yet run on a Mac.**
- Quit the vendor's ANTICATER app while using this one.

## Diagnostics

*Listening tools → Copy diagnostic report* copies the permission state, the result of
the seize attempt, event counters and the most recent raw HID events. If *Raw events*
stays at 0 while you turn the knob, the app is not receiving input.

## Known issues

- After the app sends a shortcut with modifiers (for example Ctrl+Shift+Tab), the next
  gesture can be read as if those modifiers were held. Mappings that do not use the
  *Modifier* edit mode are unaffected.
- There is no debounce for rotation.

## Credits

The original macOS app (HID capture, gesture recognition, per-app mappings, the
diagnostic report) was written by Ian in
[dreamug/anticater-knob-control](https://github.com/dreamug/anticater-knob-control).
Every commit up to `1561720` (*Add built-in diagnostic report*) is his and is kept
unchanged in this history. The English UI, auto-switching, the Windows and Linux apps,
the web settings page and DDC/CI brightness were added on top in this fork.

## License

Upstream does not include a license file. This fork adds none; treat the code
accordingly.
