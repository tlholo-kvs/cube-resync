# CubeResync

An interactive Flutter Rubik's Cube analyzer, solver, and beginner tutorial app built around one key differentiator: **you can rescan your cube at any time during solving** if you make a wrong turn.

## Key Features

- **54-Sticker Pure-Dart Cube Engine (`lib/core/models/`)**: Immutable WCA/Kociemba (`U, R, F, D, L, B`) state model, Singmaster move parser/simplifier, validation, scramble generator, and dynamic center-mapped `cuber` conversion.
- **Dual Solving Engine (`lib/features/solver/`)**:
  - **Quick Solve (Kociemba):** Wraps `cuber` for near-optimal two-phase solving (typically ≤ 20 moves) with full solvability verification.
  - **Beginner Tutorial (7-Stage LBL):** Complete rule-based step-by-step solver covering White Cross, White Corners, Middle Layer, Yellow Cross, Yellow Edges (Sune), Position Yellow Corners (Niklas), and Orient Yellow Corners (`R' D' R D`).
- **Anytime Rescan & CV Pipeline (`lib/features/scanner/`)**:
  - Abstract `CubeScannerService` with a manual color-picker / simulated scan fallback for Web/Linux/tests.
  - `OpenCvScannerService` Android pipeline skeleton (`YUV420`/`BGRA8888` → `HSV` → 3×3 contour grid → median ROI sampling).
  - Live `RescanSheet` accessible from the app bar at any step during solving.
- **Interactive 2D Net & 3D Filament Renderer (`lib/features/cube_3d/`)**:
  - Unfolded 2D net with target-piece highlighting.
  - `thermion_flutter` (Google Filament) 3D scene with 1 core + 26 beveled outer cubies + 54 raised PBR sticker plates, emissive pulsing highlights, smooth quaternion face-turn animations, orbit camera controls, Reset Camera Angle button, and an automatic animated software 3D fallback.
- **Material 3 Tutorial UI (`lib/features/tutorial/`)**: Mode toggle, 1–7 stage jump strip, `0.5x–2.0x` playback speed slider, Previous/Play/Pause/Next/Scramble/Reset controls, and plain-English coaching card.

## CI / GitHub Actions

See [`.github/workflows/ci.yml`](.github/workflows/ci.yml):
1. **`analyze-and-test`** (`ubuntu-latest`): Installs Linux C++/Filament build dependencies, runs `flutter analyze` and `flutter test`.
2. **`build-android`** (`ubuntu-latest`, on push to `main` or manual dispatch): Installs Android NDK `28.2.13676358` & CMake `3.22.1`, builds `arm64-v8a` release APK, and uploads it as a downloadable workflow artifact.

## Local Development

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

> **Android Build Requirements:** `minSdk 24+`, Android NDK `28.2.13676358`, CMake `3.22.1`, targeting `arm64-v8a`.
> **Windows Host Tests:** Running `flutter test` locally on Windows requires Visual Studio Build Tools (Desktop development with C++) for `thermion_dart`'s host native asset hook, and Developer Mode for plugin symlinks.
