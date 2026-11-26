# Phase 5: Architecture Reconstruction

Diagrams 1–5 reconstruct **SCRL as observed** (evidence: Phase 2/3). Sections 6–9 are an **independent design** for a new app. They are informed by the observed architecture but are not copies of SCRL's schemas, code or assets.

---

## 1. System architecture (SCRL, reconstructed)

```mermaid
flowchart TB
  subgraph UI["UI layer"]
    MA["MainActivity (Compose, Navigation3)<br/>home · template explorer · saved projects · paywall"]
    EA["EditorActivity (Views)<br/>activity_editor.xml"]
    PA["PreviewActivity<br/>HorizontalPager"]
  end
  subgraph Editor["Editor core (Android Views)"]
    CZL["CanvasZoomLayout<br/>(otaliastudios ZoomLayout)<br/>gestures"]
    CV["CanvasView<br/>panels·1080 × ratio·1080"]
    SV["SelectionView / handles (ln9, eu7)"]
    ITEMS["Item views (rf1 subclasses)<br/>image · template-bounding · text · video · grid · slot · frame · shape"]
  end
  subgraph State["State / domain"]
    VM["EditorViewModel io3<br/>StateFlow<EditorUiState lm3>"]
    HIST["HistoryManager ly7<br/>snapshot stack + branches"]
    MODEL["SavedProjectData (kotlinx.serialization)"]
    SHARED["com.scrl.shared (KMP)<br/>Project/Canvas/Node, fonts, shader reflection"]
  end
  subgraph Engines["Engines"]
    GPU["WebGPU (androidx.webgpu / Dawn)<br/>WGSL compute: adjust · LUT · blur · JFA borders"]
    SEG["ML Kit Subject Segmentation"]
    DEC["Decoders: ImageDecoder · avif-coder (Rust) · Aire Lanczos"]
    VID["ExoPlayer (preview) · FFmpeg/ffmpegkmp (export)"]
    EXP["Export: ud1 segmentation → tc1 raster → h57 MediaStore"]
  end
  subgraph Data["Data"]
    ROOM["Room3 + bundled SQLite<br/>ProjectData(json) · templates · exports · stickers"]
    DS["DataStore prefs"]
    API["Ktor/OkHttp → Heroku REST api/v1 · scrl.com · Firebase"]
    RC["RevenueCat / Play Billing"]
  end
  MA -->|Intent| EA --> CZL --> CV --> ITEMS
  CZL --> SV
  EA <--> VM --> HIST
  VM --> MODEL
  ITEMS -->|serialize e()| MODEL --> ROOM
  ITEMS --> GPU & SEG & DEC & VID
  EA --> EXP --> VID
  EA --> PA
  MA --> API & RC & ROOM
  SHARED -.-> GPU
```

## 2. Component dependency graph (key classes)

```mermaid
graph LR
  EditorActivity --> io3[io3 EditorViewModel]
  EditorActivity --> CanvasZoomLayout --> CanvasView
  CanvasZoomLayout --> on9[on9 rotation detector]
  CanvasZoomLayout --> ln9[ln9 rotate/scale handle]
  CanvasZoomLayout --> SelectionView
  CanvasView --> rf1[rf1 CanvasItem]
  rf1 --> ylb[ylb templateBoundingView] --> lf1[lf1 image] --> re1[re1 canvasImageView]
  lf1 --> pi1[pi1 videoView/ExoPlayer]
  ylb --> vy4[vy4 gridSlotView]
  rf1 --> ei1[ei1 textView] --> CustomEditText & TextBackgroundView
  rf1 --> cz4[cz4 gridView] & zp4[zp4 frameView] & df1[df1/ag1 shapeView]
  io3 --> ly7[ly7 History] --> xz9[xz9 SavedProjectData]
  EditorActivity --> ud1[ud1 SlideRenderer] --> RenderableSlide & RenderData
  ud1 --> tc1[tc1 raster jobs] --> h57[h57 MediaStore writer]
  lf1 --> w35[w35 filter graph] --> v56[v56 WebGPU pipeline cache] --> ta[ta adjustment→kernel]
  EditorActivity --> l50[Room3 AppRoomDatabase]
```

