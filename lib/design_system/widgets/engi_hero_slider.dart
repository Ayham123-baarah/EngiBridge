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

class _EngiHeroSliderState extends State<EngiHeroSlider> {
  static const _slides = [
    ('MARKETPLACE', 'Build something extraordinary.', 'Find components for your next engineering project.', 'Explore marketplace', Icons.memory, 2),
    ('PROJECTS', 'Great ideas start here.', 'Discover the engineering projects workspace. Project sharing is under development.', 'Browse projects', Icons.account_tree_outlined, 1),
    ('AI TOOLS', 'Engineer smarter.', 'Explore four engineering AI tool previews. Full functionality is under development.', 'Explore AI tools', Icons.auto_awesome, 3),
    ('COMMUNITY', 'Connect. Create. Collaborate.', 'A space for engineering students to share ideas and knowledge.', 'Coming soon', Icons.groups_outlined, -1),
  ];
  int _index = 0;
  int _direction = 1;
  bool _hovered = false;
  bool _focused = false;
  bool _paused = false;
  double _dragDistance = 0;
  bool _dragging = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || _paused || _hovered || _focused || _dragging ||
          !TickerMode.valuesOf(context).enabled || MediaQuery.disableAnimationsOf(context)) {
        return;
      }
      _move(1);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _move(int delta) => _select((_index + delta + _slides.length) % _slides.length, delta);

  void _select(int index, int direction) {
    if (index == _index) return;
    setState(() {
      _direction = direction;
      _index = index;
    });
  }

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
    final copy = Padding(
      padding: EdgeInsets.all(wide ? 28 : 18),
      child: Column(mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
        children: [
          Text(item.$1, style: theme.textTheme.labelMedium?.copyWith(
            letterSpacing: 1.8, fontWeight: FontWeight.w700, color: EngiColors.accentDark)),
          const SizedBox(height: 9),
          Text(item.$2, style: theme.textTheme.headlineLarge?.copyWith(
            fontFamily: 'EngiSerif', fontWeight: FontWeight.w700,
            color: EngiColors.primary, height: 1.13)),
          const SizedBox(height: 10),
          Text(item.$3, style: theme.textTheme.bodyMedium?.copyWith(height: 1.4)),
          const SizedBox(height: 14),
          if (item.$6 >= 0)
            EngiHover(scale: 1.04, child: FilledButton.icon(
              onPressed: () => widget.onNavigate(item.$6),
              style: FilledButton.styleFrom(backgroundColor: EngiColors.accent,
                foregroundColor: EngiColors.accentInk),
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: Text(item.$4)))
          else
            Text(item.$4, style: theme.textTheme.labelLarge?.copyWith(color: EngiColors.muted)),
        ]),
    );
    // Let text determine the required height. The visual fills the remaining
    // desktop area without imposing a maximum height on translated/scaled text.
    return SizedBox(key: ValueKey(_index), width: width,
      child: wide ? Stack(children: [
        // Extend the image behind the light copy area rather than fading
        // into the right-hand subject. Keep text above the image.
        Positioned(right: 0, top: 0, bottom: 0, width: width * .55,
          child: IgnorePointer(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Colors.transparent, Color(0x33FFFFFF), Colors.white, Colors.white],
                stops: [0, .18, .32, 1],
              ).createShader(bounds),
              child: _visual(_index),
            ),
          )),
        SizedBox(width: width * .55,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 300),
            child: copy,
          )),
      ]) : Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        copy,
        AspectRatio(aspectRatio: 2, child: _visual(_index)),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Focus(
        onFocusChange: (value) => setState(() => _focused = value),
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
                child: ClipRect(child: AnimatedSwitcher(
                  duration: reduced ? Duration.zero : const Duration(milliseconds: 380),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset(reduced ? 0 : .075 * _direction, 0),
                        end: Offset.zero).animate(animation),
                      child: child)),
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      for (final child in previousChildren)
                        IgnorePointer(child: ExcludeSemantics(child: child)),
                      ?currentChild,
                    ],
                  ),
                  child: _slide(context, area.maxWidth),
                )),
              );
            }),
          ),
        ),
      ),
    );
  }
}
