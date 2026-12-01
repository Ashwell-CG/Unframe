import 'dart:async';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unframe_core/unframe_core.dart';

import '../../app/providers.dart';
import '../../engine/flutter_slide_renderer.dart';

const _keep = Object();

/// Where exported slides go: the platform's save path or the share sheet.
enum ExportMode { save, share }

/// Longest side kept in memory for a decoded photo. Originals stay in the
/// AssetStore for full-resolution export (Phase 2).
const int kMaxDecodeSide = 2048;

@immutable
class EditorState {
  const EditorState({
    required this.document,
    this.canUndo = false,
    this.canRedo = false,
    this.selectedId,
    this.viewport = const Viewport(),
    this.viewSize = Vec2.zero,
    this.message,
    this.missingAssets = const {},
  });

  final UnframeDocument document;
  final bool canUndo;
  final bool canRedo;
  final String? selectedId;
  final Viewport viewport;
  final Vec2 viewSize;

  /// One-shot user-facing message (snack bar); cleared after display.
  final String? message;

  /// Asset ids the open project references but the store could not provide
  /// (older project, cleared browser data, damaged file). Their layers render
  /// as placeholders instead of failing.
  final Set<String> missingAssets;

  Layer? get selected =>
      selectedId == null ? null : document.layerById(selectedId!);

  EditorState copyWith({
    UnframeDocument? document,
    bool? canUndo,
    bool? canRedo,
    Object? selectedId = _keep,
    Viewport? viewport,
    Vec2? viewSize,
    Object? message = _keep,
    Set<String>? missingAssets,
  }) => EditorState(
    document: document ?? this.document,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    selectedId: identical(selectedId, _keep)
        ? this.selectedId
        : selectedId as String?,
    viewport: viewport ?? this.viewport,
    viewSize: viewSize ?? this.viewSize,
    message: identical(message, _keep) ? this.message : message as String?,
    missingAssets: missingAssets ?? this.missingAssets,
  );
}

final editorProvider = NotifierProvider<EditorController, EditorState>(
  EditorController.new,
);

/// Editor state management. Wraps the pure-Dart [EditorSession] (document +
/// history) and adds viewport, selection, autosave, photo import and export.
class EditorController extends Notifier<EditorState> {
  late EditorSession _session;
  Timer? _saveTimer;
  int _seq = 0;

  static const _palette = [0xFFE4572E, 0xFF2E86AB, 0xFFF6C85F, 0xFF3A3A3C];

  @override
  EditorState build() {
    ref.onDispose(() => _saveTimer?.cancel());
    _session = EditorSession(_blank());
    return EditorState(document: _session.document);
  }

  String _newId(String prefix) =>
      '$prefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_seq++}';

  UnframeDocument _blank({
    int slides = 3,
    AspectRatioSpec aspect = AspectRatioSpec.portrait4x5,
  }) => UnframeDocument.blank(
    id: _newId('doc'),
    title: 'Untitled carousel',
    slideCount: slides,
    aspect: aspect,
  );

  // ---- document lifecycle

  Future<void> newDocument({
    AspectRatioSpec aspect = AspectRatioSpec.portrait4x5,
  }) => open(_blank(aspect: aspect));

  /// Opens [doc] immediately, then loads its photos from the asset store in the
  /// background. The returned future completes when loading has finished; the
  /// canvas repaints as each photo arrives.
  Future<void> open(UnframeDocument doc) {
    _session = EditorSession(doc);
    state = EditorState(document: doc, viewSize: state.viewSize);
    fit();
    return _assetsLoading = _loadAssets(doc);
  }

  int _openToken = 0;
  Future<void> _assetsLoading = Future.value();

  /// Decodes every photo [doc] references into [assetImagesProvider]. A photo
  /// that is absent or undecodable is recorded in [EditorState.missingAssets]
  /// and the project still opens.
  Future<void> _loadAssets(UnframeDocument doc) async {
    final token = ++_openToken;
    final ids = {
      for (final l in doc.layers)
        if (l is ImageLayer && l.assetId != null) l.assetId!,
    };
    final store = ref.read(assetStoreProvider);
    final missing = <String>{};
    for (final id in ids) {
      if (ref.read(assetImagesProvider).containsKey(id)) continue;
      try {
        final bytes = await store.get(id);
        if (bytes == null) {
          missing.add(id);
        } else {
          final photo = await decodePhoto(bytes, maxSide: kMaxDecodeSide);
          if (!ref.mounted) return;
          ref.read(assetImagesProvider.notifier).put(id, photo.image);
        }
      } on Object {
        missing.add(id); // undecodable bytes count as missing
      }
      if (token != _openToken || !ref.mounted) return; // another project opened
    }
    if (missing.isEmpty) return;
    state = state.copyWith(
      missingAssets: missing,
      message: missing.length == 1
          ? '1 photo in this project could not be found. It is shown as a placeholder.'
          : '${missing.length} photos in this project could not be found. They are shown as placeholders.',
    );
  }