## 3. Editor rendering pipeline (SCRL)

```mermaid
flowchart LR
  T[Touch] --> CZL[CanvasZoomLayout<br/>dispatchTouchEvent]
  CZL -->|no selection| VP[Viewport matrix<br/>ZoomLayout pan/zoom]
  CZL -->|item selected| IT[Item View props<br/>translation/scale/rotation]
  IT --> INV[invalidate → HWUI RenderNode]
  VP --> INV
  INV --> DL[Display list per View<br/>saveLayer + DST_IN masks, clipPath corners]
  PH[Photo edit change] --> WG[WebGPU compute chain<br/>adjust → LUT → blur → sharpen] --> BM[Processed bitmap] --> IT
  DL --> SCR[Screen]
  CV[CanvasView.dispatchDraw] --> SEAM[Seam guide lines at i·1080]
```

## 4. Data flow: open → edit → save → export (SCRL)

```mermaid
sequenceDiagram
  participant U as User
  participant M as MainActivity
  participant API as Template API
  participant E as EditorActivity
  participant VM as io3/ly7
  participant DB as Room3
  participant X as Exporter (ud1/tc1/h57)
  U->>M: pick template / saved project
  M->>API: GET template JSON (if remote)
  M->>E: Intent(project id / template)
  E->>DB: load ProjectData.projectData (JSON)
  E->>E: deserialize SavedProjectData → build item Views
  U->>E: gestures / tools
  E->>VM: commit edit → push snapshot
  E->>E: q1()/p1(): walk View tree → SavedProjectData
  E->>DB: INSERT OR REPLACE ProjectData
  U->>E: Undo
  VM-->>E: UpdatedProjectStateEvent(snapshot) → rebuild Views
  U->>E: Export
  E->>X: segment(panels) → RenderableSlide[]
  X->>X: per slide: ARGB_8888 panelW×panelH, draw bg + items
  X->>X: JPEG q100 (or FFmpeg for video slides)
  X-->>U: MediaStore Pictures/{prefix}-{ts}-{NN}
  X->>DB: exported_project row
```

## 5. Canvas coordinate system (SCRL, VERIFIED)

```
 world (logical) space, unit = px at export resolution
 x →  0        1080       2160       3240       4320   (panels = 4)
 y ↓  ┌──────────┬──────────┬──────────┬──────────┐
      │ panel 0  │ panel 1  │ panel 2  │ panel 3  │  H = 1080 × ratioFactor
      │      ┌───┼──┐       │          │          │  (4:5 → 1350, 1:1 → 1080, 9:16 → 1920)
      │      │ item │ ← spans seam: member of slides 0 and 1
      └──────┴───┴──┴───────┴──────────┴──────────┘
 panelOf(item)   = clamp(floor(item.hitRect.centerX / 1080), 0, panels-1)
 slideRect(i)    = [i·1080, (i+1)·1080) × [0, H)
 screen = ZoomLayout matrix (scale s, pan tx,ty) · world
 item local → world: View matrix  T(left+translationX, top+translationY) · R(rotation) · S(scaleX,scaleY) about pivot (center)
```

---

## 6. Independently designed template / project schema (for the new app)

Design goals: one document format for templates **and** projects. Resolution-independent. Explicit z-order. Plain JSON (versioned). No reliance on UI-toolkit names.

