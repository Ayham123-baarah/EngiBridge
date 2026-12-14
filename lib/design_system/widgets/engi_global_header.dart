import '../../l10n/engi_localization.dart';
import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_brand.dart';
import 'profile_identity_header.dart';

enum GlobalAccountAction { profile, listings, projects, favorites, settings, security, administration, signOut }

/// Global navigation utilities, separate from feature-specific search filters.
class EngiGlobalHeader extends StatelessWidget {
  const EngiGlobalHeader({super.key, required this.controller,
    required this.onSearch, required this.onMessages,
    required this.onNotifications, required this.onAccount, required this.name,
    required this.unread, required this.invitations, this.communityUnread, this.username = '',
    this.avatarUrl, this.admin = false, this.compact = false, this.activePage = 0,
    this.messagesKey, this.notificationsKey, this.messagesOpen = false, this.notificationsOpen = false,
    this.searchOverride, this.searchHint = 'Search EngiBridge...'});

  final TextEditingController controller;
  final Widget? searchOverride;
  final String searchHint;
  final ValueChanged<String> onSearch;
  final VoidCallback onMessages, onNotifications;
  final ValueChanged<GlobalAccountAction> onAccount;
  final String name, username;
  final String? avatarUrl;
  final ValueNotifier<int> unread, invitations;
  final ValueNotifier<int>? communityUnread;
  final bool admin, compact;
  final int activePage;
  final Key? messagesKey, notificationsKey;
  final bool messagesOpen, notificationsOpen;

