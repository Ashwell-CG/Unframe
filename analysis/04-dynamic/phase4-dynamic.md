# Phase 4: Dynamic Analysis

## Environment

* Android Emulator 37.3.10, AVD `scrl_re` (Android 14 / API 34, `google_apis_playstore` x86_64, WHPX acceleration, 4 GB RAM), isolated AVD home under `tools/android-user/`.
* Install: `adb install-multiple` of base + `config.arm64_v8a` + `config.en` + `config.hdpi` → **Success**. arm64 native code ran under the image's ARM→x86 translation (`ro.product.cpu.abilist = x86_64,arm64-v8a`).
* Boundaries respected: no TLS interception, no certificate-pinning bypass, no login, no purchase. The paywall was closed with the app's own "Dismiss" control (normal free-tier path).
* Test media: a synthetic 3000×1500 PNG pattern generated locally (`test-pattern-3000x1500.png`). No real photos were used.

Raw evidence in this folder: `logcat-full.txt` (79k lines), `meminfo-editor.txt`, `gfxinfo-editor.txt`, `viewtree-editor-{1slide,2slides,image}.txt` (`dumpsys activity top`), screenshots `02…11-*.png`, exported slides in `export-output/`.

## Observed flow

1. Cold start: splash, `am start -W` hit its 10.7 s wait cap under emulation (`Status: timeout`; not representative of a phone).
2. Onboarding (Compose): "Which features…" interests (Seamless carousels, Edit photos, Designer fonts, Photo collages, Templates, Filters, Remove background, 10+ photos posts, Panorama posts) → post styles → 4 feature pages → **paywall** ("WELCOME OFFER"). Matches serializers `onboarding.*`, `OnBoardingInterests`, `PaywallSource.Onboarding`.
3. Home (Compose): banner carousel, "Fall Collection" templates with metadata "Portrait · N photos · N slides", bottom nav Home / Templates / **+** / Projects / More.
4. **+** → "New Project" sheet: 4:5 Portrait, 3:4 Portrait, 9:16 Story, 1:1 Square.
5. Editor (`EditorActivity`): second paywall (adds "Ad-free experience") → dismissed. Toolbar: Background, Layers, +, Ratio, Slides. Top: Back, Undo, Redo, ⋯, Export.
6. Slides tool: sub-editor with **its own undo/redo + ✓/✕**. "+" opens "New Slide": Blank or slide templates (free and crown-marked premium).
7. "+" New Layer: Image, Video (premium), Text, Sticker, Frame, Grid, Shape.
8. Image → **system Photo Picker** (`com.android.providers.media.photopicker`). The app needs no storage permission for this.
9. Selected image toolbar: Replace, Position, Crop, Style, BG Tools (New), Save Sticker, Duplicate, Clear, Delete. On-canvas chrome: delete/duplicate/lock pill, 4 corner handles, edge handles, rotate handle.
   * Style = Opacity, Corner, Shadow, Border. Crop = aspect presets (1:1, 2:3, 3:4, 4:3, 4:5, 9:16, 16:9) + Rotate. Double-tap opens Crop.
10. Export → `PreviewActivity`: destinations Camera Roll / Instagram / TikTok / More. **Export Settings: 1×/2×/3×** with live size estimate.

## Static vs runtime comparison

