import 'package:flutter/widgets.dart';

class SimulationScope extends InheritedWidget {
  const SimulationScope({
    required this.open,
    required super.child,
    this.active = false,
    super.key,
  });
  final bool active;
  final Future<void> Function(BuildContext) open;
  static SimulationScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SimulationScope>();
  @override
  bool updateShouldNotify(SimulationScope oldWidget) =>
      active != oldWidget.active || open != oldWidget.open;
}
