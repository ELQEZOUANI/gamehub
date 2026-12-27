import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Says something that only shows as a color or a movement on the screen, for
/// people who play with VoiceOver. Does nothing without a screen reader.
void speak(BuildContext context, String message) {
  if (!MediaQuery.accessibleNavigationOf(context)) return;
  unawaited(SemanticsService.sendAnnouncement(
      View.of(context), message, TextDirection.ltr));
}

/// True while the player presses buttons with VoiceOver or a switch.
///
/// The system's own flag is not enough to give someone more time: it is also
/// on in the simulator, and can be for players who touch the screen directly.
bool usesScreenReader(BuildContext context) =>
    MediaQuery.accessibleNavigationOf(context) && _lastPressWasSpoken;

bool _lastPressWasSpoken = false;

void _onSemanticsAction(SemanticsActionEvent event) {
  if (event.type == SemanticsAction.tap) _lastPressWasSpoken = true;
}

void _onPointer(PointerEvent event) {
  if (event is PointerDownEvent) _lastPressWasSpoken = false;
}

/// Follows how buttons are pressed until [unwatchPresses].
void watchPresses() {
  _lastPressWasSpoken = false;
  SemanticsBinding.instance.addSemanticsActionListener(_onSemanticsAction);
  GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
}

void unwatchPresses() {
  SemanticsBinding.instance.removeSemanticsActionListener(_onSemanticsAction);
  GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
}
