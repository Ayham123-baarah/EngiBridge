import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_hover.dart';

/// Presentation data for an already published project, supplied by the
/// Projects module once its API exists. Optional metrics are never fabricated.
class EngiPublishedProjectPreview {
  const EngiPublishedProjectPreview({
    required this.id,
    required this.title,
    required this.category,
    required this.summary,
    required this.authorName,
    required this.publishedAt,
    this.coverUrl,
    this.tags = const [],
    this.views,
    this.likes,
  });

  final String id;
  final String title;
  final String category;
  final String summary;
  final String authorName;
  final DateTime publishedAt;
  final String? coverUrl;
  final List<String> tags;
  final int? views;
  final int? likes;
}

/// Responsive Home section. No example projects or inactive publish actions.
class EngiLatestProject extends StatelessWidget {
  const EngiLatestProject({
    super.key,
    required this.onBrowse,
    this.projects = const [],
    this.onOpenProject,
    this.onOpenAuthor,
    this.onPublish,
  });

  final VoidCallback onBrowse;
  final List<EngiPublishedProjectPreview> projects;
  final ValueChanged<EngiPublishedProjectPreview>? onOpenProject;
  final ValueChanged<EngiPublishedProjectPreview>? onOpenAuthor;
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sorted = [...projects]..sort((a, b) {
      final date = b.publishedAt.compareTo(a.publishedAt);
      return date == 0 ? a.id.compareTo(b.id) : date;
    });
    final latest = sorted.take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text('Latest projects', style: theme.textTheme.headlineSmall?.copyWith(
            fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'],
            fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
          EngiHover(child: TextButton.icon(
            onPressed: onBrowse,
            label: const Text('Explore all projects'),
            icon: const Icon(Icons.arrow_forward, size: 18),
            iconAlignment: IconAlignment.end,
          )),
        ],
      ),
      const SizedBox(height: 4),
      Text('Discover engineering ideas and learn from projects shared by the community.',
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 16),
      if (latest.isEmpty)
        const EngiEmptyProjects()
      else
        LayoutBuilder(builder: (context, area) {
          final columns = area.maxWidth >= 900 ? 3 : area.maxWidth >= 600 ? 2 : 1;
          final width = (area.maxWidth - (columns - 1) * 16) / columns;
          return Wrap(spacing: 16, runSpacing: 16, children: [
            for (final project in latest)
              SizedBox(width: width, child: _ProjectCard(
                key: ValueKey(project.id),
                project: project,
                onOpen: onOpenProject == null ? null : () => onOpenProject!(project),
                onAuthor: onOpenAuthor == null ? null : () => onOpenAuthor!(project),
              )),
          ]);
        }),
      if (onPublish != null) ...[
        const SizedBox(height: 16),
        _PublishInvitation(onPublish: onPublish!),
      ],
    ]);
  }
}

