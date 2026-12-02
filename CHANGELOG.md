## 1.4.0

- Added `flipX` and `flipY` to `SpriteAnimation.grid` and
  `SpriteAnimation.atlas` (default `false`, unchanged behaviour). They mirror
  the sprite in place, e.g. to face a character left with right-facing art,
  without a `Transform` wrapper. Changing them repaints a paused animation.
- Added `useOriginalSize` to `SpriteAnimation.atlas` (default `false`,
  unchanged behaviour). Trimmed atlas frames (TexturePacker's default,
  Aseprite with "Trim") are then laid out inside their original
  `sourceSize` at their `spriteSourceSize` offset, so the animation no longer
  jumps and rescales from frame to frame. Frames without a `sourceSize` and
  rotated frames are drawn as before.

## 1.3.1

- No analyzer warnings on Flutter 3.50, which deprecates `package:flutter/material.dart`. Files that use no Material widgets now import `package:flutter/widgets.dart`. Files that use Material widgets keep the old import with an ignore comment, because its replacement `material_ui` requires Flutter 3.47 or newer. No API or behaviour changes, and the minimum SDK stays the same.

## 1.3.0

- Added `filterQuality` to `SpriteAnimation.grid` and `SpriteAnimation.atlas`
  (default `FilterQuality.low`, unchanged behaviour). Use
  `FilterQuality.none` to keep pixel art crisp when it is scaled.
- Fixed a `blendMode` change not repainting a paused or stopped animation.

## 1.2.0

- Fixed `SpriteAnimation.grid` going blank after `columns`, `rows` or
  `frameCount` changed on rebuild. The frame rects were cleared but only
  rebuilt when a new image loaded, and the controller kept the old frame
  count. Both are now updated in place, without resuming a paused or
  finished animation.
- Fixed callbacks set on an external `SpriteAnimationController` (as in the
  `repeatCount` example) being wiped when the controller was handed to the
  widget. The widget now only replaces them with callbacks of its own.
- Fixed `onFrame` and `onComplete` going stale: a rebuild with new
  callbacks now reaches the controller instead of it calling the ones from
  the first build.
- Added `autoStart` to `SpriteAnimationController.setupGrid` (default
  `true`, unchanged behaviour) so the frame count can be updated without
  starting playback.
- Fixed the release workflow, which could not push the version tag (403)
  because the repository had no `RELEASE_DEPLOY_KEY`. It now fails early
  with a clear message when the key is missing.

## 1.1.0

- Added `SpriteAnimationController.speed`, a playback multiplier that scales
  the whole animation clock. Unlike `fps`, it also applies to atlas
  animations whose frames carry their own durations, where the frame rate is
  fixed by the data and `fps` is ignored.
- Added `SpriteAnimationController.repeatCount`: play a looping animation a
  fixed number of times, then fire `onComplete`. Null keeps the previous
  unlimited behaviour. Changing it resets `completedCycles`, so a new limit
  applies from now rather than counting cycles that already ran.
- Added `completedCycles` and the `onCycle` callback, which fires on every
  wrap of a looping animation with the number completed so far.
- Added CI: `ci.yml` (format, analyze, test), `release.yml` (tag on version
  change) and `publish.yml` (pub.dev via OIDC). This was the only package in
  the workspace without them.
- Added `example/assets/sprite_demo.png`, a generated 8x8 / 64-frame
  spritesheet, and pointed the example at it. The example previously
  referenced `assets/backpack.png`, which is gitignored and was never
  committed, so the demo could not run from a clone and `flutter analyze`
  warned about the missing asset directory. The gitignore entry is left
  alone.

## 1.0.3

- Added `PlayModeX` extension with `isForward`, `isReverse` and `isPingPong`
  convenience getters on `PlayMode`.

## 1.0.2

- `SpriteAnimationController` constructor now validates `fps` immediately
  (throws `ArgumentError` when `fps <= 0`). Previously the assertion only
  ran when callers later mutated `fps` through the setter.
- Extracted hot-loop magic numbers into named constants
  (`_kMicrosecondsPerSecond`, `_kMicrosecondsPerMillisecond`) inside the
  tick accumulator — no behavioural change, just readability.

## 1.0.1

- Fix: active ticker assertion on dispose with external controller.

## 1.0.0

- Initial release.
- Grid-based spritesheet animation (`SpriteAnimation.grid`).
- JSON atlas animation (`SpriteAnimation.atlas`) with TexturePacker and Aseprite support.
- Named animations via `frameTags`.
- `SpriteAnimationController` with play/pause/stop/goToFrame.
- Playback modes: forward, reverse, pingPong.
- Per-frame duration from atlas data.
- Image precaching (`SpriteAnimation.precache` / `precacheAll`).
- Zero widget rebuilds via `CustomPainter(repaint:)` — paint-layer-only updates.
- Zero-allocation tick loop with raw microsecond arithmetic.
- Pre-computed grid rects for optimal rendering performance.
- Reusable Paint object to avoid per-frame allocations.
- Zero external dependencies (Flutter SDK only).
