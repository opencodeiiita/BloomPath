import 'package:flutter/material.dart';

import 'package:bloompath/core/app_theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const String tagline = 'Every step, a quiet becoming';

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _scaleAnimation = Tween<double>(
      begin: 0.92,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgTop = isDark ? AppTheme.slate : AppTheme.cream;
    final bgBottom = isDark ? const Color(0xFF0A2E26) : const Color(0xFFE6F4F1);
    final titleColor = isDark ? Colors.white : AppTheme.emerald;
    final taglineColor = isDark
        ? const Color(0xFFCBD5E1)
        : AppTheme.emerald.withValues(alpha: 0.78);
    final iconAsset = isDark
        ? 'assets/brand/app_icon_dark.png'
        : 'assets/brand/app_icon_light.png';

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [bgTop, bgBottom],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    (isDark ? AppTheme.teal : AppTheme.emerald)
                                        .withValues(alpha: 0.18),
                                blurRadius: 28,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Image.asset(
                              iconAsset,
                              fit: BoxFit.cover,
                              semanticLabel: 'BloomPath app icon',
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  color: AppTheme.emerald,
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.spa_rounded,
                                    size: 52,
                                    color: AppTheme.teal,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'BloomPath',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: titleColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          SplashScreen.tagline,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: taglineColor,
                            letterSpacing: 0.15,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 36),
                        SizedBox(
                          width: 120,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              minHeight: 4,
                              backgroundColor:
                                  (isDark ? AppTheme.teal : AppTheme.emerald)
                                      .withValues(alpha: 0.16),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isDark ? AppTheme.teal : AppTheme.emerald,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
