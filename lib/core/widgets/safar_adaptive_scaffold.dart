import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'safar_logo.dart';

/// Browser workspaces use a drawer; phones retain familiar floating tabs.
class SafarAdaptiveScaffold extends StatelessWidget {
  const SafarAdaptiveScaffold({
    super.key,
    required this.appBar,
    required this.body,
    required this.bottomNavigationBar,
    this.workspace = 'Travel Assistant',
    this.webOverride,
  });

  final AppBar appBar;
  final Widget body;
  final NavigationBar bottomNavigationBar;
  final String workspace;
  final bool? webOverride;

  @override
  Widget build(BuildContext context) {
    final web = webOverride ?? kIsWeb;
    final wide = web && MediaQuery.sizeOf(context).width >= 1024;
    final theme = Theme.of(context);
    final items = bottomNavigationBar.destinations
        .cast<NavigationDestination>();
    Widget menu({required bool permanent}) => NavigationDrawer(
      selectedIndex: bottomNavigationBar.selectedIndex,
      onDestinationSelected: (index) {
        if (!permanent) Navigator.of(context).pop();
        bottomNavigationBar.onDestinationSelected?.call(index);
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 32, 24, 8),
          child: SafarLogo(
            height: 36,
            light: theme.brightness == Brightness.dark,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 20, 28),
          child: Text(
            workspace,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final item in items)
          NavigationDrawerDestination(
            icon: item.icon,
            selectedIcon: item.selectedIcon ?? item.icon,
            label: Text(item.label),
          ),
        const Padding(padding: EdgeInsets.all(24), child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Text(
            'Every journey, made meaningful.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );

    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: body,
      ),
    );
    final scaffold = Scaffold(
      appBar: appBar,
      drawer: web && !wide ? menu(permanent: false) : null,
      body: content,
      bottomNavigationBar: web ? null : _FloatingTabs(bar: bottomNavigationBar),
    );
    if (!wide) return scaffold;
    return Row(
      children: [
        SizedBox(width: 258, child: menu(permanent: true)),
        VerticalDivider(
          width: 1,
          color: theme.colorScheme.outlineVariant.withValues(alpha: .55),
        ),
        Expanded(child: scaffold),
      ],
    );
  }
}

class _FloatingTabs extends StatelessWidget {
  const _FloatingTabs({required this.bar});
  final NavigationBar bar;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .08),
              blurRadius: 28,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: NavigationBar(
              height: 70,
              backgroundColor: colors.surface.withValues(alpha: .93),
              indicatorColor: colors.primary.withValues(alpha: .10),
              selectedIndex: bar.selectedIndex,
              onDestinationSelected: bar.onDestinationSelected,
              destinations: [
                for (final item
                    in bar.destinations.cast<NavigationDestination>())
                  NavigationDestination(
                    icon: Icon(_icon(item.label)),
                    label: item.label,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _icon(String label) => switch (label.toLowerCase()) {
    'home' || 'dashboard' => CupertinoIcons.house,
    'explore' => CupertinoIcons.search,
    'guide' => CupertinoIcons.compass,
    'bookings' => CupertinoIcons.calendar,
    'profile' => CupertinoIcons.person_crop_circle,
    'rooms' => CupertinoIcons.bed_double,
    'fleet' => CupertinoIcons.car_detailed,
    'deals' => CupertinoIcons.tag,
    'more' => CupertinoIcons.ellipsis,
    _ => CupertinoIcons.square_grid_2x2,
  };
}
