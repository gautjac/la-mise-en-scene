# La Mise en scène

A director's **lighting board** for your smart bulbs — native iOS, French-first,
for the Atelier. Build named lighting **cues**, fire them by tap, chain them into
a **spectacle**, or pulse them to a song. Set the scene for a souper, a film
night, or a track.

> *La mise en scène* — the staging, the lighting, the way a director shapes a room.

## What it does

- **Reads the home through HomeKit.** `HMHomeManager` enumerates homes, rooms,
  and lightbulb accessories, reading & writing power / brightness / hue /
  saturation / colour-temperature characteristics. Matter bulbs surface through
  HomeKit too, so they appear automatically.
- **Cues (the signature).** Each cue is a named lighting *look* — a target state
  per light (on/off, brightness, gel colour). Cues are cards on a board; tap one
  to apply it instantly, with an optional 1.4 s cross-fade. Seven built-in
  templates ship on first launch: **Souper, Cinéma, Aube, Fête, Concentration,
  Velours, Noir**.
- **Spectacle sequencer.** Chain cues into a lighting show with per-step
  cross-fade and hold times, loop it, and watch the live timeline highlight the
  running step. Cross-fades interpolate hue along the shortest arc so warm→cool
  sweeps glide instead of spinning the wheel.
- **Beat sync.** Tap-tempo (averages your taps into a BPM and runs a metronome)
  or **mic-beat** (reads the microphone *level only* and fires on transients) to
  pulse every lit bulb in time with the music. A live VU meter shows the input.
- **Simulated light board.** With no smart bulbs — or in the Simulator — a velvet
  stage of virtual spotlights renders every cue and spectacle in full colour, so
  the whole experience is demoable with nothing connected. Everything degrades
  gracefully: no home, denied permission, offline bridge — never a crash.

## Design identity

A stage lighting desk: black desk surfaces, brushed-brass fader caps and
engraved labels, a velvet-stage backdrop glow, and the classic warm→cool **gel
swatch** row (Ambre, Rose, Magenta, Indigo, Cyan, Menthe…). Serif titles for the
marquee, monospaced read-outs for the desk. The app icon is a brass spotlight
fixture casting amber / magenta / cyan beams onto a dark stage.

## Architecture

- **`StageLight`** — one controllable light, real or virtual, behind a common
  interface. The UI never imports HomeKit.
- **`HomeKitBridge`** — guarded HomeKit discovery + characteristic writes,
  conforming to `LightWriter`. All delegate callbacks hop onto the main actor.
- **`LightBoard`** — the desk: holds the active lights (HomeKit or simulated),
  applies cues with frame-by-frame cross-fades, runs spectacles, pulses to beats.
- **`BeatEngine`** — tap-tempo metronome + `AVAudioEngine` mic-level beat
  detection (fully guarded; degrades to tap-tempo).
- **SwiftData** — cues & spectacles persist locally (`Cue`, `Spectacle`).

## Build

xcodegen + committed `.xcodeproj`, SwiftUI, deployment target iOS 26.0.

```bash
cd ~/Claude/apps/la-mise-en-scene
xcodegen generate
xcodebuild -project LaMiseEnScene.xcodeproj -scheme LaMiseEnScene \
  -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO
xcodebuild -project LaMiseEnScene.xcodeproj -scheme LaMiseEnScene \
  -destination 'generic/platform=iOS' build CODE_SIGNING_ALLOWED=NO
```

Both succeed; zero source warnings.

## Notes

- Driving **real** bulbs needs HomeKit accessories paired in the Home app **and**
  the HomeKit capability enabled on the App ID (the `com.apple.developer.homekit`
  entitlement is declared in `project.yml`). Without that — in the Simulator, or
  with no bulbs — the app runs entirely on the **simulated light board**.
- The microphone beat-sync is optional; denying it falls back to tap-tempo. The
  app only ever reads the audio *level*, never the content.

© 2026 Jacques Gautreau
