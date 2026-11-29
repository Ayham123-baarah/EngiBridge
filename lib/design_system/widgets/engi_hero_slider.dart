import 'dart:async';
import 'package:flutter/material.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';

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
    ('COMMUNITY', 'Connect. Create. Collaborate.', 'A space for engineering students to share ideas and knowledge. Coming soon.', 'Coming soon', Icons.groups_outlined, -1),
  ];
  int _index = 0;
  int _direction = 1;
  bool _hovered = false;
  bool _focused = false;
  bool _paused = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || _paused || _hovered || _focused ||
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

  Widget _visual(int index) {
    if (index == 0) {
      return Image.asset('assets/brand/workbench.webp', fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => _illustration(index));
    }
    return _illustration(index);
  }

  Widget _illustration(int index) => ExcludeSemantics(child: DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: index == 2 ? const [EngiColors.primary, EngiColors.accentDark]
        : const [EngiColors.accentDark, EngiColors.primary],
    )),
    child: Center(child: LayoutBuilder(builder: (context, area) {
      final size = (area.maxHeight * .66).clamp(70.0, 180.0).toDouble();
      return Container(width: size, height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: .08),
          border: Border.all(color: Colors.white.withValues(alpha: .35)),
        ),
        child: Icon(_slides[index].$5, color: EngiColors.surface, size: size * .55));
    })),
  ));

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
        SizedBox(width: width * .55,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 258),
            child: copy,
          )),
        Positioned(right: 0, top: 0, bottom: 0, width: width * .45,
          child: _visual(_index)),
      ]) : Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        copy,
        SizedBox(height: 112, child: _visual(_index)),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Focus(onFocusChange: (value) => setState(() => _focused = value),
        child: Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(builder: (context, area) {
            return Column(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                onHorizontalDragEnd: (details) {
                  final velocity = details.primaryVelocity ?? 0;
                  if (velocity.abs() > 100) _move(velocity < 0 ? 1 : -1);
                },
                child: ClipRect(child: AnimatedSwitcher(
                    duration: reduced ? Duration.zero : const Duration(milliseconds: 300),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(begin: Offset(reduced ? 0 : .055 * _direction, 0),
                          end: Offset.zero).animate(animation),
                        child: child)),
                    layoutBuilder: (currentChild, previousChildren) => Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        for (final child in previousChildren)
                          IgnorePointer(child: ExcludeSemantics(child: child)),
                        if (currentChild != null) currentChild,
                      ],
                    ),
                    child: _slide(context, area.maxWidth),
                  )),
              ),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Wrap(alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center, children: [
                    IconButton(tooltip: 'Previous slide', onPressed: () => _move(-1),
                      icon: const Icon(Icons.chevron_left)),
                    for (var i = 0; i < _slides.length; i++)
                      Semantics(selected: i == _index, button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _select(i, i > _index ? 1 : -1),
                          child: Padding(padding: const EdgeInsets.all(9),
                            child: Tooltip(message: 'Slide ${i + 1}',
                              child: AnimatedContainer(duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
                                width: i == _index ? 21 : 7, height: 7,
                                decoration: BoxDecoration(color: i == _index ? EngiColors.accentDark : EngiColors.border,
                                  borderRadius: BorderRadius.circular(10))))))),
                    IconButton(tooltip: 'Next slide', onPressed: () => _move(1),
                      icon: const Icon(Icons.chevron_right)),
                    IconButton(tooltip: _paused || reduced ? 'Resume autoplay' : 'Pause autoplay',
                      onPressed: reduced ? null : () => setState(() => _paused = !_paused),
                      icon: Icon(_paused || reduced ? Icons.play_arrow : Icons.pause, size: 18)),
                  ])),
            ]);
          }),
        ),
      ),
    );
  }
}
