import 'package:flutter/material.dart';

/// Workspace destinations remain available from nested operational screens.
class RiderBizWorkspaceActions extends InheritedTheme {
  const RiderBizWorkspaceActions({required this.onSettings,
    required this.onSection, required super.child, super.key});
  final VoidCallback onSettings;
  final ValueChanged<String> onSection;
  static RiderBizWorkspaceActions? maybeOf(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<RiderBizWorkspaceActions>();
  @override
  Widget wrap(BuildContext context, Widget child) => RiderBizWorkspaceActions(
    onSettings: onSettings, onSection: onSection, child: child);
  @override
  bool updateShouldNotify(RiderBizWorkspaceActions oldWidget) =>
    onSettings != oldWidget.onSettings || onSection != oldWidget.onSection;
}

/// Every contextual menu ends with the same settings action.
class RiderBizMoreMenu extends StatelessWidget {
  const RiderBizMoreMenu({this.items = const [], this.enabled = true,
    this.color, this.icon = Icons.more_vert, super.key});
  final List<PopupMenuEntry<VoidCallback>> items;
  final bool enabled;
  final Color? color;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final actions = RiderBizWorkspaceActions.maybeOf(context);
    final pageRoute = ModalRoute.of(context);
    Future<void> openSettings() async {
      final open = actions?.onSettings;
      if (open == null) return;
      // Customization dialogs live above the workspace navigator. Respect their
      // own unsaved-change guard before leaving them for the settings page.
      if (pageRoute is PopupRoute && context.mounted) {
        if (!await Navigator.of(context).maybePop()) return;
        await pageRoute.completed;
      }
      open();
    }
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Más', icon: Icon(icon, color: color),
      enabled: enabled,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        ...items,
        if (items.isNotEmpty) const PopupMenuDivider(),
        PopupMenuItem<VoidCallback>(key: const Key('riderbiz-more-settings'),
          enabled: actions != null, value: openSettings,
          child: const Text('Ajustes')),
      ],
    );
  }
}