  Widget _search(BuildContext context) => SizedBox(height: 48, child: searchOverride ?? TextField(
    key: const ValueKey('global-search'),
    controller: controller,
    textInputAction: TextInputAction.search,
    readOnly: true,
    textAlignVertical: TextAlignVertical.center,
    onTap: () => onSearch(controller.text),
    onSubmitted: onSearch,
    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    decoration: InputDecoration(
      hintText: context.tr(searchHint),
      isDense: true, filled: true,
      fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
      prefixIcon: const Icon(Icons.search, size: 20),
      suffixIcon: compact ? IconButton(tooltip: 'Submit global search',
        onPressed: () => onSearch(controller.text), icon: const Icon(Icons.search, size: 18))
        : Padding(padding: const EdgeInsetsDirectional.only(end: 10), child: Center(widthFactor: 1,
            child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(5)), child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Text(Theme.of(context).platform == TargetPlatform.macOS ? '⌘ K' : 'Ctrl K',
                style: Theme.of(context).textTheme.labelSmall))))),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(EngiRadius.md)),
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
    ),
  ));

  Widget _action(BuildContext context, {required String label,
    required IconData icon, required VoidCallback onTap, bool selected = false,
    int count = 0, Key? actionKey}) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      key: actionKey,
      tooltip: count > 0
          ? context.isArabic
            ? '${context.tr(label)} ($count غير مقروءة أو قيد الانتظار)'
            : '$label ($count unread or pending)'
          : context.tr(label),
      isSelected: selected,
      onPressed: onTap,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.all(8),
        backgroundColor: selected ? EngiColors.accent.withValues(alpha: .16) : null,
        foregroundColor: selected ? scheme.secondary : scheme.onSurface,
      ),
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: EngiColors.accentDark,
        textColor: Colors.white,
        label: Text(count > 99 ? '99+' : '$count'),
        child: Icon(icon, size: 23),
      ),
    );
  }

  PopupMenuItem<GlobalAccountAction> _menuItem(GlobalAccountAction action,
    IconData icon, String label) => PopupMenuItem(
      value: action,
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        Icon(icon, size: 20, color: action == GlobalAccountAction.signOut ? Colors.red.shade700 : null),
        const SizedBox(width: 12),
        Expanded(child: EngiText(label, style: TextStyle(color: action == GlobalAccountAction.signOut ? Colors.red.shade700 : null))),
      ]),
    );

  Widget _account(BuildContext context, bool showName) {
    final theme = Theme.of(context);
    return PopupMenuButton<GlobalAccountAction>(
      key: const ValueKey('global-account-menu'),
      color: theme.colorScheme.surface,
      elevation: 14,
      shadowColor: theme.colorScheme.shadow.withValues(alpha: .20),
      menuPadding: const EdgeInsets.symmetric(vertical: 8),
      tooltip: context.tr('Account menu'),
      position: PopupMenuPosition.under,
      offset: const Offset(0, 8),
      constraints: const BoxConstraints(minWidth: 270, maxWidth: 320),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg),
        side: BorderSide(color: theme.colorScheme.outlineVariant)),
      onSelected: onAccount,
      itemBuilder: (_) => [
        PopupMenuItem<GlobalAccountAction>(value: GlobalAccountAction.profile, height: 76, padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
          ProfileAvatar(name: name, url: avatarUrl, radius: 24),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              if (username.isNotEmpty)
                Text('@$username', textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall),
            ])),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right, size: 18, color: theme.colorScheme.onSurfaceVariant),
        ])),
        const PopupMenuDivider(height: 9),
        _menuItem(GlobalAccountAction.profile, Icons.person_outline, 'My profile'),
        _menuItem(GlobalAccountAction.listings, Icons.inventory_2_outlined, 'My listings'),
        _menuItem(GlobalAccountAction.projects, Icons.folder_open_outlined, 'My projects'),
        _menuItem(GlobalAccountAction.favorites, Icons.favorite_border, 'Favorites'),
        const PopupMenuDivider(height: 9),
        _menuItem(GlobalAccountAction.settings, Icons.settings_outlined, 'Settings & privacy'),
        _menuItem(GlobalAccountAction.security, Icons.lock_outline, 'Security'),
        if (admin) ...[
          _menuItem(GlobalAccountAction.administration, Icons.admin_panel_settings_outlined, 'Administration'),
        ],
        const PopupMenuDivider(height: 9),
        _menuItem(GlobalAccountAction.signOut, Icons.logout, 'Sign out'),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(color: showName ? theme.colorScheme.surfaceContainerLow : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
          border: showName ? Border.all(color: Theme.of(context).colorScheme.outlineVariant) : null),
        padding: EdgeInsets.symmetric(horizontal: showName ? 10 : 4, vertical: 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ProfileAvatar(name: name, url: avatarUrl, radius: 18),
          if (showName) ...[
            const SizedBox(width: 9),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 130),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                if (username.isNotEmpty) Text('@$username', textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ])),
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
      ValueListenableBuilder<int>(valueListenable: unread,
        builder: (context, count, _) => _action(context, label: 'Messages',
          icon: Icons.chat_bubble_outline, onTap: onMessages, selected: activePage == 5 || messagesOpen, count: count, actionKey: messagesKey)),
      const SizedBox(width: 10),
      ValueListenableBuilder<int>(valueListenable: invitations,
        builder: (context, pending, _) => ValueListenableBuilder<int>(
          valueListenable: unread,
          builder: (context, count, _) => ValueListenableBuilder<int>(
            valueListenable: communityUnread ?? invitations,
            builder: (context, community, _) => _action(context, label: 'Notifications',
              icon: Icons.notifications_outlined, onTap: onNotifications,
              selected: activePage == 6 || notificationsOpen, count: count + pending + (communityUnread == null ? 0 : community), actionKey: notificationsKey)))),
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
    final inset = compact ? 12.0 : ((area.maxWidth - EngiContent.maxWidth) / 2)
      .clamp(EngiContent.desktopInset, double.infinity).toDouble();
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: .12),
      child: Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant))),
        padding: EdgeInsets.symmetric(horizontal: inset, vertical: compact ? 8 : 10),
        child: compact
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                const Expanded(child: EngiBrand(compact: true)),
                _actions(context, false),
              ]),
              const SizedBox(height: 8),
              _search(context),
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(child: Align(alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480),
                  child: _search(context)))),
              const SizedBox(width: 24),
              _actions(context, showName),
            ]),
      ),
    );
  });
}
