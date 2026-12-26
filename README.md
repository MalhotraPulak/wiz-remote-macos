# WiZ Remote for macOS

WiZ Remote is a small native macOS app for finding and controlling WiZ smart
lights on the same local network. It communicates directly with the lights over
UDP; no WiZ cloud account is required.

> Community project. Not affiliated with or endorsed by WiZ or Signify.

This repository now includes a reproducible Swift Package Manager build. The
original source-only repository did not contain an Xcode project or package
manifest and scanned the LAN by launching 253 shell processes at once. Discovery
now uses one native UDP broadcast socket instead.

## Features

- Native macOS window and separate menu-bar controller; both editions now expose
  the same complete music-sync engine and live telemetry dashboard
- Automatic discovery of multiple WiZ lights and sockets
- Per-device power control with IP, MAC, model, firmware, signal, and state data
- Works when the Mac uses 5 GHz and the lights use 2.4 GHz, provided both bands
  share the same LAN
- Native **Launch at Login** support for the menu-bar app
- Direct system-audio capture on macOS 14.2 and newer
- Beat-aware party lighting with BPM estimation, adaptive loudness, transient
  detection, coordinated multi-bulb patterns, palettes, and intensity control
- Separate real-time dashboard with rolling audio/onset history, beat and
  choreography diagnostics, renderer controls, transport counters, and exact
  post-envelope RGB/brightness output for every bulb
- Dock app Movie Sync tab that captures a selected VLC window, samples a full
  frame grid while discarding near-black pixels, and sends restrained local UDP
  updates to selected WiZ color bulbs; the live preview overlays every analyzed
  cell on the captured frame
- Restores each selected light's previous state when music sync stops
- No cloud account, audio upload, recording, analytics, or tracking

## Download for Mac

