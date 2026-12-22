import 'package:flutter/widgets.dart';

/// What a control does: go on, or go back / close.
enum UiAction { tap, back }

/// Gives the kit's controls below it their sound and haptic (§4.8, §5):
/// each calls [onAction] when it is used.
class UiFeedback extends InheritedWidget {
  const UiFeedback({required this.onAction, required super.child, super.key});

  final void Function(UiAction action) onAction;

  /// Reports [action] to the nearest [UiFeedback]; silent without one.
  static void of(BuildContext context, [UiAction action = UiAction.tap]) =>
      context.getInheritedWidgetOfExactType<UiFeedback>()?.onAction(action);

  @override
  bool updateShouldNotify(UiFeedback oldWidget) =>
      oldWidget.onAction != onAction;
}