```jsonc
{
  "$schema": "https://example.invalid/carousel-doc/v1.json",
  "version": 1,
  "id": "doc_01J…",                     // ULID
  "canvas": {
    "slideCount": 4,
    "slideAspect": { "w": 4, "h": 5 },  // per-slide aspect
    "unit": "slideWidth",               // all geometry in fractions of one slide width
    "background": { "type": "solid", "color": "#FFFFFFFF" }
  },
  "assets": {
    "img_a": { "kind": "image", "uri": "file://…/a.heic", "w": 4032, "h": 3024, "sha256": "…" },
    "font_inter": { "kind": "font", "family": "Inter", "weight": 600, "uri": "…" },
    "lut_warm": { "kind": "lut3d", "size": 33, "uri": "…" }
  },
  "layers": [                                   // array order = z-order (bottom → top)
    {
      "id": "L1", "type": "frame", "name": "Hero photo",
      "transform": { "x": 0.70, "y": 0.10, "w": 1.60, "h": 1.00, "rotation": 0, "flipX": false },
      "clip": { "shape": "roundRect", "radius": 0.03 },
      "content": {
        "type": "image", "asset": "img_a",
        "fit": "cover", "offset": { "x": 0, "y": 0 }, "zoom": 1.15, "rotation": 0,
        "edits": [
          { "op": "exposure", "value": 0.2 },
          { "op": "lut", "asset": "lut_warm", "strength": 0.7 },
          { "op": "blur", "radius": 0.0 }
        ],
        "mask": { "asset": null, "invert": false }
      },
      "stroke": { "width": 0, "color": "#000000FF" },
      "shadow": null, "opacity": 1, "locked": false, "placeholder": true
    },
    {
      "id": "L2", "type": "text",
      "transform": { "x": 0.08, "y": 0.80, "w": 0.84, "h": 0.12, "rotation": 0 },
      "text": {
        "runs": [ { "text": "Summer ", "font": "font_inter", "size": 0.06, "color": "#111111FF" },
                  { "text": "2026", "font": "font_inter", "size": 0.06, "color": "#E4572EFF", "italic": true } ],
        "align": "start", "lineHeight": 1.2, "tracking": 0,
        "autoSize": "height",                  // none | width | height
        "background": { "mode": "perLine", "color": "#FFFFFFCC", "padding": 0.01, "radius": 0.01 }
      }
    },
    {
      "id": "L3", "type": "grid",
      "transform": { "x": 2.0, "y": 0.0, "w": 1.0, "h": 1.25 },
      "grid": {
        "gap": 0.01, "inset": 0.02,
        "guides": [ { "id": "gx", "axis": "x", "pos": 0.5, "min": 0.2, "max": 0.8 } ],
        "cells": [ { "id": "c1", "l": "edge", "r": "gx", "t": "edge", "b": "edge" },
                   { "id": "c2", "l": "gx",   "r": "edge", "t": "edge", "b": "edge" } ],
        "children": { "c1": "L4", "c2": "L5" }   // frame layers placed in cells
      }
    }
  ],
  "meta": { "createdAt": "2026-11-26T10:00:00Z", "modifiedAt": "…", "templateOrigin": null }
}
```

Key choices, independent of SCRL:
* **Units in slide-widths** (`x = 1.5` = middle of slide 2), not raw pixels. Export at any width (1080, 1440, 2160) by multiplying.
* **Edits as an ordered op list** (non-destructive, maps 1:1 to GPU passes).
* **Grids as guides + cells** (guide = movable line with limits). This is a different and simpler formulation than anchor/corner quads.
* **Text as styled runs** with explicit auto-size mode.
* Templates = documents with `placeholder: true` frames and no user assets.

## 7. Project storage architecture (new app)

```
app_data/
  projects/<docId>/
    doc.json             # current document (atomic write: doc.json.tmp → fsync → rename)
    journal.ndjson       # append-only ops since last checkpoint (crash recovery)
    thumb.webp           # 512 px preview
    assets/<sha256>.<ext># imported originals (copied, deduplicated by hash)
    cache/<assetId>_<edithash>_<w>.webp   # processed proxies, evictable
  db.sqlite              # index: projects(id, title, modifiedAt, slideCount, thumbPath, deleted)
```
* SQLite (Room/SQLDelight) is an **index only**. The document lives in files, which keeps it portable, diffable and shareable.
* Autosave: debounce 500 ms after the last committed op + on background/pause. Each op is appended to the journal immediately. A checkpoint rewrites `doc.json` and truncates the journal.
* Undo history: in-memory command stack (inverse ops), plus optional coalescing (continuous drags become one entry).

## 8. Image export algorithm (new app, independent)

