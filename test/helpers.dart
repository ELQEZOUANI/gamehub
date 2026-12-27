import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gameapp/core/app_theme.dart';
import 'package:gameapp/core/cosmic.dart';
import 'package:gameapp/core/fx.dart';
import 'package:gameapp/main.dart';
import 'package:gameapp/services/mission_service.dart';
import 'package:gameapp/services/stats_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const iphoneSe = Size(375, 667);
const iphonePro = Size(402, 874);
const ipadLandscape = Size(1133, 744);

/// A clean app: no saved data, sound or vibration.
Future<void> resetApp([Map<String, Object> prefs = const {}]) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // No documents folder: statistics stay in memory.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => null);
  Fx.sound = false;
  Fx.haptics = false;
  SharedPreferences.setMockInitialValues(prefs);
  StatsService().resetForTest();
  MissionService().resetForTest();
  await StatsService().initialize();
}

/// Resets inside the test: futures made in setUp follow the real clock and
/// would never complete under the fake clock of a widget test.
void appTest(String name, WidgetTesterCallback body) =>
    testWidgets(name, (tester) async {
      await resetApp();
      await body(tester);
    });

/// Layout tests need the letters of the app, not the square test font.
Future<void> loadRealFont() async {
  Future<ByteData> font(String name) async => ByteData.sublistView(
      await File('assets/fonts/$name.ttf').readAsBytes());
  await (FontLoader(AppText.displayFont)..addFont(font('Fredoka-SemiBold')))
      .load();
  await (FontLoader(AppText.bodyFont)
        ..addFont(font('Poppins-Regular'))
        ..addFont(font('Poppins-Medium'))
        ..addFont(font('Poppins-SemiBold'))
        ..addFont(font('Poppins-Bold')))
      .load();
}

extension AppTester on WidgetTester {
  void useScreen(Size size) {
    view.physicalSize = size * 2;
    view.devicePixelRatio = 2;
    addTearDown(view.reset);
  }

  Future<void> show(Widget screen) async {
    await pumpWidget(MaterialApp(
        theme: buildAppTheme(), builder: MyApp.wrap, home: screen));
    await settle();
  }

  /// The sky never stops moving, so pumpAndSettle cannot be used.
  Future<void> settle([int milliseconds = 700]) async {
    for (var t = 0; t < milliseconds; t += 50) {
      await pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tapKey(String key) async {
    await tap(find.byKey(ValueKey(key)));
    await pump();
  }

  /// Opens Control Center, which leaves the app visible but inactive.
  Future<void> openControlCenter() async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    addTearDown(() =>
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    await pump();
  }

  Future<void> closeControlCenter() async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pump();
  }

  /// The value of a [StatPill], for example of 'TIME'.
  String stat(String label) => widget<StatPill>(find.byWidgetPredicate(
      (w) => w is StatPill && w.label == label)).value;

  /// Removes the screen, so that its timers must have been cancelled.
  Future<void> leave() async {
    await pumpWidget(const SizedBox());
    await settle(3000);
  }
}
