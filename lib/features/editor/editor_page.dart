import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Viewport;
import 'package:unframe_core/unframe_core.dart';

import '../../app/app_shell.dart';
import '../../app/breakpoints.dart';
import '../../app/providers.dart';
import 'editor_canvas.dart';
import 'editor_controller.dart';
import 'export_panel.dart';

/// Responsive editor. Phone: canvas + bottom toolbar. Tablet: tool rail +
/// canvas. Desktop: tools and layers on the left, canvas, inspector on the
/// right. Same state and canvas in all three; only the chrome adapts.
class EditorPage extends ConsumerWidget {
  const EditorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(editorProvider.select((s) => s.message), (_, msg) {
      if (msg == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      ref.read(editorProvider.notifier).clearMessage();
    });
    final title = ref.watch(editorProvider.select((s) => s.document.title));
    final canUndo = ref.watch(editorProvider.select((s) => s.canUndo));
    final canRedo = ref.watch(editorProvider.select((s) => s.canRedo));
    final c = ref.read(editorProvider.notifier);

    return LayoutBuilder(
      builder: (context, box) {
        final wc = WindowClass.of(box.maxWidth);
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: wc == WindowClass.compact
                ? IconButton(
                    tooltip: 'Projects',
                    icon: const Icon(Icons.folder_outlined),
                    onPressed: () => ref
                        .read(destinationProvider.notifier)
                        .go(AppDestination.projects),
                  )
                : null,
            title: Text(title, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'Undo (Ctrl+Z)',
                icon: const Icon(Icons.undo),
                onPressed: canUndo ? c.undo : null,
              ),
              IconButton(
                tooltip: 'Redo (Ctrl+Shift+Z)',
                icon: const Icon(Icons.redo),
                onPressed: canRedo ? c.redo : null,
              ),
              if (wc != WindowClass.expanded)
                IconButton(
                  tooltip: 'Export',
                  icon: const Icon(Icons.ios_share),
                  onPressed: () => showExportDialog(context),
                ),
              const SizedBox(width: 4),
            ],
          ),
          body: switch (wc) {
            WindowClass.compact => const Column(
              children: [
                Expanded(child: EditorCanvas()),
                _BottomToolbar(),
              ],
            ),
            WindowClass.medium => const Row(
              children: [
                _ToolRail(),
                VerticalDivider(width: 1),
                Expanded(child: EditorCanvas()),
              ],
            ),
            WindowClass.expanded => const Row(
              children: [
                SizedBox(width: 260, child: _SidePanel()),
                VerticalDivider(width: 1),
                Expanded(child: EditorCanvas()),
                VerticalDivider(width: 1),
                SizedBox(width: 300, child: _InspectorPanel()),
              ],
            ),
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------- tools

class _ToolSpec {
  const _ToolSpec(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
}

List<_ToolSpec> _toolSpecs(WidgetRef ref) {
  final c = ref.read(editorProvider.notifier);
  final hasSelection = ref.watch(
    editorProvider.select((s) => s.selectedId != null),
  );
  return [
    _ToolSpec(Icons.add_photo_alternate_outlined, 'Photo', c.pickAndImport),
    _ToolSpec(
      Icons.crop_square,
      'Shape',
      () => c.addShape(ShapeKind.roundRect),
    ),
    _ToolSpec(
      Icons.circle_outlined,
      'Circle',
      () => c.addShape(ShapeKind.ellipse),
    ),
    _ToolSpec(Icons.title, 'Text', c.addText),
    _ToolSpec(Icons.add_box_outlined, 'Slide', c.addSlide),
    _ToolSpec(
      Icons.delete_outline,
      'Delete',
      hasSelection ? c.deleteSelected : null,
    ),
  ];
}

class _BottomToolbar extends ConsumerWidget {
  const _BottomToolbar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tools = _toolSpecs(ref);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [for (final t in tools) _ToolButton(spec: t)],
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.spec});
  final _ToolSpec spec;

  @override
  Widget build(BuildContext context) {
    final enabled = spec.onTap != null;
    final color = enabled
        ? Theme.of(context).colorScheme.onSurface
        : Theme.of(context).disabledColor;
    return Semantics(
      button: true,
      enabled: enabled,
      label: spec.label,
      child: InkWell(
        onTap: spec.onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 76,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(spec.icon, color: color),
              const SizedBox(height: 4),
              Text(
                spec.label,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolRail extends ConsumerWidget {
  const _ToolRail();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tools = _toolSpecs(ref);
    return SizedBox(
      width: 64,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (final t in tools)
            IconButton(
              tooltip: t.label,
              icon: Icon(t.icon),
              onPressed: t.onTap,
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------- desktop panels

class _SidePanel extends ConsumerWidget {
  const _SidePanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tools = _toolSpecs(ref);
    final layers = ref.watch(editorProvider.select((s) => s.document.layers));
    final selectedId = ref.watch(editorProvider.select((s) => s.selectedId));
    final c = ref.read(editorProvider.notifier);
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        _SectionTitle('Add'),
        for (final t in tools)
          ListTile(
            dense: true,
            leading: Icon(t.icon),
            title: Text(t.label),
            enabled: t.onTap != null,
            onTap: t.onTap,
          ),
        const Divider(),
        _SectionTitle('Layers'),
        if (layers.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Nothing here yet. Add a photo or drop one on the canvas.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        for (final l in layers.reversed)
          ListTile(
            dense: true,
            selected: l.id == selectedId,
            leading: Icon(_iconFor(l)),
            title: Text(
              l.name.isEmpty ? l.type : l.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: l.visible ? 'Hide layer' : 'Show layer',
              icon: Icon(
                l.visible
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
              ),
              onPressed: () => c.toggleVisibility(l.id),
            ),
            onTap: () => c.select(l.id),
          ),
      ],
    );
  }

  static IconData _iconFor(Layer l) => switch (l) {
    ImageLayer() => Icons.image_outlined,
    TextLayer() => Icons.text_fields,
    ShapeLayer() => Icons.category_outlined,
  };
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        letterSpacing: 1,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _InspectorPanel extends ConsumerWidget {
  const _InspectorPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(editorProvider);
    final caps = ref.watch(deviceCapabilitiesProvider);
    final theme = Theme.of(context);
    final sel = s.selected;
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(k, style: theme.textTheme.bodySmall)),
          Text(v, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Project', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        row('Slides', '${s.document.canvas.slideCount}'),
        row('Aspect', '${s.document.canvas.aspect}'),
        row('Layers', '${s.document.layers.length}'),
        const Divider(height: 32),
        Text('Selection', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (sel == null)
          Text('Nothing selected', style: theme.textTheme.bodySmall)
        else ...[
          row('Type', sel.type),
          row('Width', '${(sel.transform.size.x * 1080).round()} px'),
          row('Height', '${(sel.transform.size.y * 1080).round()} px'),
          row(
            'Position',
            '${(sel.transform.center.x * 1080).round()}, '
                '${(sel.transform.center.y * 1080).round()}',
          ),
        ],
        const Divider(height: 32),
        const ExportPanel(),
        const Divider(height: 32),
        Text('This device', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        row('Runtime', caps.isWeb ? 'Browser' : 'Native'),
        row(
          'WebGPU',
          caps.hasWebGpu ? 'available (not used yet)' : 'not available',
        ),
        row(
          'Browser storage',
          caps.isWeb
              ? (caps.hasOpfs ? 'OPFS ready' : 'localStorage')
              : 'SQLite',
        ),
      ],
    );
  }
}