  // ---- viewport

  /// True once the user has panned or zoomed; until then the canvas keeps
  /// itself fitted when the window is resized or rotated.
  bool _userAdjustedView = false;

  void setViewSize(Vec2 size) {
    if (size == state.viewSize) return;
    state = state.copyWith(viewSize: size);
    if (!_userAdjustedView) fit();
  }

  void fit() {
    _userAdjustedView = false;
    if (state.viewSize.x <= 0 || state.viewSize.y <= 0) return;
    state = state.copyWith(
      viewport: Viewport.fit(state.viewSize, state.document.canvas.worldBounds),
    );
  }

  void panBy(Vec2 deltaView) {
    _userAdjustedView = true;
    state = state.copyWith(viewport: state.viewport.panBy(deltaView));
  }

  void zoomAt(Vec2 anchorView, double factor) {
    _userAdjustedView = true;
    state = state.copyWith(viewport: state.viewport.zoomAt(anchorView, factor));
  }

  void zoomBy(double factor) => zoomAt(state.viewSize / 2, factor);

  // ---- selection & editing

  void select(String? id) => state = state.copyWith(selectedId: id);

  void clearMessage() => state = state.copyWith(message: null);

  void _run(Command c, {Object? select = _keep}) {
    _session.execute(c);
    state = state.copyWith(
      document: _session.document,
      canUndo: _session.canUndo,
      canRedo: _session.canRedo,
      selectedId: select,
    );
    _scheduleSave();
  }

  void _afterHistory() {
    final sel = state.selectedId;
    state = state.copyWith(
      document: _session.document,
      canUndo: _session.canUndo,
      canRedo: _session.canRedo,
      selectedId: sel != null && _session.document.layerById(sel) == null
          ? null
          : sel,
    );
    _scheduleSave();
  }

  void undo() {
    _session.undo();
    _afterHistory();
  }

  void redo() {
    _session.redo();
    _afterHistory();
  }

  /// Center of the slide currently in the middle of the view.
  Vec2 _anchor() {
    final doc = state.document;
    final mid = state.viewport.viewToWorld(state.viewSize / 2);
    final slide = doc.canvas.slideOf(mid);
    return Vec2(slide + 0.5, doc.canvas.slideHeight / 2);
  }

  void addSlide() {
    _run(const AddSlideCommand());
    if (!_userAdjustedView) fit();
  }

  void addShape(ShapeKind kind) {
    final color = _palette[state.document.layers.length % _palette.length];
    final layer = ShapeLayer(
      id: _newId('l'),
      name: kind == ShapeKind.ellipse ? 'Circle' : 'Shape',
      transform: LayerTransform(center: _anchor(), size: const Vec2(0.4, 0.4)),
      kind: kind,
      fillArgb: color,
      cornerRadius: kind == ShapeKind.roundRect ? 0.04 : 0,
    );
    _run(AddLayerCommand(layer), select: layer.id);
  }

  void addText() {
    final layer = TextLayer(
      id: _newId('l'),
      name: 'Text',
      transform: LayerTransform(center: _anchor(), size: const Vec2(0.7, 0.2)),
      runs: const [TextRun('Your text', fontSize: 0.09, bold: true)],
    );
    _run(AddLayerCommand(layer), select: layer.id);
  }

  void deleteSelected() {
    final id = state.selectedId;
    if (id == null || state.document.layerById(id) == null) return;
    _run(RemoveLayerCommand.of(state.document, id), select: null);
  }

  void toggleVisibility(String id) {
    final l = state.document.layerById(id);
    if (l != null) _run(UpdateLayerCommand(l, l.copyWith(visible: !l.visible)));
  }

  void moveSelectedBy(Vec2 deltaWorld) {
    final l = state.selected;
    if (l == null || l.locked) return;
    final next = l.copyWith(
      transform: l.transform.copyWith(center: l.transform.center + deltaWorld),
    );
    _run(UpdateLayerCommand(l, next, gestureKey: 'move'));
  }

  /// Ends a drag so the next edit becomes its own undo step.
  void endGesture() => _session.history.sealCoalescing();

  // ---- photos

  Future<void> pickAndImport() async {
    try {
      final files = await ref.read(imageImporterProvider).pickImages();
      if (files.isNotEmpty) await importImages(files);
    } on Object catch (e) {
      state = state.copyWith(message: 'Could not open the photo picker: $e');
    }
  }

