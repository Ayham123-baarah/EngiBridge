import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';
import 'engi_hero_art.dart';

class EngiHeroSlider extends StatefulWidget {
  const EngiHeroSlider({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;

  @override
  State<EngiHeroSlider> createState() => _EngiHeroSliderState();
}

class _EngiHeroSliderState extends State<EngiHeroSlider>
    with SingleTickerProviderStateMixin {
  static const _slides = [
    ('MARKETPLACE', 'Build something extraordinary.', 'Find components for your next engineering project.', 'Explore marketplace', Icons.memory, 2),
    ('PROJECTS', 'Great ideas start here.', 'Discover engineering ideas and find inspiration for your next project.', 'Browse projects', Icons.account_tree_outlined, 1),
    ('AI TOOLS', 'Engineer smarter.', 'Explore engineering tools for planning, design and problem-solving.', 'Explore AI tools', Icons.auto_awesome, 3),
    ('COMMUNITY', 'Connect. Create. Collaborate.', 'A space for engineering students to share ideas and knowledge.', 'Explore community', Icons.groups_outlined, 7),
  ];
  int _index = 0;
  bool _hovered = false;
  bool _focused = false;
  bool _paused = false;
  double _dragDistance = 0;
  bool _dragging = false;
  Timer? _timer;
  late final AnimationController _motion;
  late final CurvedAnimation _progress;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(vsync: this,
      duration: const Duration(milliseconds: 420), value: 1);
    _progress = CurvedAnimation(parent: _motion, curve: Curves.easeOutCubic);
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || _paused || _hovered || _focused || _dragging ||
          !TickerMode.valuesOf(context).enabled || MediaQuery.disableAnimationsOf(context) ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      final scroll = Scrollable.maybeOf(context)?.position;
      if (scroll?.isScrollingNotifier.value == true) return;
      final box = context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize &&
          !(box.localToGlobal(Offset.zero) & box.size).overlaps(Offset.zero & MediaQuery.sizeOf(context))) {
        return;
      }
      _move(1);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _progress.dispose();
    _motion.dispose();
    super.dispose();
  }

