<p align="center">
  <img src="assets/branding/unframe.svg" alt="" width="112" height="112">
</p>

<h1 align="center">Unframe</h1>

<p align="center"><strong>Create beyond boundaries.</strong></p>

Unframe is a Flutter photo editor for making seamless carousels on one continuous canvas. Place photos, text and shapes across slide boundaries, then export the canvas as individual PNGs that line up when swiped.

## Project status

**Phase 1 is complete. Phase 2 is in progress.** The foundation and photo persistence are on `main`. Native PNG export is on `develop` and is included in the open release pull request. [Native export PR #5](https://github.com/Ashwell-CG/Unframe/pull/5) · [Release PR #6](https://github.com/Ashwell-CG/Unframe/pull/6)

| Phase | Status | Scope |
| --- | --- | --- |
| 1. Foundation | Complete | Flutter app, shared Dart core, responsive editor shell, rendering, platform adapters and CI |
| 2. Editor core | In progress | Photo import, persistence and PNG export are implemented. Layer resizing, rotation and snapping, fuller slide management, autosave recovery and editor interactions are still ahead |
| 3. Photo editing | Planned | Non-destructive adjustments and filters |
| 4. Templates and grids | Planned | Original templates, placeholders and resizable grids |
| 5. Text and typography | Planned | Rich text, fonts and styling |
| 6. Masks and cut-outs | Planned | Shape masks, manual erase and background removal |
| 7. Storage and export | Planned | More durable web storage, JPEG and higher-resolution export |
| 8. Performance | Planned | Move heavy image processing off the UI thread and evaluate Rust |
| 9. Release | Planned | Signing, store listings and web hosting |

See the [roadmap](docs/ROADMAP.md) and [development tracker](docs/PROGRESS.md) for details.

## What works today

- **Canvas editing.** Add shapes, text and slides, drag elements, undo edits and export the carousel as per-slide PNGs.
- **Photo persistence.** Reopen projects with imported photos after a Chrome reload or an Android app restart. Web stores photos in IndexedDB, and native uses app-private files.
- **Web export.** Download slide PNGs from the editor. The flow was checked in Chrome.
- **Native export on `develop`.** Saving PNGs to the Android gallery and opening the share sheet were checked on an Android emulator. The iOS Photos and sharing paths are implemented and still need build and device verification. [Native export verification](https://github.com/Ashwell-CG/Unframe/pull/5)

## Run locally

Install Flutter and use the project’s [setup guide](docs/SETUP.md) for the supported version and Android toolchain.

```bash
git clone https://github.com/Ashwell-CG/Unframe.git
cd Unframe
git switch develop
flutter pub get
flutter run -d chrome
```

For Android, start an emulator, run `flutter devices`, then run `flutter run -d <device-id>` with the emulator ID.

## Technology

Flutter and Riverpod power the app. A pure Dart package holds the document model and editor contracts, and the Flutter renderer serves both the canvas and export. Platform adapters handle storage and file delivery. See the [architecture](docs/ARCHITECTURE.md).

## Contribute

**Anyone is welcome to contribute.** Bug reports, documentation improvements, tests, accessibility feedback and code contributions are all welcome.

1. Browse [GitHub Issues](https://github.com/Ashwell-CG/Unframe/issues) and the [development backlogs](docs/backlog/) for work you can pick up. For a bug, include the platform, steps to reproduce it and what you expected to happen.
2. Fork the repository and create a branch from the latest `develop`. For larger changes, discuss the scope in an issue first.
3. Run the relevant checks, then open a pull request targeting `develop`. Explain what changed and how you verified it.

See [CONTRIBUTING.md](CONTRIBUTING.md) for branch conventions, checks and review guidelines.

## Author

[Ashwell](https://github.com/Ashwell-CG)
