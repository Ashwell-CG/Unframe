import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Viewport;
import 'package:unframe_core/unframe_core.dart';

import '../../app/app_shell.dart';
import '../../app/theme.dart';
import '../../engine/document_painter.dart';
import '../editor/editor_controller.dart';
import 'builtin_templates.dart';

class TemplatesPage extends ConsumerWidget {
  const TemplatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Templates')),
    body: GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 360,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 1.6,
      ),
      itemCount: builtInTemplates.length,
      itemBuilder: (context, i) {
        final t = builtInTemplates[i];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              final doc = t.instantiate(
                'doc${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
              );
              ref.read(editorProvider.notifier).open(doc);
              ref.read(destinationProvider.notifier).go(AppDestination.editor);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _TemplatePreview(document: t.document)),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '${t.name}  -  ${t.tags.join(', ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _TemplatePreview extends StatelessWidget {
  const _TemplatePreview({required this.document});
  final UnframeDocument document;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => CustomPaint(
        size: Size(box.maxWidth, box.maxHeight),
        painter: DocumentPainter(
          document: document,
          viewport: Viewport.fit(
            Vec2(box.maxWidth, box.maxHeight),
            document.canvas.worldBounds,
            padding: 10,
          ),
          images: const {},
          workspaceColor: workspaceColor(scheme),
          guideColor: scheme.onSurface.withValues(alpha: 0.35),
          accentColor: scheme.primary,
        ),
      ),
    );
  }
}
