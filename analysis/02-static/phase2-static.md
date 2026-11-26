# Phase 2: Static Reverse Engineering

Tools: JADX 1.5.7 (`analysis/02-static/jadx`), APKTool 3.0.3 (`analysis/02-static/apktool`, resources only), REA 6.10.1, Python string/serializer scanners.
Raw evidence files in this folder: `serial-names.txt`, `serializer-fields.json`, `tostring-names.txt`, `native-jni-exports.txt`, `native-rust-crates.txt`, `deps-androidx-versions.txt`.

## 1. Verdict: framework

**Native Android in Kotlin. Not Flutter. Not React Native.** VERIFIED.

| Evidence | Finding |
|---|---|
| No `libflutter.so` or `libapp.so`. No `index.android.bundle` or Hermes | not Flutter or RN |
| `META-INF/kotlin-stdlib.kotlin_module`, Kotlin `@Metadata` on kept classes | Kotlin |
| `assets/composeResources/…`, `org.jetbrains.compose.resources.AndroidContextProvider` provider | Compose Multiplatform resources |
| Package `com.scrl.shared.*` (domain, font, image) next to `com.appostrophe.scrl.*` | Kotlin Multiplatform shared module (INFERRED: probably shared with an iOS/web client) |
| `androidx.room3:room3-runtime 3.0.3` + `sqlite-bundled`, `io.ktor.client`, Koin | KMP-friendly persistence, networking, DI |
| `res/layout/activity_editor.xml` uses `CanvasZoomLayout` → `CanvasContentLayout` → `CanvasView` + `SelectionView` | **The editor canvas is classic Android View-based**, not Compose |
| `androidx.compose.*` 1.12.1, Material3 1.5.0-alpha08, `navigation3` 1.2.0, `ui-viewbinding` | Compose for app shell, home, templates, paywall, sheets (INFERRED from libraries + nav route serializers) |

## 2. AndroidManifest (app-owned components). VERIFIED

| Component | Role |
|---|---|
| `com.appostrophe.scrl.SCRLApplication` | Application. Koin start, `onTrimMemory` cache flush |
| `MainActivity` (extends ComponentActivity) | Launcher. Compose shell (home, template explorer, saved projects, settings) |
| `ui.editor.EditorActivity` | Editor (6,172 decompiled lines). View-based canvas |
| `ui.editor.preview.PreviewActivity` | Swipe preview of slides (`HorizontalPager` custom ViewGroup) |
| `lib.notification.ScrlFirebaseMessagingService` | FCM push |
| `lib.alarm.AlarmReceiver`, `AlarmBootReceiver` | local reminder notifications |
| `utils.MyFileProvider` | share/export URIs |
| `com.revenuecat.purchases.*`, `com.android.billingclient.*` | subscriptions (RevenueCat over Play Billing) |

Flags: `largeHeap="true"`, `hardwareAccelerated="true"`. VERIFIED.

## 3. DEX inventory

| DEX | Size |
|---|---|
| classes.dex … classes5.dex | 10.8 MB, 9.1 MB, 10.4 MB, 6.7 MB, 0.2 MB |
| assets/audience_network/classes.dex | 5.5 MB (Meta Audience Network, loaded dynamically by that SDK) |

JADX output: **14,672 classes flattened into `defpackage`** (R8 repackaging) and 31 app classes keeping their names (manifest/XML-referenced). VERIFIED.

## 4. Native libraries (arm64-v8a). VERIFIED from JNI symbols and embedded Rust paths

| Library | Identity | Used by app for |
|---|---|---|
| `libwebgpu_c_bundled.so` (5.9 MB) | **Jetpack `androidx.webgpu`** over Google **Dawn** (`dawn_build_metadata.json` commit `4b959fbe…`), contains SkSL/Tint strings | GPU photo adjustments, LUT filters, blur, borders (compute shaders) |
| `libaire.so` / `libaire_filters.so` | **Aire** (awxkee, Rust): 100+ filters (CLAHE, blurs, tone-mapping, warp …), crates `pic-scale`, `colorutils-rs`, `fast_morphology` | **only `Aire.scale(…, Lanczos3, SRGB)`** is referenced by app code (1 call site in image loader `l65`) |
| `libcoder.so` (10 MB) | **avif-coder** (`com.radzivon.bartoshyk.avif.coder.Coder`), Rust crates `hpvca`/`hpvcd` (HEVC), `gainforge` (HDR tonemap) | HEIC/AVIF decode of user photos |
| `libav*.so`, `libsw*.so`, `libdav1d.so`, `libjni*.so` (JavaCPP/bytedeco) | **FFmpeg** | video slides. `RenderData` builds FFmpeg filter strings |
| `libjnibridge.so` | **ffmpegkmp** (`io.github.aftrolle.ffmpegkmp`) | KMP FFmpeg bindings (encoder configs, decoded frames) |
| `libsqliteJni.so` | AndroidX bundled SQLite | Room3 |
| `libandroidx.graphics.path.so` | androidx.graphics-path | shape path iteration |
| `libapminsight*`, `libtt_ugen_layout`, `libnms`, `libpglarmor`, `libbuffer_pgl`, `libfile_lock_pgl`, `libapplovin-native-crash-reporter` | ByteDance/Pangle and AppLovin ad SDKs | ads, not editor |

## 5. Assets (editor-relevant). VERIFIED

