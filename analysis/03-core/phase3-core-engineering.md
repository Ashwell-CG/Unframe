# Phase 3: Core Engineering Analysis

Paths are relative to `analysis/02-static/jadx/sources/`. App classes keep their names. `defpackage/*` names are R8-obfuscated, and roles were established in Phase 2 §8.
No proprietary source is reproduced here. Behaviour is described in prose and in independently written pseudocode (`../05-architecture/architecture.md`).

## Summary table

| Topic | Implementation | Status |
|---|---|---|
| Continuous canvas | One `CanvasView` (FrameLayout) of size `panels·1080 × ratio·1080` in a ZoomLayout viewport | VERIFIED |
| Seamless carousel | Slice the continuous canvas into `panels` rects 1080 px wide; items crossing a seam are drawn into both slides | VERIFIED |
| Transforms/cropping | Android View properties (translation/scale/rotation/flip) + per-item crop rect; container masks for in-frame photo | VERIFIED (mechanism) / INFERRED (crop UI detail) |
| Gestures | Custom multi-touch in `CanvasZoomLayout` (pan/scale/rotate/two-finger callbacks) + `on9` rotation + `ln9` handle | VERIFIED |
| Layers | Z-order = child order of `CanvasView`. Item types are View subclasses. Nested containers (grid → slot → photo) | VERIFIED |
| Templates | Remote JSON (`repo.template.api.model.*`) → `TemplateData` → views. Static art via `templateImageView` | VERIFIED (schema) / INFERRED (fetch flow) |
| Masks/clipping | `saveLayer` + `PorterDuff DST_IN` alpha masks, `clipPath` rounded corners, `Path.Op` booleans for shapes | VERIFIED |
| Typography | `CustomEditText` (EditText/StaticLayout) + span ranges + `TextBackgroundView` per-line backgrounds. Remote font catalogue | VERIFIED |
| Undo/redo | Snapshot (memento) stack of `SavedProjectData` with nested branches. Separate step sessions for sub-editors | VERIFIED |
| GPU | Jetpack WebGPU (Dawn) compute shaders for photo adjustments/filters/blur/borders. Canvas itself uses the HWUI hardware View pipeline | VERIFIED |
| Export | Per slide: `ARGB_8888` bitmap `panelW×panelH` → draw background + intersecting items → JPEG q100 → MediaStore `Pictures/`. Video slides via FFmpeg | VERIFIED |
| Persistence/autosave | Room3 `ProjectData` row with project JSON blob. Save on `onPause` + 22 edit-path call sites | VERIFIED |
| Memory/perf | `largeHeap`, sampled decode, Lanczos downscale (Aire), cache trim on `onTrimMemory`, pipeline cache | VERIFIED |

---

## 1. Continuous canvas editor

* `res/layout/activity_editor.xml`: `CanvasZoomLayout` › `CanvasContentLayout` › `CanvasView` + sibling `SelectionView`. VERIFIED.
* `CanvasZoomLayout` extends `oy9` → `gad`, which extends `FrameLayout` and uses `com.otaliastudios.zoom.R` styleables. That makes it a subclass of the **otaliastudios ZoomLayout** viewport (pan/zoom of the whole canvas). VERIFIED.
* `CanvasView` fields `ratio: String` (default `"portrait"`) and `panels: Int` (default 1, `SavedProjectData` default 4). Setting the ratio resizes the view to `(panels·1080, factor·1080)` (`CanvasView.java` ≈ line 1491: `qp9.h(this, (int)(i*1080f), (int)(f*1080f))`). VERIFIED.
* Ratio factors (height/width, from the switch in `CanvasView`): 1.25 (4:5 portrait), 1.7778 (9:16), 0.5236, 1.0 (square), 1.5, 0.6667, 1.3333, 0.75, 0.8, 1.2, 0.5625 (16:9). VERIFIED values. The string→index mapping is via `iz9.p(ratio)` (INFERRED names).
* **Logical coordinate unit = 1 panel = 1080 px**, independent of screen density. The ZoomLayout scales it to the screen. VERIFIED (`rect.centerX()/1080f`, seam lines at `i*1080f`).
* `dispatchDraw` overlays seam guide lines at each `i·1080` plus 1-device-pixel edge lines when guides are enabled. VERIFIED.
* Slide reorder `CanvasView.N(from,to)`: validates indices, then shifts every root item belonging to the moved panel by `(to−from)·1080` and neighbours by ∓1080. VERIFIED (method head). Per-item body partly not decompiled.
* Panel of an item = `clamp(floor(hitRect.centerX/1080), 0, panels−1)` (`CanvasView.H`). VERIFIED.
* Editor auto-scroll snaps to panel boundaries: `ceil(max(0, −panX − padding − f)/1080)·1080` (`EditorActivity` ≈ line 738). VERIFIED.

