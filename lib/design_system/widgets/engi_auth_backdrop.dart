import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_brand.dart';
import 'engi_hero_art.dart';

/// Decorative, offline preview of the EngiBridge home layout. Never mounts
/// MainShell/HomeScreen, reads the session, starts timers or makes API calls.
class EngiAuthBackdrop extends StatelessWidget {
  const EngiAuthBackdrop({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: ExcludeFocus(
        child: RepaintBoundary(
          child: Stack(fit: StackFit.expand, children: [
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 5.5, sigmaY: 5.5),
              child: const _HomePreview(),
            ),
            ColoredBox(color: Theme.of(context).colorScheme.shadow.withValues(alpha: .12)),
            DecoratedBox(decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 1.1,
                colors: [Colors.transparent, Theme.of(context).colorScheme.shadow.withValues(alpha: .19)],
              ),
            )),
          ]),
        ),
      ),
    ),
  );
}

class _HomePreview extends StatelessWidget {
  const _HomePreview();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final background = theme.scaffoldBackgroundColor;
    if (area.maxWidth < EngiBreakpoints.desktop || area.maxHeight < 480) {
      return Stack(fit: StackFit.expand, children: [
        Image.asset('assets/brand/workbench.webp', fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const EngiHeroArt(scene: 0)),
        DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [background, background.withValues(alpha: .20), background],
            stops: [0, .45, 1]),
        )),
      ]);
    }
    return ColoredBox(
      color: background,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(width: EngiSidebar.width, child: ColoredBox(
          color: scheme.surface,
          child: Padding(padding: EngiSidebar.padding, child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const EngiBrand(onBrown: false, showMonogram: false),
              const SizedBox(height: 18),
              Divider(color: scheme.outlineVariant),
              const SizedBox(height: 12),
              for (final (icon, label) in const [
                (Icons.home_outlined, 'Home'),
                (Icons.storefront_outlined, 'Marketplace'),
                (Icons.folder_outlined, 'Projects'),
                (Icons.build_outlined, 'AI Tools'),
              ]) Padding(padding: const EdgeInsets.only(bottom: 8),
                child: DecoratedBox(decoration: BoxDecoration(
                  color: label == 'Home' ? (dark ? EngiColors.darkSelection : EngiColors.lightSelection) : Colors.transparent,
                  borderRadius: BorderRadius.circular(EngiRadius.sm)),
                  child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
                    Icon(icon, color: label == 'Home' ? (dark ? EngiColors.darkAction : EngiColors.actionText) : scheme.onSurface),
                    const SizedBox(width: 12),
                    Flexible(child: Text(label, style: TextStyle(
                      color: label == 'Home' ? (dark ? EngiColors.darkAction : EngiColors.actionText) : scheme.onSurface))),
                  ])))),
              const Spacer(),
              if (area.maxHeight >= 440) const EngiBridgeDecoration(),
            ],
          )),
        )),
        Expanded(child: ClipRect(child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: 780, maxHeight: area.maxHeight < 780 ? 780 : area.maxHeight,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(height: 72, padding: const EdgeInsets.symmetric(horizontal: 36),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
              child: Row(children: [
                Expanded(child: Align(alignment: Alignment.centerLeft, child: Container(
                  constraints: const BoxConstraints(maxWidth: 590),
                  height: 44, padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: scheme.surface,
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(EngiRadius.sm)),
                  child: Row(children: [Icon(Icons.search, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 12), const Text('Search components...')]),
                ))),
                const SizedBox(width: 18),
                const Text('Engineering workspace'),
              ])),
            Expanded(child: Align(alignment: Alignment.topCenter, child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: EngiContent.maxWidth),
              child: Padding(padding: const EdgeInsets.all(24), child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(height: 300, clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: scheme.surface,
                      borderRadius: BorderRadius.circular(EngiRadius.md),
                      border: Border.all(color: scheme.outlineVariant)),
                    child: Stack(fit: StackFit.expand, children: [
                      Align(alignment: Alignment.centerRight, child: FractionallySizedBox(
                        widthFactor: .62, heightFactor: 1,
                        child: ShaderMask(blendMode: BlendMode.dstIn,
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Colors.transparent, Colors.white],
                            stops: [0, .35]).createShader(bounds),
                          child: Image.asset('assets/brand/workbench.webp', fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const EngiHeroArt(scene: 0))))),
                      Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(
                        widthFactor: .56, child: Padding(padding: const EdgeInsets.all(24),
                          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('MARKETPLACE', style: TextStyle(color: dark ? EngiColors.darkAction : EngiColors.actionText,
                                letterSpacing: 2, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              Text('Build something extraordinary.', style: TextStyle(
                                fontSize: 30, color: scheme.primary,
                                fontWeight: FontWeight.bold)),
                              const SizedBox(height: 10),
                              const Text('Find components for your next engineering project.'),
                              const SizedBox(height: 16),
                              Container(padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(6)),
                                child: Text('Explore marketplace', style: TextStyle(color: scheme.onPrimaryContainer))),
                            ])))),
                    ])),
                  const SizedBox(height: 26),
                  Text('Recently added', style: TextStyle(
                    color: scheme.primary, fontSize: 25, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  Row(children: [
                    for (final icon in const [Icons.memory, Icons.sensors, Icons.settings, Icons.battery_charging_full])
                      Expanded(child: Padding(padding: const EdgeInsets.only(right: 12),
                        child: _PreviewCard(icon: icon))),
                  ]),
                ],
              )),
            ))),
          ]),
        ))),
      ]),
    );
  });
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
    height: 232, clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(color: scheme.surface,
      border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: ColoredBox(color: Colors.white,
        child: Icon(icon, color: EngiColors.actionText, size: 68))),
      const Padding(padding: EdgeInsets.all(12), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          _PreviewLine(width: 90), SizedBox(height: 9),
          _PreviewLine(width: 120), SizedBox(height: 14),
          _PreviewLine(width: 50),
        ])),
    ]),
  );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.width});
  final double width;
  @override
  Widget build(BuildContext context) => Container(width: width, height: 8,
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.outlineVariant, borderRadius: BorderRadius.circular(4)));
}
