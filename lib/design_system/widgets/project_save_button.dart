import 'package:flutter/material.dart';
import '../../services/project_favorites_store.dart';
import '../design_tokens.dart';

class ProjectSaveButton extends StatelessWidget {
  const ProjectSaveButton({super.key, required this.store, required this.projectId, this.onChanged,
    this.showLabel = false});
  final ProjectFavoritesStore store;
  final String projectId;
  final VoidCallback? onChanged;
  final bool showLabel;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store,
    builder: (context, _) {
      final saved = store.contains(projectId);
      final label = saved ? 'Remove saved project' : 'Save project';
      Future<void> toggle() async {
        try {
          final changed = await store.toggle(projectId);
          if (!context.mounted) return;
          if (changed) {
            onChanged?.call();
          } else if (!store.ready) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not load saved projects. Please retry.')));
          }
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not update saved project. Please retry.')));
          }
        }
      }
      final enabled = !store.loading && !store.busy(projectId);
      final icon = Icon(saved ? Icons.bookmark : Icons.bookmark_border,
        color: saved ? EngiColors.accentDark : EngiColors.primary);
      if (showLabel) {
        return OutlinedButton.icon(onPressed: enabled ? toggle : null,
          icon: icon, label: Text(saved ? 'Saved project' : 'Save project'));
      }
      return IconButton(tooltip: label, onPressed: enabled ? toggle : null,
        style: IconButton.styleFrom(backgroundColor: EngiColors.surface,
          minimumSize: const Size(36, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border,
          size: 18, color: saved ? EngiColors.accentDark : EngiColors.primary));
    });
}
