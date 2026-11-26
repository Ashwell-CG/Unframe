import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/editor/editor_page.dart';
import '../features/projects/projects_page.dart';
import '../features/templates/templates_page.dart';
import 'breakpoints.dart';

enum AppDestination {
  editor('Create', Icons.dashboard_customize_outlined),
  projects('Projects', Icons.folder_outlined),
  templates('Templates', Icons.view_carousel_outlined);

  const AppDestination(this.label, this.icon);
  final String label;
  final IconData icon;
}

class DestinationNotifier extends Notifier<AppDestination> {
  @override
  AppDestination build() => AppDestination.editor;

  void go(AppDestination d) => state = d;
}

final destinationProvider =
    NotifierProvider<DestinationNotifier, AppDestination>(
      DestinationNotifier.new,
    );

/// Adaptive navigation: bottom bar on phones (hidden inside the editor, which
/// has its own bottom toolbar), a navigation rail on tablets and desktops.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dest = ref.watch(destinationProvider);
    void go(int i) =>
        ref.read(destinationProvider.notifier).go(AppDestination.values[i]);
    final page = switch (dest) {
      AppDestination.editor => const EditorPage(),
      AppDestination.projects => const ProjectsPage(),
      AppDestination.templates => const TemplatesPage(),
    };

    return LayoutBuilder(
      builder: (context, box) {
        final wc = WindowClass.of(box.maxWidth);
        if (wc == WindowClass.compact) {
          return Scaffold(
            body: page,
            bottomNavigationBar: dest == AppDestination.editor
                ? null
                : NavigationBar(
                    selectedIndex: dest.index,
                    onDestinationSelected: go,
                    destinations: [
                      for (final d in AppDestination.values)
                        NavigationDestination(
                          icon: Icon(d.icon),
                          label: d.label,
                        ),
                    ],
                  ),
          );
        }
        final extended = wc == WindowClass.expanded;
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                selectedIndex: dest.index,
                onDestinationSelected: go,
                extended: extended,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Unframe',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                destinations: [
                  for (final d in AppDestination.values)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: page),
            ],
          ),
        );
      },
    );
  }
}
