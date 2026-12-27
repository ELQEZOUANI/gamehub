import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gameapp/app_shell.dart';
import 'package:gameapp/core/cosmic.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadRealFont);

  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  const base = 'https://gamehub-fun-challenges.web.app/';
  const links = <String, String>{
    'Official website': base,
    'Privacy policy': '${base}privacy',
    'Terms of use': '${base}terms',
    'Help & support': '${base}support',
    'Rate us': 'https://apps.apple.com/app/id6814179629',
  };

  for (final (name, size) in [
    ('small iPhone', iphoneSe),
    ('iPhone Pro', iphonePro),
    ('iPad landscape', ipadLandscape),
    ('iPad portrait', const Size(1032, 1376)),
  ]) {
    appTest('Settings links launch the exact external URLs on $name',
        (tester) async {
      tester.useScreen(size);
      final calls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(launcher, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));

      await tester.show(const AppShell());
      await tester.tapKey('tabSettings');
      await tester.settle();
      expect(find.text('Website & legal'), findsOneWidget);
      for (final entry in links.entries) {
        final button = find.ancestor(
            of: find.text(entry.key), matching: find.byType(Pressable));
        await tester.scrollUntilVisible(button, 100,
            scrollable: find.byType(Scrollable).first);
        await tester.tap(button);
        await tester.settle();
        expect(calls.last.method, 'launch');
        final args = calls.last.arguments as Map;
        expect(args['url'], entry.value);
        expect(args['useWebView'], isFalse);
        expect(args['useSafariVC'], isFalse);
        expect(tester.takeException(), isNull);
      }
      expect(calls.length, links.length);
      await tester.leave();
    });
  }

  appTest('Settings handles a failed external website launch', (tester) async {
    tester.useScreen(iphonePro);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(launcher, (_) async => false);
    addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));
    await tester.show(const AppShell());
    await tester.tapKey('tabSettings');
    await tester.settle();
    final button = find.ancestor(
        of: find.text('Official website'), matching: find.byType(Pressable));
    await tester.scrollUntilVisible(button, 100,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(button);
    await tester.settle();
    expect(find.text('Could not open the website. Please try again.'),
        findsOneWidget);
    await tester.leave();
  });
}
