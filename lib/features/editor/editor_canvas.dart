import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart'
    show GestureBinding, PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Viewport;
import 'package:unframe_core/unframe_core.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../engine/document_painter.dart';
import 'editor_controller.dart';

/// Interactive canvas: pan, pinch and wheel zoom, drag layers, tap to select,
/// keyboard shortcuts and drag-and-drop photo import. Gesture math lives in
/// the core (Viewport, hitTest); this widget only translates input events.
class EditorCanvas extends ConsumerStatefulWidget {
  const EditorCanvas({super.key});

  @override
  ConsumerState<EditorCanvas> createState() => _EditorCanvasState();
}

class _EditorCanvasState extends ConsumerState<EditorCanvas> {
  Offset _last = Offset.zero;
  double _lastScale = 1;
  bool _movingLayer = false;
  bool _dropping = false;

  EditorController get _c => ref.read(editorProvider.notifier);

  Vec2 _v(Offset o) => Vec2(o.dx, o.dy);

  Map<ShortcutActivator, VoidCallback> get _shortcuts => {
    const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _c.undo,
    const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _c.undo,
    const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true):
        _c.redo,
    const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
        _c.redo,
    const SingleActivator(LogicalKeyboardKey.keyY, control: true): _c.redo,
    const SingleActivator(LogicalKeyboardKey.delete): _c.deleteSelected,
    const SingleActivator(LogicalKeyboardKey.backspace): _c.deleteSelected,
    const SingleActivator(LogicalKeyboardKey.equal): () => _c.zoomBy(1.25),
    const SingleActivator(LogicalKeyboardKey.minus): () => _c.zoomBy(0.8),
    const SingleActivator(LogicalKeyboardKey.digit0): _c.fit,
  };

  void _onStart(ScaleStartDetails d) {
    _last = d.localFocalPoint;
    _lastScale = 1;
    final s = ref.read(editorProvider);
    final hit = s.document.hitTest(s.viewport.viewToWorld(_v(_last)));
    _movingLayer = d.pointerCount == 1 && hit != null;
    if (_movingLayer) _c.select(hit!.id);
  }

  void _onUpdate(ScaleUpdateDetails d) {
    final zoom = ref.read(editorProvider).viewport.zoom;
    final delta = d.localFocalPoint - _last;
    _last = d.localFocalPoint;
    if (_movingLayer && d.pointerCount == 1) {
      _c.moveSelectedBy(_v(Offset(delta.dx, delta.dy)) / zoom);
      return;
    }
    _movingLayer = false; // a second finger hands control to the viewport
    _c.panBy(_v(delta));
    if (d.pointerCount > 1 && d.scale != _lastScale && _lastScale != 0) {
      _c.zoomAt(_v(d.localFocalPoint), d.scale / _lastScale);
      _lastScale = d.scale;
    }
  }

  void _onTap(TapUpDetails d) {
    final s = ref.read(editorProvider);
    final hit = s.document.hitTest(s.viewport.viewToWorld(_v(d.localPosition)));
    _c.select(hit?.id);
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (event) {
      final ev = event as PointerScrollEvent;
      _c.zoomAt(_v(ev.localPosition), math.exp(-ev.scrollDelta.dy / 300));
    });
  }

  Future<void> _onDrop(DropDoneDetails d) async {
    setState(() => _dropping = false);
    final images = <ImportedImage>[];
    for (final f in d.files) {
      final mime = f.mimeType ?? '';
      final name = f.name.toLowerCase();
      final looksLikeImage =
          mime.startsWith('image/') ||
          const [
            '.jpg',
            '.jpeg',
            '.png',
            '.webp',
            '.heic',
            '.heif',
          ].any(name.endsWith);
      if (!looksLikeImage) continue;
      images.add(
        ImportedImage(
          name: f.name,
          bytes: await f.readAsBytes(),
          mimeType: f.mimeType,
        ),
      );
    }
    if (images.isNotEmpty) await _c.importImages(images);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(editorProvider);
    final images = ref.watch(assetImagesProvider);
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, box) {
        final size = Vec2(box.maxWidth, box.maxHeight);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _c.setViewSize(size);
        });
        return CallbackShortcuts(
          bindings: _shortcuts,
          child: Focus(
            autofocus: true,
            child: DropTarget(
              onDragEntered: (_) => setState(() => _dropping = true),
              onDragExited: (_) => setState(() => _dropping = false),
              onDragDone: _onDrop,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Semantics(
                      label:
                          'Canvas with ${s.document.canvas.slideCount} slides',
                      child: Listener(
                        onPointerSignal: _onSignal,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: _onStart,
                          onScaleUpdate: _onUpdate,
                          onScaleEnd: (_) => _c.endGesture(),
                          onTapUp: _onTap,
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: DocumentPainter(
                              document: s.document,
                              viewport: s.viewport,
                              images: images,
                              selectedId: s.selectedId,
                              workspaceColor: workspaceColor(scheme),
                              guideColor: scheme.onSurface.withValues(
                                alpha: 0.35,
                              ),
                              accentColor: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: _ZoomControls(
                      onIn: () => _c.zoomBy(1.25),
                      onOut: () => _c.zoomBy(0.8),
                      onFit: _c.fit,
                    ),
                  ),
                  if (_dropping)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ColoredBox(
                          color: scheme.primary.withValues(alpha: 0.18),
                          child: const Center(
                            child: Text('Drop photos to add'),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ZoomControls extends StatelessWidget {
  const _ZoomControls({
    required this.onIn,
    required this.onOut,
    required this.onFit,
  });

  final VoidCallback onIn;
  final VoidCallback onOut;
  final VoidCallback onFit;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 2,
    borderRadius: BorderRadius.circular(24),
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Zoom out',
          icon: const Icon(Icons.remove),
          onPressed: onOut,
        ),
        IconButton(
          tooltip: 'Fit to screen',
          icon: const Icon(Icons.fit_screen_outlined),
          onPressed: onFit,
        ),
        IconButton(
          tooltip: 'Zoom in',
          icon: const Icon(Icons.add),
          onPressed: onIn,
        ),
      ],
    ),
  );
}
