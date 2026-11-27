import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Viewport;
import 'package:unframe_core/unframe_core.dart';

import '../../app/app_shell.dart';
import '../../app/providers.dart';
import '../editor/editor_controller.dart';

class ProjectsPage extends ConsumerWidget {
  const ProjectsPage({super.key});

  static const _presets = [
    ('4:5 Portrait', AspectRatioSpec.portrait4x5),
    ('1:1 Square', AspectRatioSpec.square),
    ('9:16 Story', AspectRatioSpec.story9x16),
    ('3:4 Portrait', AspectRatioSpec.portrait3x4),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    void goEditor() =>
        ref.read(destinationProvider.notifier).go(AppDestination.editor);
    return Scaffold(
      appBar: AppBar(title: const Text('Projects')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('New carousel', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, aspect) in _presets)
                FilledButton.tonal(
                  onPressed: () {
                    ref
                        .read(editorProvider.notifier)
                        .newDocument(aspect: aspect);
                    goEditor();
                  },
                  child: Text(label),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Saved on this device',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          projects.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (e, _) => Text('Could not read saved projects: $e'),
            data: (list) => list.isEmpty
                ? const Text(
                    'No saved projects yet. Edits are saved automatically.',
                  )
                : Column(
                    children: [
                      for (final p in list)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.view_carousel_outlined),
                            title: Text(p.title),
                            subtitle: Text(
                              '${p.slideCount} slides, edited ${_ago(p.modifiedAt)}',
                            ),
                            trailing: IconButton(
                              tooltip: 'Delete project',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await ref
                                    .read(documentRepositoryProvider)
                                    .delete(p.id);
                                ref.invalidate(projectsProvider);
                              },
                            ),
                            onTap: () async {
                              final doc = await ref
                                  .read(documentRepositoryProvider)
                                  .load(p.id);
                              if (doc == null) return;
                              ref.read(editorProvider.notifier).open(doc);
                              goEditor();
                            },
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().toUtc().difference(t.toUtc());
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }
}