* **16 WGSL compute shaders + Slang-style JSON reflection** (`SV_DISPATCHTHREADID`, `descriptorTableSlot`, `threadGroupSize`): `adjustments.{color_controls,color_matrix,grain,highlights,shadows,vibrance}`, `blur.{rotate,reduce,narrow,upsample_rotate_back}`, `borders.{jfa_seed,jfa_step,border_generate}`, `lut.lut_map`, `sharpen.sharpen`, `conversions.to_rgba8`. INFERRED: authored in Slang and cross-compiled to WGSL.
* **20 LUT PNGs** (`cin52`, `film13`, `vintage22`, …, `bwlut`) for colour filters. Proprietary assets: not reproduced.
* **26 grid layouts** `assets/grids/grid-json-*.json` (2-, 3-, 4-slot …) using anchor/percent geometry (see Phase 3 §6).
* `assets/template/*` = Pangle ad-creative templates (not editor templates). Editor templates are fetched from the backend (INFERRED from `repo.template.api.model.*`).
* `composeResources/foundation/drawable` (380 files): UI icons.

## 6. Third-party dependencies (grouped). VERIFIED by package presence

* **UI**: Compose, Material3, Navigation3, Lottie-for-Compose (`io.github.alexzhirkevich.compottie`), ZoomLayout (`com.otaliastudios.zoom`/`opengl`), AndroidSVG (`com.caverock`), BannerViewPager (`com.zhpan`), Material Components.
* **Images/video**: Coil3, Picasso, Aire, avif-coder, FFmpeg/JavaCPP, ffmpegkmp, ExoPlayer (Media3) for video items, ML Kit Subject Segmentation (Play Services, model not bundled).
* **Data**: Room3, DataStore Preferences, kotlinx.serialization (JSON), Ktor client, OkHttp, Arrow (`arrow.*`).
* **DI**: Koin. **Logging**: Kermit-style logger (`"save triggered"` log tag via `np6`), INFERRED.
* **Monetisation/analytics**: RevenueCat, Play Billing, AdMob, AppLovin MAX, Pangle, Mintegral, InMobi, Meta Audience Network, AppsFlyer, TikTok events, Firebase (Analytics, Messaging, Perf, Remote Config, In-App Messaging), Play Integrity, Play Review, In-app update.

## 7. Obfuscation and limitations

| Aspect | Status |
|---|---|
| R8 minification + repackaging into `defpackage`, class merging (e.g. `ms7` merges unrelated classes with a byte discriminator) | VERIFIED |
| Kotlin `@Metadata` stripped on obfuscated classes, **kept on manifest/XML-referenced classes** (property names of `CanvasZoomLayout`, `RenderableSlide`, `RenderData`) | VERIFIED |
| **kotlinx.serialization serial names and field names survive** → full domain schema recovered (195 descriptors) | VERIFIED |
| **data-class `toString()` text survives** → 707 original class names (e.g. `BranchEntry`, `Session`, `SavedProjectData`) | VERIFIED |
| Some methods fail to decompile (`Method not decompiled`, coroutine state machines) | VERIFIED. Limits exact control-flow recovery |
| No `mapping.txt` | names inside method bodies remain obfuscated |
| No native code deep-dived in Ghidra; libraries identified by symbols/crate paths (open-source projects) | sufficient for architecture. Internals UNKNOWN |

## 8. Component map (app-owned)

See `../05-architecture/architecture.md` §1–2 for diagrams. Obfuscated name → role (VERIFIED by type string or toString):

| Obf. | Role | Evidence |
|---|---|---|
| `io3` | Editor ViewModel (`MutableStateFlow<lm3>`) | `EditorActivity.f0()` return type, undo/redo calls |
| `lm3` | Editor UI state (copy-on-write data class) | `lm3.b(...)` copy in `io3` |
| `ly7` | History manager (canUndo/canRedo flows) | `ky7` coroutine, `BranchEntry`, `Session` |
| `xz9` | `SavedProjectData` | toString + serializer `vz9` |
| `vlb` → `rf1` | FrameLayout base → canvas item base | `extends` chain |
| `ylb` | `templateBoundingView` (masked photo container) | `new ue1("templateBoundingView")` |
| `lf1`/`re1` | image item / `canvasImageView` | same |
| `pi1` | `videoView` (ExoPlayer + TextureView) | same |
| `ei1` | `textView` (CustomEditText + TextBackgroundView) | same |
| `cz4` / `vy4` | `gridView` / `gridSlotView` | same |
| `zp4` | `frameView` | same |
| `df1`, `ag1` | `shapeView` (shape / line, INFERRED split) | same |
| `nqb` | `templateImageView` (static template art overlay) | same |
| `on9` | two-finger rotation detector (`atan2`) | API use |
| `ln9` | rotate/scale drag handle (`hypot`) | API use |
| `ud1` | slide segmentation + render orchestration | `new RenderableSlide(...)` |
| `tc1` | per-slide bitmap rasterisation, JPEG size probe | `Bitmap.createBitmap(panelW, panelH)` |
| `h57` | MediaStore/File writer | `MediaStore` insert, compress |
| `v56` | WebGPU shader/pipeline cache | `.wgsl` + `.json` load, `createComputePipelineAsync` |
| `ta`/`ra` | adjustment → shader mapping | shader name switch |
| `l50`/`hdd` | Room schema / DAO SQL | `CREATE TABLE`, `INSERT OR REPLACE` |