| Claim (static) | Runtime observation | Result |
|---|---|---|
| Editor canvas is a View-based `CanvasView` inside `CanvasZoomLayout` → `CanvasContentLayout` | `dumpsys activity top`: `CanvasZoomLayout{0,0-1080,2400 id/horizontalScrollView}` › `CanvasContentLayout{1646×1450}` › `CanvasView{1080×1350 id/canvasView}` | **CONFIRMED** |
| Canvas width = `panels × 1080`, height = `1080 × ratio` | 1 slide 4:5 → **1080×1350**. 2 slides → **2160×1350** | **CONFIRMED** |
| Seam guide lines drawn at `i·1080` (`dispatchDraw`) | Vertical line visible at the slide boundary (`06`/`11` screenshots) | **CONFIRMED** |
| Ratio table contains 1.25, 1.333, 1.778, 1.0 | Picker offers 4:5, 3:4, 9:16, 1:1 | **CONFIRMED** (subset exposed at creation) |
| Item types `canvasImageView`, `textView`, `gridView`, `frameView`, `shapeView`, `videoView` | New-Layer menu: Image, Text, Grid, Frame, Shape, Video, Sticker | **CONFIRMED** |
| Image item class `re1` with crop container `lc1` | Live tree: `re1{2000×1000}` › `lc1` › `ImageView` + 4× `ma2` handles (146 px) + per-item `ComposeView` | **CONFIRMED** (item views are hybrid View + Compose overlay) |
| Editor chrome Compose over Views | Top-level `ComposeView{1080×2400}` sibling of `CanvasZoomLayout` | **CONFIRMED** |
| `CanvasStyle{Opacity, CornerRadius, Shadow, Border, …}` | Style sheet: Opacity, Corner, Shadow, Border | **CONFIRMED** |
| Branch history for sub-editors (`BranchEntry`) | Slides sub-editor has independent undo/redo and commit/cancel | **CONSISTENT** |
| History is in-memory only | After leaving and reopening the project, undo/redo are disabled | **CONFIRMED** |
| Autosave on `onPause` to Room `ProjectData` + thumbnail | Back to home → project in Projects tab with rendered thumbnail. Reopen restores layout | **CONFIRMED** (DB file unreadable: app not debuggable, no root) |
| Export: `MediaStore` `Pictures/`, JPEG, name `{prefix}-{ts}-{0}{i}` | `MyImage-1795691635-00.jpg`, `-01.jpg`, `image/jpeg`, `Pictures/`, 1080×1350. Timestamp = **Unix seconds** | **CONFIRMED** (prefix = `MyImage`) |
| Seamless slicing: seam-crossing item drawn in both slides | Image dragged over the seam → slide 0 content x∈[697,1080], slide 1 x∈[0,341], identical y∈[49,411]. Width 724 px ≈ original 722. Mean \|ΔRGB\| between col 1079 and col 0 = **2.76** vs **16.5** for adjacent in-slide columns | **CONFIRMED**: pixel-continuous slices |
| Fixed 1080 export | Export Settings offers 1×/2×/3× (2160×2700, 3240×4050) | **CORRECTED** in Phase 3 |
| JPEG size probe in `tc1` | "Export size: ~N MB" shown live | **CONFIRMED** purpose |
| HWUI hardware rendering | `gfxinfo`: `Pipeline=Skia (OpenGL)` | **CONFIRMED** |
| WebGPU photo pipeline | No WebGPU/Dawn log lines. No filter/adjust tool reached in the session (entry point not found within the free flow explored) | **NOT EXERCISED**: runtime UNKNOWN |
| ML Kit subject segmentation | BG Tools selection was lost before the sheet opened. No segmentation log lines | **NOT EXERCISED**: runtime UNKNOWN |

## Resource usage (emulator, editor with 2 slides + 1 image)

From `meminfo-editor.txt`: TOTAL PSS ≈ 290 MB, RSS ≈ 471 MB, Native heap ≈ 86 MB, Java heap ≈ 32 MB, 175 Views, 3 Activities, 2 WebViews (ad SDKs). `gfxinfo`: 2,892 frames, p50 30 ms, p90 65 ms. These timings are dominated by emulation and ARM translation, so they **are not representative of device performance**.

## Network (passive, hostname level only)

No proxy or TLS interception was used, and Android 14 blocks reading `/proc/net` for app UIDs, so attribution is limited to hostnames that appear in logcat. Many of these come from Google Play services and not from SCRL:
`play.googleapis.com`, `www.gstatic.com`, `firebaselogging(-pa).googleapis.com`, `googleads.g.doubleclick.net`, **`api.revenuecat.com`** (subscription status), `storage.googleapis.com`.
SCRL's own API hosts from static analysis (`scrl-b1a8adb5c60d.herokuapp.com/api/v1/…`, `api-web.scrl.com`, `scrl.com/api/v1/get-shared-template`) did not appear in logs. Template/thumbnail fetches did not log URLs. Request-level traffic remains **UNKNOWN** by design.

## Limitations

* x86_64 emulator with ARM translation. GPU paths (Dawn/Vulkan) may behave differently from a physical arm64 device.
* Free tier only. Premium features (video, premium templates) are not exercised.
* App data (Room DB, JSON blob) not inspectable without a debuggable build or root, which were deliberately not used.