## 2. Seamless Instagram carousel generation and segmentation

Located in `defpackage/ud1.java` (around `new RenderableSlide(...)`, line ≈2172). VERIFIED:

1. `slideRect = Rect(0, 0, panelWidth, panelHeight)`.
2. For each root canvas item, compute its hit rect. If its parent is a masking container (`ylb`), intersect with the container rect.
3. **Video items only**: if an edge lies within **3 px** of the slide edge, nudge it 3 px away. This avoids 1–2 px slivers being encoded as a separate video overlay.
4. If `Rect.intersects(slideRect, itemRect)` and the parent is `CanvasView` → add to the slide's `rootCanvasItems`. For videos, track `max(durationMs)`.
5. Emit `RenderableSlide(rootCanvasItems, panelIndex, panelWidth, panelHeight, isVideo, videoDurationMs?)`. Then `slideRect.offset(panelWidth, 0)` and continue.

The seamless effect comes from geometry. An item overlapping a seam is a member of both slides. Each slide is rendered by translating the canvas by `−panelIndex·panelWidth`, so each JPEG contains exactly its part of the item. Adjacent posts line up pixel-perfectly because both are cut from one coordinate space. VERIFIED (membership), INFERRED (translation step: the per-item draw sits in non-decompiled coroutine bodies, but `RenderData` carries `panelIndex`/`panelWidth` into `ug9.a(...)`).

`RenderableSlide` (kept class) fields: `rootCanvasItems: List<rf1>`, `panelIndex`, `panelWidth`, `panelHeight`, `isVideo`, `videoDurationMs`. VERIFIED.

## 3. Image transformations and cropping

* Items are Views. Transforms use `setTranslationX/Y`, `setScaleX/Y`, `setRotation`, flip flags (`rf1`, `ylb`). Rendering for export uses `canvas.translate(left, top)` + `canvas.concat(item.getMatrix())` + `clipRect` (`CanvasView` ≈ 2080–2090). VERIFIED.
* Serialised per item (`CanvasItemViewData` `ee1` ctor in `re1`): translationX/Y, rotation, scaleX, width/height, sourceUri, flags. Grid item data `CanvasGridItemViewData{x,y,rotation,scale,width,height,flipX,flipY,spacing,inset,borderWidth,borderColor,cornerRadius,opacity,isLocked,aspectRatioLocked}`. VERIFIED.
* In-frame photo placement in templates uses an iOS-style model: `TemplateItemDataViewModel{bounds, transform, savedContentOffset, savedZoomScale, contentMode, mask, …}`. VERIFIED schema. INFERRED: the iOS app and the server share the template format (UIKit names).
* Export crop maths (`RenderData`, kept): `cropRect`, `crop`, `performChildCrop`, `parentRotation`, `childRotation`, `flipHorizontal/Vertical`, `scale`, `tbvWidth/Height` (template-bounding-view size), `videoPanX/Y`. For video it emits FFmpeg filter strings (`getCropFilter`, `getContentScaleFilter`, `getContentRotationFilter`, `getChildCropFilter`, `getChildFlips`). VERIFIED.
* Crop UI: `cropView` with `setContentChromeVisuals` in `EditorActivity`. Details UNKNOWN.

## 4. Gesture recognition

