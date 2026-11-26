# Development environment setup

Verified on Windows 11 with the versions below. macOS and Linux steps are the standard Flutter ones and are not yet verified by this project.

| Tool | Version | Notes |
|---|---|---|
| Flutter | 3.50.1 stable (Dart 3.14.0) | Pinned in CI |
| JDK | 17 or newer (21 verified) | Needed for Android builds |
| Android SDK | platform 36, build-tools 36.0.0, platform-tools, emulator | Path must not contain spaces |
| Chrome, Edge, Firefox | current | Web checks |
| Xcode | latest | macOS only, required for iOS builds. Not verified here |

## 1. Install Flutter

```powershell
# Windows: download the zip for 3.50.1 from https://docs.flutter.dev/install and extract to C:\dev\flutter
$env:Path += ';C:\dev\flutter\bin'
flutter --version
```

Add `C:\dev\flutter\bin` to your user PATH permanently.

## 2. Android toolchain

Install Android command-line tools, then:

```powershell
sdkmanager "platform-tools" "emulator" "platforms;android-36" "build-tools;36.0.0" "system-images;android-34;google_apis;x86_64"
flutter config --android-sdk C:\dev\android-sdk
flutter doctor --android-licenses
flutter doctor -v
```

If your SDK lives in a folder whose path contains spaces, create a junction without spaces and point Flutter at it:

```powershell
New-Item -ItemType Junction -Path C:\dev\android-sdk -Target "<real SDK path>"
```

Create an emulator: `avdmanager create avd -n unframe_api34 -k "system-images;android-34;google_apis;x86_64" -d pixel_7`.

## 3. Get the code

```powershell
git clone https://github.com/Ashwell-CG/Unframe.git
cd Unframe
git switch develop
flutter pub get          # resolves the whole workspace
dart run build_runner build --delete-conflicting-outputs   # Drift code (only after changing tables)
```

## 4. Run

```powershell
flutter run -d chrome            # web (CanvasKit)
flutter run -d edge
flutter run -d <emulator-id>     # Android; list with: flutter devices
flutter run -d chrome --wasm     # web with Skwasm (needs a recent Chrome)
```

Firefox is not a Flutter debug device. Serve a release build and open it:

```powershell
flutter build web --release
cd build\web; python -m http.server 8080    # then open http://localhost:8080 in any browser
```

## 5. Check your work (same as CI)

```powershell
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
cd packages\unframe_core; dart analyze; dart test; cd ..\..
flutter build web --release
flutter build apk --debug
```

## Troubleshooting

- `Android SDK location currently contains spaces`: use the junction in step 2.
- `Because desktop_drop ... incompatible with file_selector`: keep `desktop_drop` below 0.9 until `file_selector` supports `cross_file ^0.4`.
- Windows desktop is not a supported target, so the Visual Studio warning from `flutter doctor` can be ignored.
