# Backlog: Developer B (UI/UX)

Owns `lib/app`, `lib/features`, UI tests. Branch names: `feature/ui-<topic>`, `feature/projects-<topic>`, `feature/templates-<topic>`.

## Phase 2
- **B-01** Design system: colour, type scale, spacing, component set, light/dark. Independent branding assets only.
- **B-02** Responsive editor layouts per `WindowClass`: phone bottom toolbar, tablet rail + sheets, desktop sidebar + inspector. Portrait and landscape.
- **B-03** Canvas interactions: pinch-zoom, two-finger pan, mouse-wheel zoom, trackpad, keyboard shortcuts (undo/redo, delete, zoom, nudge). Stylus hover/pressure where available.
- **B-04** Selection handles UI (scale, rotate, delete, duplicate, lock) using core transform math from A-02.
- **B-05** Layers panel: reorder, visibility, lock, rename.
- **B-06** Slides strip and slide management UI (uses A-03).
- **B-07** Import UX: picker, drag-and-drop overlay, paste, progress and errors. No horizontal overflow on mobile web.
- **B-08** Projects screen: grid, rename, duplicate, delete, empty states, storage-full messaging.
- **B-09** Export sheet: scale (1x-3x), format, progress, cancel, result messages per platform.

## Phase 3-5
- **B-10** Adjustment panel (sliders with live preview), filter picker, before/after.
- **B-11** Template browser and placeholder flow (uses A-09).
- **B-12** Text tool: on-canvas editing, style bar, font picker.
- **B-13** Accessibility: semantics labels, focus order, contrast, minimum 48 dp targets, reduced motion.
- **B-14** Localisation scaffolding.

## Always
- Develop against fakes in `lib/platform/memory_stores.dart` so work never blocks on Developer A. Add widget tests for each breakpoint and a no-overflow test at 360x640, 768x1024 and 1440x900.