  void _move(int delta) => _select((_index + delta + _slides.length) % _slides.length);

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 1;
    } else {
      _motion.forward(from: 0);
    }
  }

  // Animate only paint properties, not layout. Keep a single image and
  // readable copy throughout the entire transition.
  Widget _animateCopy(Widget child) => AnimatedBuilder(
    animation: _progress, child: child,
    builder: (context, child) => Transform.translate(
      key: const ValueKey('hero-copy-motion'),
      offset: Offset(12 * (1 - _progress.value), 0),
      child: Opacity(opacity: .68 + .32 * _progress.value, child: child),
    ),
  );

  Widget _animateVisual(Widget child) => ClipRect(child: AnimatedBuilder(
    animation: _progress, child: RepaintBoundary(child: child),
    builder: (context, child) => Transform.scale(
      scale: 1 + .025 * (1 - _progress.value),
      alignment: Alignment.centerRight, child: child,
    ),
  ));

  static const _images = [
    'assets/brand/workbench.webp',
    'assets/brand/hero-projects.webp',
    'assets/brand/hero-ai.webp',
    'assets/brand/hero-community.webp',
  ];

  Widget _visual(int index) => Image.asset(
    _images[index], fit: BoxFit.cover, alignment: Alignment.center,
    excludeFromSemantics: true, gaplessPlayback: true,
    errorBuilder: (_, _, _) => _illustration(index),
  );

  Widget _illustration(int index) => EngiHeroArt(scene: index);

  Widget _slide(BuildContext context, double width) {
    final wide = width >= 720;
    final item = _slides[_index];
    final theme = Theme.of(context);
    final inset = wide ? 24.0 : 18.0;
    final copyWidth = (wide ? width * .55 : width) - inset * 2;
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      letterSpacing: 2, fontWeight: FontWeight.w700,
      color: EngiColors.accentDark);
    final titleStyle = theme.textTheme.headlineLarge?.copyWith(
      fontFamily: 'EngiSerif', fontWeight: FontWeight.w700,
      color: EngiColors.primary, height: 1.19, letterSpacing: .35);
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
      height: 1.5, letterSpacing: .25);

    // Reserve the same text slots for every slide, including wrapped text
    // on smaller screens or with accessibility text scaling.
    double slotHeight(Iterable<String> values, TextStyle? style) {
      var height = 0.0;
      final defaults = DefaultTextStyle.of(context);
      for (final value in values) {
        final painter = TextPainter(
          text: TextSpan(text: value, style: defaults.style.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
          textHeightBehavior: defaults.textHeightBehavior,
        )..layout(maxWidth: copyWidth.clamp(1.0, double.infinity).toDouble());
        if (painter.height > height) {
          height = painter.height;
        }
        painter.dispose();
      }
      return height.ceilToDouble() + 1;
    }

    Widget textSlot(String value, Iterable<String> values, TextStyle? style) =>
        SizedBox(
          height: slotHeight(values, style),
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: Text(value, style: style),
          ),
        );

    final action = FilledButton.icon(
      onPressed: item.$6 >= 0 ? () => widget.onNavigate(item.$6) : null,
      style: FilledButton.styleFrom(
        backgroundColor: EngiColors.accent,
        foregroundColor: EngiColors.accentInk,
      ),
      icon: const Icon(Icons.arrow_forward, size: 18),
      label: Text(item.$4),
    );
    final copy = Padding(
      padding: EdgeInsets.all(inset),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          textSlot(item.$1, _slides.map((slide) => slide.$1), labelStyle),
          const SizedBox(height: 13),
          textSlot(item.$2, _slides.map((slide) => slide.$2), titleStyle),
          const SizedBox(height: 14),
          textSlot(item.$3, _slides.map((slide) => slide.$3), bodyStyle),
          const SizedBox(height: 19),
          if (item.$6 >= 0)
            EngiHover(scale: 1.04, child: action)
          else
            action,
        ],
      ),
    );
    // Let text determine the required height. The visual fills the remaining
    // desktop area without imposing a maximum height on translated/scaled text.
    return SizedBox(width: width,
      child: wide ? Stack(children: [
        // Extend the image behind the light copy area rather than fading
        // into the right-hand subject. Keep text above the image.
        Positioned(right: 0, top: 0, bottom: 0, width: width * .55,
          child: IgnorePointer(
            child: _animateVisual(ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Colors.transparent, Color(0x33FFFFFF), Colors.white, Colors.white],
                stops: [0, .18, .32, 1],
              ).createShader(bounds),
              child: _visual(_index),
            )),
          )),
        SizedBox(width: width * .55,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 290),
            child: _animateCopy(copy),
          )),
      ]) : Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _animateCopy(copy),
        AspectRatio(aspectRatio: 1.8, child: _animateVisual(_visual(_index))),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => _hovered = true,
      onExit: (_) => _hovered = false,
      child: Focus(
        onFocusChange: (value) => _focused = value,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _move(-1);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _move(1);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Semantics(
          container: true,
          label: 'Featured sections, slide ${_index + 1} of ${_slides.length}',
          customSemanticsActions: {
            const CustomSemanticsAction(label: 'Previous slide'): () => _move(-1),
            const CustomSemanticsAction(label: 'Next slide'): () => _move(1),
            if (!reduced)
              CustomSemanticsAction(label: _paused ? 'Resume autoplay' : 'Pause autoplay'):
                () => setState(() => _paused = !_paused),
          },
          child: Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(builder: (context, area) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                dragStartBehavior: DragStartBehavior.down,
                onHorizontalDragStart: (_) {
                  _dragDistance = 0;
                  _dragging = true;
                },
                onHorizontalDragUpdate: (details) {
                  _dragDistance += details.primaryDelta ?? 0;
                },
                onHorizontalDragCancel: () {
                  _dragDistance = 0;
                  _dragging = false;
                },
                onHorizontalDragEnd: (details) {
                  final distance = _dragDistance;
                  final velocity = details.primaryVelocity ?? 0;
                  _dragDistance = 0;
                  _dragging = false;
                  if (distance.abs() >= 48) {
                    _move(distance < 0 ? 1 : -1);
                  } else if (distance.abs() >= 18 && velocity.abs() >= 450) {
                    _move(distance < 0 ? 1 : -1);
                  }
                },
                // Keep one slide mounted; its copy and image have a short,
                // paint-only entrance instead of a two-slide crossfade.
                child: ClipRect(child: _slide(context, area.maxWidth)),
              );
            }),
          ),
        ),
      ),
    );
  }
}
