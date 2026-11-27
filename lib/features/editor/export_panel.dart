import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Viewport;

import '../../app/providers.dart';
import 'editor_controller.dart';

/// Export controls: resolution multiplier and a single export action.
class ExportPanel extends ConsumerStatefulWidget {
  const ExportPanel({super.key});

  @override
  ConsumerState<ExportPanel> createState() => _ExportPanelState();
}

class _ExportPanelState extends ConsumerState<ExportPanel> {
  int _scale = 1;
  bool _busy = false;

  Future<void> _export(ExportMode mode) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final msg = await ref
        .read(editorProvider.notifier)
        .exportSlides(_scale, mode: mode);
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final canvas = ref.watch(editorProvider.select((s) => s.document.canvas));
    final caps = ref.watch(deviceCapabilitiesProvider);
    final canShare = ref.watch(shareSinkProvider) != null;
    final w = 1080 * _scale;
    final h = (w * canvas.slideHeight).round();
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Export', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('1x')),
            ButtonSegment(value: 2, label: Text('2x')),
            ButtonSegment(value: 3, label: Text('3x')),
          ],
          selected: {_scale},
          onSelectionChanged: (v) => setState(() => _scale = v.first),
        ),
        const SizedBox(height: 8),
        Text(
          '${canvas.slideCount} slides, $w x $h px each, PNG',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : () => _export(ExportMode.save),
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_outlined),
          label: Text(
            _busy
                ? 'Exporting...'
                : caps.isWeb
                ? 'Download slides'
                : 'Save to gallery',
          ),
        ),
        if (canShare) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _export(ExportMode.share),
            icon: const Icon(Icons.ios_share),
            label: const Text('Share'),
          ),
        ],
      ],
    );
  }
}

Future<void> showExportDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => Dialog(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: const ExportPanel(),
      ),
    ),
  ),
);
