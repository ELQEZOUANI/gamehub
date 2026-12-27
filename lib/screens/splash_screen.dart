import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/cosmic.dart';
import '../core/motion.dart';

class SplashScreen extends StatelessWidget {
  static const duration = Duration(milliseconds: 1600);

  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CosmicBackground(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutBack,
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(scale: context.reduceMotion ? 1 : .8 + t * .2, child: child),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(34),
                  child: Image.asset('assets/appicon.png',
                      width: 136, height: 136, cacheWidth: 408),
                ),
                const SizedBox(height: 24),
                Text('Game Hub', style: AppText.display(40)),
                const SizedBox(height: 4),
                Text('Fun Challenges',
                    style: AppText.body(16, color: AppColors.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
