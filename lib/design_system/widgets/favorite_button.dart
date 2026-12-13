import 'package:flutter/material.dart';
import '../design_tokens.dart';
import '../../services/favorites_store.dart';
import '../../l10n/engi_localization.dart';

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.store, required this.productKey});
  final FavoritesStore store;
  final String productKey;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final saved = store.contains(productKey);
      return IconButton(
        tooltip: context.tr(saved ? 'Remove from favorites' : 'Add to favorites'),
        onPressed: store.loading || store.busy(productKey) ? null : () async {
          if (!store.ready) await store.load();
          if (!context.mounted) return;
          if (!store.ready) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not load favorites. Please retry.')));
            return;
          }
          try {
            await store.toggle(productKey);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Could not update favorites. Please retry.')));
            }
          }
        },
        style: IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: saved ? (Theme.of(context).brightness == Brightness.dark ? Theme.of(context).colorScheme.error : Colors.red.shade700) : (Theme.of(context).brightness == Brightness.dark ? EngiColors.darkAction : EngiColors.actionText),
          minimumSize: const Size(36, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Icon(saved ? Icons.favorite : Icons.favorite_border, size: 18),
      );
    },
  );
}