```text
function exportCarousel(doc, slideWidthPx = 1080, format = JPEG, quality = 92):
    H = round(slideWidthPx * doc.canvas.slideAspect.h / doc.canvas.slideAspect.w)
    scale = slideWidthPx                       # world unit (slide width) → px
    ensure all image assets are decoded at >= needed resolution
        (needed = layer.w * scale * contentZoom, capped at source size)
    for i in 0 ..< doc.canvas.slideCount:
        slideWorld = Rect(i, 0, i + 1, H / scale)
        surface = GPU-backed offscreen surface(slideWidthPx, H, sRGB or Display-P3)
        canvas = surface.canvas
        canvas.scale(scale); canvas.translate(-i, 0)      # world → slide-local
        drawBackground(canvas, doc.canvas.background, worldRect = full canvas)  # continuous bg spans seams
        for layer in doc.layers (z-order):
            if layer.visible and worldBounds(layer) intersects slideWorld:
                drawLayer(canvas, layer)                  # same code path as on-screen render
        pixels = surface.readPixels()
        encode(pixels, format, quality) → file "<title>_<NN>.<ext>"   # NN zero-padded = post order
        release surface                                   # one slide in memory at a time
    write all files to MediaStore (IS_PENDING=1 … 0) / Photos library in order
```
Notes: reuse the preview renderer so export is WYSIWYG. Render backgrounds and gradients in **world space** so they continue across seams. Snap seam-crossing geometry to whole pixels at export scale to avoid hairline seams.

## 9. Pseudocode for major functionality (new app)

### 9.1 Gesture routing (pan / pinch / rotate)
```text
onPointerEvent(e):
    if e.pointers == 1:
        if gesture.target == none: gesture.target = hitTest(viewToWorld(e.p)) ?: VIEWPORT
        delta = e.p - last.p
        if target == VIEWPORT: viewport.pan(delta)
        else: target.transform.pos += delta / viewport.scale; snap(target)   # seam/guide/center snapping
    if e.pointers == 2:
        (a, b) = e.p0, e.p1
        s = |b - a| / |b0 - a0|; r = atan2(b - a) - atan2(b0 - a0); c = (a + b)/2
        if target == VIEWPORT: viewport.zoomAbout(c, s)
        else: target.scaleAbout(viewToWorld(c), s); target.rotate(r, snapTo = 0°,45°,90° ±3°)
    on up: if target != VIEWPORT: history.commit(TransformOp(target, before, after))
```

### 9.2 Snapping to seams
```text
snap(layer):
    for edge in [left, centerX, right] of layer.bounds:
        nearest = round(edge)                    # seams at integer world x
        if |edge - nearest| * viewport.scale < 6dp: shift layer by (nearest - edge); showGuide(nearest)
```

### 9.3 Non-destructive photo pipeline (GPU)
```text
renderImage(content, targetPx):
    key = hash(content.asset, content.edits, targetPx)
    if cache.has(key): return cache[key]
    tex = upload(decodeSampled(content.asset, targetPx))      # sampled decode, then Lanczos
    for op in content.edits: tex = kernels[op.op].dispatch(tex, op.params)   # compute passes, ping-pong textures
    return cache.put(key, tex)
```

### 9.4 Undo/redo (command pattern with coalescing)
```text
commit(op): if top.canMerge(op) and now - top.time < 400ms: top.merge(op) else undo.push(op); redo.clear(); apply(op); autosave.schedule()
undo():     op = undo.pop(); apply(op.inverse()); redo.push(op)
redo():     op = redo.pop(); apply(op); undo.push(op)
```

### 9.5 Add / remove slide
```text
insertSlide(at): for layer in layers where layer.x >= at: layer.x += 1; canvas.slideCount += 1
removeSlide(i):  delete layers fully inside [i, i+1); layers straddling: keep and clip-warn
                 for layer where layer.x >= i+1: layer.x -= 1; canvas.slideCount -= 1
moveSlide(a,b):  translate layers whose center ∈ slide a by (b - a); shift slides between by ∓1
```