* `CanvasZoomLayout` (Kotlin metadata kept) exposes callbacks: `scaleStarted(x,y)`, `scaleChanged(f)`, `scaleEnded`, `rotationStarted/Changed(deg)/Ended`, `panStarted(x,y)`, `panChanged(dx,dy)`, `panEnded`, `panClaimed`, `twoFingerChanged(…)`, `tapListener`. It also holds `selectionView`, `onScreenControlView (eu7)`, `rotateHandleView (ln9)`, `canvasMovableView (rf1)`, `gesturesActivated`, `lastPanLocation`. VERIFIED.
* Routing: `dispatchTouchEvent` checks `pointerCount > 1`. With an item selected, the gesture goes to the item (`canvasMovableView`). Otherwise it goes to the ZoomLayout viewport. INFERRED from structure + `setItemSelected`.
* `on9`: custom rotation detector using `atan2` of the two-pointer vector. `ln9`: corner handle using `hypot` (distance → scale, angle → rotation). VERIFIED (API use).
* No `ScaleGestureDetector` in the canvas classes. Scale is computed manually. INFERRED (absent in grep of canvas classes).

## 5. Layer management

* Z-order = child index in `CanvasView` (`canvasItems` ArrayList). The save path iterates `getTemplateBoundingViewItems()`, `getCanvasOverlayItems()`, `getCanvasVideoViewItems()`. VERIFIED.
* Item types (string discriminator in `ue1`): `canvasImageView`, `templateBoundingView`, `templateImageView`, `textView`, `videoView`, `gridView`, `gridSlotView`, `frameView`, `shapeView`. VERIFIED.
* Hierarchy: `vlb(FrameLayout)` → `rf1` (item base) → `ylb` (masked container) → `lf1` (image) → `re1`/`pi1`. `rf1` → `ei1` (text), `cz4` (grid), `zp4` (frame), `df1`/`ag1` (shape/line). `ylb` → `vy4` (grid slot). VERIFIED.
* Per-item flags: `isLocked`, `isOverlay`, `isWatermark`, `is_premium`. VERIFIED (schema).
* Newer KMP model `com.scrl.shared.domain`: `Project{canvases, assets, schemaVersion}`, `Canvas{root, nodes, background}`, `NodeId`, `OrderKey` (fractional ordering key), polymorphic `Node` with 16 subtypes. Common fields: geometry, opacity, shadow, fill, flags, children, name. Plus `Keyframe{duration, easing}`, `Track{keyframes}`, `Easing{x1,y1,x2,y2}` (cubic-bezier), `Mask{asset, rect, inverted, flipX, flipY, opacity}`, `layout.{Formula, Variable, Measure, Bound}`. VERIFIED schema. INFERRED: next-generation, animation-capable cross-platform document model (only 6 classes reference `Project`, so it is not yet the main editor's runtime model).

## 6. Template rendering

* Templates arrive as JSON (`ApiTemplateData`, `ApiTemplateItem`, `ApiTemplateSection`, `ApiCategories`, `ApiPagination`), are mapped to `TemplateData{template, numberOfPanels, size, items, isEditable, pattern}`, then instantiated as item views. VERIFIED schema.
* Grid templates (`assets/grids/*.json`): `movable_anchors[{anchor_id, moving_direction_x/y, starting_percentual_x/y, x/y_position_relative_to_slot{slot_id, share_of_slot}}]` + `grid_slots[{slot_id, corners{top_left…{x_anchor_id,y_anchor_id}}, row_ids, column_ids, width_percent, height_percent, background_color}]`. Slots are quads defined by shared anchors. Dragging an anchor resizes every slot that references it. VERIFIED (asset content, field names). These are proprietary files: structure is described, content not copied.
* Remote catalogues: `repo.template.api`, `repo.sticker`, `repo.shape`, `repo.frame`, `shared.font.api`. VERIFIED (serial names).

## 7. Image masks and clipping

* `ylb` (templateBoundingView): 2× `saveLayer`, `PorterDuff.Mode.DST_IN` (alpha mask), `CLEAR`, `clipPath`. That is: offscreen layer → draw photo → draw mask with `DST_IN` → restore. VERIFIED (API use).
* `lf1`: `clipPath` ×2 (rounded corners / shape clip), `SRC_IN` (tint/colour overlay). `lx9` (shape renderer): `Path.Op.INTERSECT/UNION`, `DST_IN`, 4× `saveLayer`. VERIFIED.
* Export overlays: `RenderableCornerMask`, `RenderableBorderOverlay` (kept classes) for video composition. VERIFIED.
* Cut-out: ML Kit Subject Segmentation (`play-services-mlkit-subject-segmentation`) + manual erase brush with its own undo/redo (`vw3`: `manual_erase_tool_option` undo/redo). Analytics keys: `cut_out`, `erase`, `remove_background`. VERIFIED.
* Sticker/cut-out outlines: GPU Jump-Flood distance field (`borders.jfa_seed → jfa_step ×log2(N) → border_generate`). VERIFIED (shader names + `nx0`/`qx0` sequencing).

## 8. Typography and text rendering

* `ei1` (textView) composes `CustomEditText` (kept, extends EditText → Android `Layout`/`StaticLayout`) and `TextBackgroundView` (kept, 743 lines: per-line rounded "highlight" backgrounds). VERIFIED.
* Model: `CanvasTextViewItemData{alignment, fontType, textStyleRanges, textAlignment{widthMode, horizontalAlignment, heightMode}, lineHeight, fontId, textBackgroundSettings{isEnabled, mode, cornerRadius, padding, shadowSettings}, shadowSettings, linearMetrics}` and `TextStyleRange{start, strikethrough, textSizePx, textColor, letterSpacing, fontId, shadow}`. This is a span-run model. VERIFIED.
* Fonts: remote catalogue `ApiFontFamily{family_name, display_name, thumbnail_image_url, is_premium, variants[{id, file_url, weight, is_italic}]}`, cached on disk (`CatalogDiskCache{fetched_at_millis, families}`). VERIFIED.

## 9. Undo and redo

* `EditorActivity` undo button → `io3.w0()`, redo → `io3.d0()`. Both launch a coroutine on history manager `ly7`. VERIFIED.
* `ly7` keeps `canUndo`, `canRedo`, `hasBranch` StateFlows. Main stack: `LinkedList<SavedProjectData>` + cursor (`ms7.b` size, `ms7.c` index). Undo/redo picks the neighbouring snapshot and posts `UpdatedProjectStateEvent(snapshot)`. The activity rebuilds the canvas from that snapshot. VERIFIED.
* **Branches**: an `ArrayDeque<BranchEntry(stateAtOpen: SavedProjectData, stack)>`. A sub-editor (e.g. text or photo edit) opens a branch with its own stack. INFERRED: closing it commits or discards relative to `stateAtOpen`.
* **Sessions**: `Session(steps: List<c45>, index)` replaying `Undo(step)` / `Redo(step)` events. This is command-style for in-place tools. Photo editor reports `PhotoEditorHistoryStatus(canUndo, canRedo)` and `OnPhotoEditorUndo(pendingEdit)`. Event `OnHistoryStep(step, budget)` suggests a bounded history budget. VERIFIED names, INFERRED semantics.

## 10. GPU acceleration

* Canvas: Android HWUI (hardware-accelerated View/RenderNode pipeline, `hardwareAccelerated=true`). No custom GL/Vulkan canvas renderer for the editor. VERIFIED (absence of GL in editor classes, presence of View transforms).
* Photo pipeline: **Jetpack WebGPU on Dawn** (`androidx.webgpu.GPUDevice`). `v56` loads `<name>.wgsl` + `<name>.json` (reflection), `createShaderModule(GPUShaderSourceWGSL)`, `createComputePipelineAsync`, and caches pipelines in `LinkedHashMap` keyed by entry point. Requires 2D workgroups. Uploads via `queue.writeTexture`. VERIFIED.
* Adjustment → kernel (`ta`/`ra`): exposure/tint/temperature → `color_matrix`; brightness/contrast/saturation → `color_controls`; highlights, shadows, grain, vibrance, sharpen → own kernels; blur(intensity, angle) → 4-pass `rotate → reduce → narrow → upsample_rotate_back` (directional blur at arbitrary angle via rotate-to-axis). Filters → `lut.lut_map` with `strength` clamped to [0,1] (`w35`). VERIFIED.
* OpenGL is present only in libraries (ZoomLayout `opengl`, ExoPlayer, ad SDKs). VERIFIED (file attribution).

## 11. High-resolution image export

* Resolution: base **1080 px per panel width**, height `1080·ratioFactor` (e.g. 1080×1350 for 4:5). The export screen offers a **1×/2×/3× multiplier** (1080×1350 / 2160×2700 / 3240×4050), free tier. VERIFIED (static 1080 unit + runtime "Export Settings" sheet, Phase 4). Correction: an earlier static-only reading assumed a fixed 1080 output.
* Per slide (`tc1` case 0): `Bitmap.createBitmap(panelW, panelH, ARGB_8888)` → `Canvas` → background drawable `setBounds(0,0,panelW,panelH)` → draw items. VERIFIED.
* Size probe (`tc1` case 2): each slide bitmap is JPEG-compressed at q=100 into a counting stream to get the byte size. This drives the "Export size: ~N MB" estimate in Export Settings. VERIFIED at runtime.
* Write (`h57`): `MediaStore.Images` (or `Video`) insert with `_display_name = "{prefix}-{timestampMs}-{0?}{index}"` (index zero-padded below 10, so gallery order matches carousel order), `relative_path = Pictures`, JPEG q=100. Internal files (thumbnails/stickers) are PNG q=100 under `filesDir`. VERIFIED.
* `exported_project` table logs `{templateId, photoCount, panelCount, canvasWith, canvasHeight, isTemplate, exportedAt}`. VERIFIED.
* Video slides: FFmpeg (JavaCPP + ffmpegkmp) with crop/scale/rotate filter strings from `RenderData`, corner-mask and border overlays. VERIFIED (classes/strings). Exact filter graph UNKNOWN.

## 12. Project persistence and autosaving

* Room3 DB `AppRoomDatabase` tables (VERIFIED, `l50`):
  * `ProjectData(id PK autoinc, createdAt, modifiedAt, thumbnailUri TEXT, projectData TEXT)`: **whole project as one serialised `SavedProjectData` JSON blob**.
  * `recent_templates`, `shared_templates`, `favorite_templates` `(id, templateId, addedAt)`.
  * `exported_project(id, templateId, photoCount, panelCount, canvasWith, canvasHeight, isTemplate, exportedAt)`.
  * `saved_stickers(id, fileName, width, height, createdAt)`, `unique_events(key, event)`.
* Upsert: `INSERT OR REPLACE INTO ProjectData … VALUES (nullif(?,0),…)`. VERIFIED.
* `SavedProjectData{ratio, panels, background, items: CanvasItemDataList, template, templateId, templatePack, isEditable, patternUrl}`. VERIFIED.
* **Save trigger**: `EditorActivity.p1()` logs `"save triggered"`, skips when there is no project or a blocking flag is set, then **walks the live View tree under a lock** (`synchronized(ue1.class)`). Each root item serialises itself (`item.e()` → `ue1`). The result is persisted. Called from `onPause` and 22 other call sites (edit-commit lambdas in `mg3`, `kh3`, `kg3`, `hg3`, …). VERIFIED call sites. INFERRED that these are post-edit commits.
* Media referenced by URI/local file (`MediaUrl{remote_url, save_as}`, `sourceUri`), not embedded. Thumbnail stored as a file URI. VERIFIED schema.

## 13. Memory and performance optimisation

* `android:largeHeap="true"`. VERIFIED.
* Decoding: bounds-first decode + power-of-two `inSampleSize` (Coil/Picasso/loader paths), `ImageDecoder.setTargetSize` (`q4b`), HEIF/AVIF via Rust coder with `ScaleMode`/`ScalingQuality`. VERIFIED.
* High-quality downscale: Aire Lanczos3 in sRGB (`l65`, the image cache/loader with `LruCache`). VERIFIED.
* `SCRLApplication.onTrimMemory` clears image and memory caches. VERIFIED.
* GPU pipeline objects compiled async and cached. VERIFIED.
* Fixed 1080-unit canvas: memory per slide ≈ 1080×1350×4 B ≈ 5.8 MB. Slides render sequentially in coroutines (`Dispatchers.Default`/IO), so the full canvas never needs to be one giant bitmap. INFERRED from per-slide allocation.
* Video items pause their ExoPlayer in `onPause` and resume in `onResume`. VERIFIED.
