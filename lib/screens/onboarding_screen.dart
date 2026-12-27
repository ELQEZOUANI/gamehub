import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_shell.dart';
import '../core/app_theme.dart';
import '../core/cosmic.dart';
import '../core/game_catalog.dart';
import '../core/game_icon.dart';
import '../services/stats_service.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (_saving || name.isEmpty) return;
    setState(() => _saving = true);
    await StatsService().setUserName(name);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasCompletedOnboarding', true);
    if (!mounted) return;
    // Nothing stays underneath, so Back can never return to this screen.
    await Navigator.of(context)
        .pushAndRemoveUntil(gameRoute<void>(const AppShell()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    // The sky is outside the Scaffold so that the keyboard does not resize it.
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (final game in gameCatalog.take(6))
                          GameIcon(
                              kind: game.icon,
                              from: game.from,
                              to: game.to,
                              size: 74),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text('Welcome to Game Hub',
                        textAlign: TextAlign.center,
                        style: AppText.display(30)),
                    const SizedBox(height: 6),
                    Text('${gameCatalog.length} quick games, daily missions '
                        'and your own records.',
                        textAlign: TextAlign.center,
                        style: AppText.body(15, color: AppColors.muted)),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _name,
                      maxLength: 20,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _save(),
                      style: AppText.body(18),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'What\'s your name?',
                        prefixIcon: const Icon(Icons.person_rounded,
                            color: AppColors.teal),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: .10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: _name.text.trim().isEmpty ? .45 : 1,
                      child: BigButton(
                        label: 'Let\'s play',
                        icon: Icons.play_arrow_rounded,
                        onTap: _saving || _name.text.trim().isEmpty
                            ? null
                            : _save,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