class EngiEmptyProjects extends StatelessWidget {
  const EngiEmptyProjects({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(24),
        child: LayoutBuilder(builder: (context, area) {
          final illustration = Container(
            width: 100, height: 100,
            decoration: BoxDecoration(
              color: EngiColors.accentDark,
              borderRadius: BorderRadius.circular(EngiRadius.lg)),
            child: const Icon(Icons.architecture_outlined, size: 52, color: EngiColors.surface),
          );
          final copy = Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min, children: [
              Text('Great ideas start here', style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
              const SizedBox(height: 8),
              Text('No published projects yet. Explore new ideas and see what fellow engineers build.',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final label in ['Robotics', 'IoT', 'Embedded systems'])
                  Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(EngiRadius.sm)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Text(label, style: theme.textTheme.labelMedium)),
              ]),
            ]);
          return area.maxWidth >= 460
            ? Row(children: [illustration, const SizedBox(width: 24), Expanded(child: copy)])
            : Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [illustration, const SizedBox(height: 16), copy]);
        }),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({super.key, required this.project, this.onOpen, this.onAuthor});
  final EngiPublishedProjectPreview project;
  final VoidCallback? onOpen;
  final VoidCallback? onAuthor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final body = theme.textTheme.bodyMedium;
    final titleStyle = theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    double lineHeight(TextStyle? style, double fallback) =>
      MediaQuery.textScalerOf(context).scale(style?.fontSize ?? fallback) * (style?.height ?? 1.3);
    final fallback = ColoredBox(color: EngiColors.accentDark,
      child: const Center(child: Icon(Icons.architecture_outlined, color: EngiColors.surface, size: 42)));
    return EngiHover(scale: 1.015, lift: .01, shadow: true,
      child: Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onOpen,
          mouseCursor: onOpen == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AspectRatio(aspectRatio: 16 / 9, child: ClipRect(
              child: EngiHover(scale: 1.06,
                child: project.coverUrl == null || project.coverUrl!.isEmpty
                  ? fallback
                  : Image.network(project.coverUrl!, fit: BoxFit.cover,
                      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                      errorBuilder: (_, _, _) => fallback)),
            )),
            Padding(padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(project.category, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(color: EngiColors.accentDark)),
                const SizedBox(height: 5),
                ConstrainedBox(constraints: BoxConstraints(minHeight: 2 * lineHeight(titleStyle, 16)),
                  child: Text(project.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle)),
                const SizedBox(height: 4),
                ConstrainedBox(constraints: BoxConstraints(minHeight: 2 * lineHeight(body, 14)),
                  child: Text(project.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: body)),
                const SizedBox(height: 10),
                Row(children: [
                  Icon(Icons.account_circle_outlined, size: 20, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(child: InkWell(onTap: onAuthor,
                    child: Text(project.authorName, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: onAuthor == null ? scheme.onSurfaceVariant : EngiColors.accentDark,
                        decoration: onAuthor == null ? null : TextDecoration.underline)))),
                ]),
                const SizedBox(height: 8),
                SizedBox(height: lineHeight(theme.textTheme.labelSmall, 11) + 2,
                  child: Text(project.tags.take(3).join('  ·  '),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall)),
                const Divider(height: 20),
                Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8, runSpacing: 6, children: [
                    if (project.views != null || project.likes != null)
                      Wrap(spacing: 10, children: [
                        if (project.views != null) _Metric(icon: Icons.visibility_outlined, value: project.views!, label: 'views'),
                        if (project.likes != null) _Metric(icon: Icons.favorite_border, value: project.likes!, label: 'likes'),
                      ]),
                    if (onOpen != null)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('View project', style: theme.textTheme.labelMedium?.copyWith(color: EngiColors.accentDark)),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_outward, size: 17, color: EngiColors.accentDark),
                      ]),
                  ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.value, required this.label});
  final IconData icon;
  final int value;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(label: '$value $label',
    child: ExcludeSemantics(child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16), const SizedBox(width: 4),
      Text('$value', style: Theme.of(context).textTheme.labelSmall),
    ])));
}

class _PublishInvitation extends StatelessWidget {
  const _PublishInvitation({required this.onPublish});
  final VoidCallback onPublish;
  @override
  Widget build(BuildContext context) => Material(
    color: EngiColors.primary,
    borderRadius: BorderRadius.circular(EngiRadius.md),
    child: Padding(padding: const EdgeInsets.all(20),
      child: LayoutBuilder(builder: (context, area) {
        final copy = Column(crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, children: [
            Text('Built something amazing?', style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: EngiColors.surface, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Share your work. Inspire other engineers.', style: TextStyle(color: EngiColors.surface)),
          ]);
        final action = EngiHover(child: FilledButton.icon(onPressed: onPublish,
          style: FilledButton.styleFrom(backgroundColor: EngiColors.accent, foregroundColor: EngiColors.accentInk),
          icon: const Icon(Icons.add), label: const Text('Publish a project')));
        return area.maxWidth >= 580
          ? Row(children: [const Icon(Icons.rocket_launch_outlined, color: EngiColors.surface, size: 36),
              const SizedBox(width: 16), Expanded(child: copy), const SizedBox(width: 16), action])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              copy, const SizedBox(height: 12), action,
            ]);
      }),
    ),
  );
}