  /// Decodes, stores and places photos. If a template placeholder is selected
  /// the first photo fills it; the rest are added as new layers.
  Future<int> importImages(List<ImportedImage> files) async {
    final store = ref.read(assetStoreProvider);
    final images = ref.read(assetImagesProvider.notifier);
    var added = 0;
    String? error;
    for (final f in files) {
      try {
        // Persist before the photo becomes part of the project, so a saved
        // project never references bytes that were not stored.
        final String id;
        try {
          id = await store.put(f.bytes, mimeType: f.mimeType);
        } on StorageFailure catch (e) {
          error = e.quotaExceeded
              ? 'Not enough storage to keep ${f.name}. Free some space or remove old projects.'
              : e.message;
          continue;
        }
        final photo = await decodePhoto(f.bytes, maxSide: kMaxDecodeSide);
        images.put(id, photo.image);
        final doc = _session.document;
        _session.document = doc.copyWith(
          assets: {
            ...doc.assets,
            id: AssetRef(
              id: id,
              mimeType: f.mimeType ?? 'image/*',
              width: photo.originalWidth,
              height: photo.originalHeight,
            ),
          },
        );
        final sel = state.selected;
        if (added == 0 && sel is ImageLayer && sel.isPlaceholder) {
          _run(UpdateLayerCommand(sel, sel.copyWith(assetId: id)));
        } else {
          final ratio = photo.originalHeight / photo.originalWidth;
          var w = 0.8;
          var h = w * ratio;
          final maxH = doc.canvas.slideHeight * 0.8;
          if (h > maxH) {
            h = maxH;
            w = h / ratio;
          }
          final layer = ImageLayer(
            id: _newId('l'),
            name: f.name,
            transform: LayerTransform(center: _anchor(), size: Vec2(w, h)),
            assetId: id,
          );
          _run(AddLayerCommand(layer), select: layer.id);
        }
        added++;
      } on Object catch (e) {
        error = 'Could not import ${f.name}: $e';
      }
    }
    if (error != null) state = state.copyWith(message: error);
    return added;
  }

  // ---- export

  /// Exports every slide as PNG at [scale] x 1080 px wide and delivers it per
  /// [mode]: save (gallery on native, download on web) or share (native share
  /// sheet). Returns a message for the UI; never throws.
  Future<String> exportSlides(
    int scale, {
    ExportMode mode = ExportMode.save,
  }) async {
    final caps = ref.read(deviceCapabilitiesProvider);
    final shareSink = mode == ExportMode.share
        ? ref.read(shareSinkProvider)
        : null;
    if (mode == ExportMode.share && shareSink == null) {
      return 'Sharing is not available on this device.';
    }
    await _assetsLoading; // never export while photos are still loading
    try {
      final n = await ref
          .read(exportEngineProvider)
          .run(
            state.document,
            ExportOptions(slideWidthPx: 1080 * scale, format: ExportFormat.png),
            limits: caps.isWeb ? ExportLimits.mobileWeb : ExportLimits.native,
            sink: shareSink,
          );
      final done = switch (mode) {
        ExportMode.share => 'Opened the share sheet with $n slides',
        ExportMode.save =>
          caps.isWeb
              ? 'Downloaded $n slides'
              : 'Saved $n slides to your gallery',
      };
      final missing = state.missingAssets.length;
      return missing == 0
          ? '$done.'
          : '$done. $missing missing photo(s) were exported as placeholders.';
    } on ExportLimitException catch (e) {
      return e.toString();
    } on ExportDeliveryException catch (e) {
      return switch (e) {
        ExportCancelled() =>
          mode == ExportMode.share
              ? 'Share cancelled. Nothing was sent.'
              : 'Export cancelled.',
        ExportPermissionDenied() =>
          'Unframe needs permission to save to your photo library. '
              'Allow it in Settings, then try again.',
        ExportPartialFailure(:final saved, :final total, :final message) =>
          'Only $saved of $total slides were saved; '
              'the rest failed because $message.',
        ExportDeliveryFailed(:final message, :final storageFull) =>
          storageFull
              ? 'Not enough storage to save the slides. '
                    'Free some space and try again.'
              : 'Export failed: $message.',
      };
    } on UnsupportedError catch (e) {
      return e.message ?? 'Not supported on this platform yet';
    } on Object catch (e) {
      return 'Export failed: $e';
    }
  }

  // ---- autosave

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), () async {
      try {
        final doc = _session.document.copyWith(
          modifiedAt: DateTime.now().toUtc(),
        );
        await ref.read(documentRepositoryProvider).save(doc);
        ref.invalidate(projectsProvider);
      } on StorageFailure catch (e) {
        state = state.copyWith(message: e.message);
      } on Object catch (e) {
        state = state.copyWith(message: 'Autosave failed: $e');
      }
    });
  }
}