Download **WiZ-Remote-1.9.4-macOS.zip** from the
[1.9.4 release](https://github.com/MalhotraPulak/wiz-remote-macos/releases/tag/v1.9.4),
unzip it and drag **WiZ Remote** into Applications. The download supports
Apple silicon and Intel Macs running macOS 13 or later. It is ad-hoc signed
and not notarized, so macOS may block the first launch. You can also build
from source below.

Allow Local Network access and connect to the same Wi-Fi network as your
bulbs. For music, use macOS 14.2 or later, select **Music Sync → Birthday**
in the preset menu, enable UDP output and start sync. The three-position
choreography uses a local room mapping. Without one, Club alternates selected
bulbs in discovery order.

## Requirements for building from source

- macOS 13 or newer
- Apple Command Line Tools or Xcode with Swift 6
- A Mac and WiZ lights connected to the same non-guest LAN

## Build and install

```bash
./scripts/build-app.sh
```

The signed local build is created at:

```text
dist/WiZ Remote.app
```

The regular Dock app includes **Lights**, **Music Sync**, and **Movie Sync** tabs.
Movie Sync captures a selected on-screen window through ScreenCaptureKit; open a
movie in VLC and click **Start Movie Sync**. Output defaults to on. Uncheck
**Send colors to selected lights** for a preview at any time.
On macOS 14 and newer, select VLC in the native macOS sharing picker and click
**Share**. This authorizes only that window for the capture session and avoids
the persistent Screen Recording permission breaking after local rebuilds.
It does not enumerate windows or require a Settings permission toggle on 14+.
It samples
a 10 × 6 grid across the frame, skips near-black pixels inside each cell to
ignore letterbox bars and black lines, fades color changes, limits output to 3
updates per second, and caps brightness at 40%. The preview shows the captured
frame with each sampled cell overlaid. On macOS 13, the legacy window list still
requires Screen Recording permission. The Music Sync tab keeps its controls and live dashboard visible
together in one persistent window. To build the optional menu-bar companion:

```bash
./scripts/build-menubar-app.sh
```

It creates `dist/WiZ Remote Menu Bar.app`. This edition has no Dock icon and
provides compact per-device power switches, discovery status, and a shortcut to
the full app from the macOS menu bar. It registers itself with the native macOS
Login Items service on first launch; the **Launch at Login** switch in the menu
can disable or re-enable that behavior.

To install local builds:

```bash
ditto "dist/WiZ Remote.app" "/Applications/WiZ Remote.app"
ditto "dist/WiZ Remote Menu Bar.app" "/Applications/WiZ Remote Menu Bar.app"
```

The scripts use ad-hoc signing. On first launch, macOS may ask for **Local
Network** access. Music Sync requires **Screen & System Audio Recording** access.
Movie Sync uses session access from the macOS window-sharing picker on macOS 14+
and requires **Screen Recording** access only for its macOS 13 fallback.

## Beat-aware music sync

On macOS 14.2 or newer, expand **Music Sync Lab** in the menu-bar app to test
direct system-audio analysis. The app uses a private Core Audio process tap;
audio is analyzed in memory and is never recorded, saved, or sent over the
network.

Use the chart button beside **Start Music Sync** to open the live dashboard.
The dashboard continues rendering preview frames when UDP output is disabled,
so audio analysis and choreography can be inspected without changing a light.
Its bulb tiles show the final smoothed RGB and brightness values—not an earlier
intermediate value—matching the frames handed to the local UDP sender.

The party renderer detects low-, mid-, and high-frequency transients, learns the
beat period, adapts to the track's loudness, and coordinates selected lights
instead of mapping spectrum levels directly to RGB. Colours stay within a chosen
palette, regular beats alternate between lights, and downbeats illuminate the
group together. The menu reports its estimated BPM, beat-lock confidence, and
current section mode.

Turn on **Same color on all bulbs** under Palette to synchronize RGB across
selected color bulbs while retaining each bulb’s brightness rhythm. You can
switch it during playback with any preset.

Five rendering styles are available:

- **Club** sends an immediate pulse on detected kicks and strong snares.
  Both lights accent the first hit in each group of four, then trade the lead.
  A kick after a long pause restarts the pattern. The **Birthday** preset
  pairs this style with Neon, an 18–95% range and a color change every eight
  accepted hits. The update rate sets the fade cadence between hits.

- **Adaptive** continuously blends gentle shared lighting and rhythmic movement
  using beat confidence, transient density, percussive activity, and section
  energy. Colour changes have an audio-dependent dwell time and smooth fade.
- **Ambient** holds colours for at least 12 seconds, crossfades over 3 seconds,
  and keeps selected lights moving together with restrained beat accents.
- **Party** retains fast bar-based colour changes, alternating lights, and strong
  beat/drop accents for dance music.
- **Volume** deliberately ignores beat, tempo, and onset analysis. Both bulbs
  hold the first color of the selected palette and track the live audio level
  together between the configured minimum and maximum brightness.

The creative controls are independent: **Color pace** changes palette dwell and
fade duration without suppressing brightness pulses; **Motion** biases the bulbs
toward shared calm movement or active alternation; and the **Brightness** range
hard-clamps every generated frame between the selected minimum and maximum.

Genre presets provide editable starting points for **Rock**, **Soft Rock**,
**Hip-Hop**, **Pop**, **Bollywood**, and **Indian Electronic**. Selecting one
applies a coordinated style, palette, intensity, color pace, motion bias, and
brightness range. Changing any of those values afterward marks the setup as
**Custom**.

The live analyzer also separates transients into **kick**, **snare**, and
**hi-hat** onset lanes using adaptive spectral-flux baselines. Kick events drive
the main brightness pulse, snares switch the two-light emphasis and add a color
accent, and hi-hats produce a smaller opposing shimmer. The three lane meters in
the panel show what the classifier is hearing before UDP output is enabled.
All styles pass their final brightness through a style-specific attack/release
envelope so 10 Hz WiZ updates appear as pulses and crossfades rather than rapid
on/off flicker.

1. Leave **Send UDP colours to selected lights** off and start capture.
2. Approve **System Audio Recording** when macOS asks, then play audio and check
   the level, bass, mids, high, and beat indicators.
3. Stop capture, select the desired lights, choose a palette and intensity,
   enable UDP colour output, select an update rate, and start music sync again.
4. Use **Stop and Restore** when finished. The selected lights' previous power,
   brightness, colour/temperature, or scene state is restored on stop, sleep,
   and normal app termination.

Sockets are excluded by requiring lighting metadata from the WiZ device. Live
frames use a persistent non-blocking UDP socket and are never retried, so an old
animation frame cannot queue behind a newer one.

The repository also contains a `Package.swift` manifest for opening the full app
source as a Swift package in Xcode. The build scripts use `swiftc` directly, so
they work with Apple's Command Line Tools and do not require a generated Xcode
project.

## Use it

1. Open `dist/WiZ Remote.app`.
2. Allow **Local Network** access when macOS asks.
3. Keep the Mac and lights on the same LAN. The Mac can use 5 GHz while the
   lights use 2.4 GHz; both bands only need to route to each other.
4. The app searches automatically; use **Scan again** to retry.
5. Identify each light by its module, IP, MAC, firmware, room ID, and live-state
   metadata, then use the power button on that light's card.

If discovery fails, turn off any VPN temporarily and confirm the router does not
isolate its 2.4 GHz and 5 GHz bands or Wi-Fi clients (often enabled on guest
networks). macOS permissions can be
reviewed in **System Settings → Privacy & Security → Local Network**.

If a light reports its state but ignores control commands, check **Settings →
Security → Local communication** in the WiZ app. WiZ can reject unverified
third-party UDP commands when **Only verified controls** is selected. This app
does not currently import or store the WiZ home security key.

## Development checks

```bash
./scripts/test-audio-analyzer.sh
./scripts/test-party-engine.sh
```

The party-engine test verifies transient analysis, a deterministic 120 BPM lock,
two-light contrast, and breakdown detection. A manual, opt-in rate probe is also
available for explicitly selected ES/ESP25 SHRGB test bulbs:

```bash
./scripts/run-wiz-rate-probe.sh       # discovery only
./scripts/run-wiz-rate-probe.sh --run # four-second 5 Hz sweep, then restore
```

## Privacy and limitations

- Audio samples are processed in memory and are never written to disk or sent
  over the network.
- WiZ control packets stay on the local LAN and use the devices' UDP API.
- WiZ does not publish a dedicated high-rate entertainment stream or a documented
  safe update limit for this local protocol. Start at 10 Hz and increase only if
  the specific lights remain responsive.
- Running the full app and menu-bar app simultaneously is not recommended because
  both perform local UDP discovery.
- If **Only verified controls** is enabled in WiZ security settings, unverified
  third-party local commands may be rejected.

## Project layout

- `WizRemote/` — full macOS application and shared WiZ discovery/control service
- `WizRemoteMenuBar/` — menu-bar UI, system-audio capture, party engine, and UDP
  animation sender
- `Packaging/` — application property lists and command-line build support
- `Tests/` — deterministic analyzer, party-engine, and device-rate probes
- `scripts/` — reproducible build and test commands

## Credits

Original app by [Aditya Bhadang](https://github.com/AdityaBhadang/WizRemoteApp).
This repository preserves the original Git history and attribution. The upstream
repository did not include a license file; no additional license is asserted here.
