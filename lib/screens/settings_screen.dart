import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/cosmic.dart';
import '../core/fx.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static final _appStoreUrl =
      Uri.parse('https://apps.apple.com/app/id6814179629');
  static final _websiteUrl =
      Uri.parse('https://gamehub-fun-challenges.web.app/');
  static final _privacyUrl = _websiteUrl.resolve('privacy');
  static final _termsUrl = _websiteUrl.resolve('terms');
  static final _supportUrl = _websiteUrl.resolve('support');

  void _failed(String what) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $what. Please try again.')));
  }

  Future<void> _open(Uri url, String what) async {
    var opened = false;
    try {
      opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('Could not open $url: $error');
    }
    if (!opened) _failed(what);
  }

  /// On iPad the share sheet points at [button], so it must be the button and
  /// not the whole screen.
  Future<void> _share(BuildContext button) async {
    final box = button.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(ShareParams(
        title: 'Game Hub: Fun Challenges',
        subject: 'Try Game Hub: Fun Challenges',
        text: 'Try Game Hub: Fun Challenges! 🎮\n$_appStoreUrl',
        sharePositionOrigin:
            box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    } catch (error) {
      debugPrint('Sharing failed: $error');
      _failed('sharing');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
            children: [
              Text('Settings', style: AppText.display(30)),
              const SizedBox(height: 16),
              _toggle(Icons.volume_up_rounded, 'Sound effects', Fx.sound,
                  (value) async {
                await Fx.setSound(value);
                Fx.click();
              }),
              _toggle(Icons.vibration_rounded, 'Haptics', Fx.haptics,
                  (value) async {
                await Fx.setHaptics(value);
                Fx.select();
              }),
              const SizedBox(height: 14),
              Builder(
                builder: (button) => _link(
                    Icons.ios_share_rounded,
                    'Share Game Hub',
                    'Tell your friends',
                    AppColors.teal,
                    () => _share(button)),
              ),
              _link(Icons.star_rounded, 'Rate us', 'Opens the App Store',
                  AppColors.gold, () => _open(_appStoreUrl, 'the App Store')),
              const SizedBox(height: 10),
              Text('Website & legal',
                  style: AppText.display(20, color: AppColors.muted)),
              const SizedBox(height: 10),
              _link(
                  Icons.language_rounded,
                  'Official website',
                  'Visit Mini Games online',
                  AppColors.teal,
                  () => _open(_websiteUrl, 'the website')),
              _link(
                  Icons.privacy_tip_rounded,
                  'Privacy policy',
                  'How your data is handled',
                  AppColors.sky,
                  () => _open(_privacyUrl, 'the privacy policy')),
              _link(
                  Icons.description_rounded,
                  'Terms of use',
                  'The rules for using the app',
                  AppColors.violet,
                  () => _open(_termsUrl, 'the terms of use')),
              _link(
                  Icons.help_outline_rounded,
                  'Help & support',
                  'FAQs and contact the developer',
                  AppColors.coral,
                  () => _open(_supportUrl, 'help and support')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toggle(IconData icon, String title, bool value,
      Future<void> Function(bool) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: AppColors.violet, size: 26),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: AppText.display(18))),
            Semantics(
              label: title,
              child: Switch.adaptive(
                value: value,
                activeTrackColor: AppColors.teal,
                onChanged: (value) {
                  final saved = onChanged(value);
                  setState(() {});
                  saved.ignore();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _link(IconData icon, String title, String subtitle, Color color,
      VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: onTap,
        label: title,
        child: Panel(
          child: Row(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.display(18)),
                    Text(subtitle,
                        style: AppText.body(13, color: AppColors.muted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
