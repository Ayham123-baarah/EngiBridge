import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_brand.dart';
import 'profile_identity_header.dart';

enum GlobalAccountAction { profile, listings, projects, favorites, settings, security, administration, signOut }

/// Global navigation utilities, separate from feature-specific search filters.
class EngiGlobalHeader extends StatelessWidget {
  const EngiGlobalHeader({super.key, required this.controller,
    required this.onSearch, required this.onPeople, required this.onMessages,
    required this.onNotifications, required this.onAccount, required this.name,
    required this.unread, required this.invitations, this.username = '',
    this.avatarUrl, this.admin = false, this.compact = false, this.activePage = 0});

  final TextEditingController controller;
  final ValueChanged<String> onSearch;
  final VoidCallback onPeople, onMessages, onNotifications;
  final ValueChanged<GlobalAccountAction> onAccount;
  final String name, username;
  final String? avatarUrl;
  final ValueNotifier<int> unread, invitations;
  final bool admin, compact;
  final int activePage;

  Widget _search(BuildContext context) => TextField(
    key: const ValueKey('global-search'),
    controller: controller,
    textInputAction: TextInputAction.search,
    onSubmitted: onSearch,
    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    decoration: InputDecoration(
      hintText: 'Search components or @people',
      isDense: true, filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      prefixIcon: const Icon(Icons.search, size: 20),
      suffixIcon: IconButton(tooltip: 'Submit global search',
        onPressed: () => onSearch(controller.text),
        icon: const Icon(Icons.arrow_forward, size: 18)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(EngiRadius.md)),
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
    ),
  );

  Widget _action(BuildContext context, {required String label,
    required IconData icon, required VoidCallback onTap, bool selected = false,
    int count = 0}) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: count > 0 ? '$label ($count unread or pending)' : label,
      isSelected: selected,
      onPressed: onTap,
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 40),
        padding: const EdgeInsets.all(8),
        backgroundColor: selected ? EngiColors.accent.withValues(alpha: .16) : null,
        foregroundColor: selected ? EngiColors.accentDark : scheme.onSurface,
      ),
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: EngiColors.primary,
        textColor: Colors.white,
        label: Text(count > 99 ? '99+' : '$count'),
        child: Icon(icon, size: 23),
      ),
    );
  }

  PopupMenuItem<GlobalAccountAction> _menuItem(GlobalAccountAction action,
    IconData icon, String label) => PopupMenuItem(
      value: action,
      child: Row(children: [
        Icon(icon, size: 19),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
      ]),
    );

  Widget _account(BuildContext context, bool showName) {
    final theme = Theme.of(context);
    return PopupMenuButton<GlobalAccountAction>(
      key: const ValueKey('global-account-menu'),
      tooltip: 'Account menu',
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 238, maxWidth: 300),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg)),
      onSelected: onAccount,
      itemBuilder: (_) => [
        PopupMenuItem<GlobalAccountAction>(enabled: false, child: Row(children: [
          ProfileAvatar(name: name, url: avatarUrl, radius: 21),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              if (username.isNotEmpty)
                Text('@$username', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall),
            ])),
        ])),
        const PopupMenuDivider(),
        _menuItem(GlobalAccountAction.profile, Icons.person_outline, 'My profile'),
        _menuItem(GlobalAccountAction.listings, Icons.inventory_2_outlined, 'My listings'),
        _menuItem(GlobalAccountAction.projects, Icons.folder_open_outlined, 'My projects'),
        _menuItem(GlobalAccountAction.favorites, Icons.favorite_border, 'Favorites'),
        const PopupMenuDivider(),
        _menuItem(GlobalAccountAction.settings, Icons.settings_outlined, 'Settings & privacy'),
        _menuItem(GlobalAccountAction.security, Icons.lock_outline, 'Security'),
        if (admin) ...[
          const PopupMenuDivider(),
          _menuItem(GlobalAccountAction.administration, Icons.admin_panel_settings_outlined, 'Administration'),
        ],
        const PopupMenuDivider(),
        _menuItem(GlobalAccountAction.signOut, Icons.logout, 'Sign out'),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ProfileAvatar(name: name, url: avatarUrl, radius: 18),
          if (showName) ...[
            const SizedBox(width: 9),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 130),
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600))),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down, size: 18),
          ],
        ]),
      ),
    );
  }

  Widget _actions(BuildContext context, bool showName) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _action(context, label: 'Find people', icon: Icons.person_search_outlined, onTap: onPeople),
      ValueListenableBuilder<int>(valueListenable: unread,
        builder: (context, count, _) => _action(context, label: 'Messages',
          icon: Icons.chat_bubble_outline, onTap: onMessages, selected: activePage == 5, count: count)),
      ValueListenableBuilder<int>(valueListenable: invitations,
        builder: (context, pending, _) => ValueListenableBuilder<int>(
          valueListenable: unread,
          builder: (context, count, _) => _action(context, label: 'Notifications',
            icon: Icons.notifications_outlined, onTap: onNotifications,
            selected: activePage == 6, count: count + pending))),
      const SizedBox(width: 4),
      if (showName) ...[
        const SizedBox(height: 30, child: VerticalDivider(width: 16)),
        const SizedBox(width: 4),
      ],
      _account(context, showName),
    ],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final showName = !compact && area.maxWidth >= 780;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: EngiColors.border))),
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 24, vertical: compact ? 8 : 12),
        child: compact
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                const Expanded(child: EngiBrand(compact: true)),
                _actions(context, false),
              ]),
              const SizedBox(height: 8),
              _search(context),
            ])
          : Row(children: [
              Expanded(child: Align(alignment: Alignment.centerLeft,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560),
                  child: _search(context)))),
              const SizedBox(width: 16),
              _actions(context, showName),
            ]),
      ),
    );
  });
}
