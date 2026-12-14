import 'community_screen.dart';
import '../services/sound_service.dart';
import 'community_profile_panel.dart';
import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';
import '../l10n/engi_localization.dart';
import '../services/app_preferences.dart';
import '../models/marketplace_listing.dart';
import '../services/marketplace_repository.dart';
import '../widgets/seller_contact_dialog.dart';
import 'marketplace_screen.dart';
import '../models/profile_identity.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_animated_count.dart';
import '../design_system/widgets/engi_skeleton_rows.dart';
import 'profile_identity_editor.dart';
import 'public_profile_screen.dart';
import '../services/favorites_store.dart';
import '../services/project_favorites_store.dart';
import '../services/hardware_projects_repository.dart';
import 'favorites_screen.dart';
import 'hardware_projects_screen.dart';
import '../services/auth_session.dart';
import '../widgets/delete_account_dialog.dart';

enum AccountSection { editIdentity, overview, listings, favorites, projects, posts, contact, security, preferences }

const _sections = [
  (AccountSection.overview, Icons.dashboard_outlined, 'Overview'),
  (AccountSection.listings, Icons.inventory_2_outlined, 'My listings'),
  (AccountSection.favorites, Icons.favorite_border, 'My favorites'),
  (AccountSection.projects, Icons.folder_open_outlined, 'My projects'),
  (AccountSection.posts, Icons.forum_outlined, 'My posts'),
  (AccountSection.contact, Icons.contact_phone_outlined, 'Contact & privacy'),
  (AccountSection.security, Icons.lock_outline, 'Security'),
  (AccountSection.preferences, Icons.settings_outlined, 'Preferences'),
];

/// Private workspace for the signed-in account. Not a public seller profile.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.displayName, required this.email,
    required this.role, required this.onEditName, required this.onChangePassword,
    required this.onSignOut,
    this.repository = const MarketplaceRepository(), this.identity, this.identityLoading = false,
    this.onIdentityChanged, this.onRetryIdentity, this.favorites, this.onProductDetails, this.initialFavorites = false, this.initialSection = AccountSection.overview, this.onCatalogChanged,
    this.projectFavorites, this.onProjectSavedChanged,
    this.projectsRepository = const HardwareProjectsRepository(), this.projectRevision = 0,
    this.onProjectsChanged});

  final FavoritesStore? favorites;
  final ProjectFavoritesStore? projectFavorites;
  final VoidCallback? onProjectSavedChanged;
  final HardwareProjectsRepository projectsRepository;
  final int projectRevision;
  final VoidCallback? onProjectsChanged;
  final bool initialFavorites;
  final AccountSection initialSection;
  final VoidCallback? onCatalogChanged;
  final ValueChanged<String>? onProductDetails;
  final String displayName;
  final String email;
  final String role;
  final Future<void> Function() onEditName;
  final ProfileIdentity? identity;
  final bool identityLoading;
  final ValueChanged<ProfileIdentity>? onIdentityChanged;
  final VoidCallback? onRetryIdentity;
  final VoidCallback onChangePassword;
  final VoidCallback? onSignOut;
  final MarketplaceRepository repository;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  AccountSection _section = AccountSection.overview;
  late Future<List<MarketplaceListing>> _listings;
  bool _projectsVisited = false;

  @override
  void initState() {
    super.initState();
    _section = widget.initialFavorites && widget.favorites != null
        ? AccountSection.favorites : widget.initialSection;
    if (_section == AccountSection.favorites && widget.favorites == null) {
      _section = AccountSection.overview;
    }
    _projectsVisited = _section == AccountSection.projects;
    _listings = widget.repository.getMyListings();
  }

  void _select(AccountSection section) {
    if (_section == section) return;
    setState(() {
      _section = section;
      if (section == AccountSection.projects) _projectsVisited = true;
      if (section == AccountSection.overview) _listings = widget.repository.getMyListings();
    });
  }

  String get _role => switch (widget.role) {
    'OWNER' => 'Owner', 'ADMIN' => 'Administrator', _ => 'Member',
  };

  Widget _panel(Widget child) => Card(
    elevation: 0, margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg),
      side: BorderSide(color: Theme.of(context).dividerColor)),
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );

  TextStyle? _heading(BuildContext context) => Theme.of(context).textTheme.headlineSmall?.copyWith(
    fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary);

  Widget _identity(BuildContext context) => ProfileIdentityHeader(
    name: widget.displayName, identity: widget.identity, subtitle: '${context.tr(_role)} · ${context.tr('Your private account')}',
    actions: [
      OutlinedButton.icon(onPressed: widget.identityLoading ? null : widget.identity != null && widget.onIdentityChanged != null
        ? () => _select(AccountSection.editIdentity) : widget.onEditName,
        icon: const Icon(Icons.edit_outlined), label: const EngiText('Edit profile')),
      if (widget.identity != null) OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PublicProfileScreen(userId: widget.identity!.id, favorites: widget.favorites,
           projectFavorites: widget.projectFavorites, onSavedChanged: widget.onProjectSavedChanged))), icon: const Icon(Icons.visibility_outlined),
        label: const EngiText('View public profile')),
      if (widget.identity == null && widget.onRetryIdentity != null && !widget.identityLoading)
        TextButton(onPressed: widget.onRetryIdentity, child: const EngiText('Retry profile details')),
    ],
  );

  Widget _menu(BuildContext context, {required bool wide}) {
    if (!wide) {
      return SingleChildScrollView(scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(children: [
          for (final item in _sections)
            Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
              avatar: Icon(item.$2, size: 18),
              label: EngiText(item.$3), selected: _section == item.$1,
              onSelected: (_) => _select(item.$1))),
        ]),
      );
    }
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(padding: EdgeInsets.only(bottom: 12),
        child: EngiText('MY WORKSPACE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: .7))),
      for (final item in _sections)
        Padding(padding: const EdgeInsets.only(bottom: 4), child: Material(
          color: _section == item.$1 ? EngiColors.accent.withValues(alpha: .15) : Colors.transparent,
          borderRadius: BorderRadius.circular(EngiRadius.md),
          child: ListTile(
            selected: _section == item.$1,
            selectedColor: EngiColors.accentDark,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.md)),
            dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            leading: Icon(item.$2, size: 20),
            title: EngiText(item.$3, style: TextStyle(fontWeight: _section == item.$1 ? FontWeight.w700 : FontWeight.w500)),
            trailing: _section == item.$1 ? const Icon(Icons.chevron_right, size: 18) : null,
            onTap: () => _select(item.$1),
          ),
        )),
      const Divider(),
      ListTile(dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
        title: EngiText('Sign out', style: TextStyle(color: Theme.of(context).colorScheme.error)),
        onTap: widget.onSignOut),
    ]));
  }

  Widget _stat(BuildContext context, String label, int count, IconData icon) => _panel(Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: Theme.of(context).colorScheme.secondary, size: 24),
      const SizedBox(height: 10),
      EngiAnimatedCount(value: count, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
      EngiText(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  ));

  Widget _overview(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _identity(context),
    const SizedBox(height: 24),
    Row(children: [
      Expanded(child: EngiText('Marketplace activity', style: _heading(context))),
      TextButton(onPressed: () => _select(AccountSection.listings), child: const EngiText('Manage listings')),
    ]),
    const SizedBox(height: 10),
    FutureBuilder<List<MarketplaceListing>>(future: _listings, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const EngiSkeletonRows(stats: true);
      }
      if (snapshot.hasError) {
        return _panel(Column(children: [
        const EngiText('Could not load your listings.'),
        TextButton(onPressed: () => setState(() => _listings = widget.repository.getMyListings()), child: const EngiText('Retry')),
        ]));
      }
      final rows = snapshot.data ?? [];
      final stats = [
        ('All listings', rows.length, Icons.inventory_2_outlined),
        ('Published', rows.where((x) => x.displayStatus == 'approved').length, Icons.check_circle_outline),
        ('Pending review', rows.where((x) => x.displayStatus == 'pending').length, Icons.schedule),
        ('Sold', rows.where((x) => x.displayStatus == 'sold').length, Icons.sell_outlined),
      ];
      return LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth >= 650 ? 4 : 2;
        final width = (box.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final stat in stats) SizedBox(width: width, child: _stat(context, stat.$1, stat.$2, stat.$3)),
        ]);
      });
    }),
    const SizedBox(height: 24),
    EngiText('Personal information', style: _heading(context)),
    const SizedBox(height: 10),
    _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const EngiText('Display name', style: TextStyle(fontWeight: FontWeight.w600)),
      Text(widget.displayName),
      const Divider(height: 24),
      const EngiText('Sign-in email', style: TextStyle(fontWeight: FontWeight.w600)),
      SelectableText(widget.email.isEmpty ? 'Unavailable' : widget.email),
      const SizedBox(height: 6),
      const EngiText('Only visible in your private account.'),
    ])),
    const SizedBox(height: 24),
    EngiText('Your workspace', style: _heading(context)),
    const SizedBox(height: 10),
    _panel(Column(children: [
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.inventory_2_outlined),
        title: const EngiText('My listings'), subtitle: const EngiText('Manage the components you sell'),
        trailing: const Icon(Icons.chevron_right), onTap: () => _select(AccountSection.listings)),
      const Divider(),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.folder_open_outlined),
        title: const EngiText('My projects'), subtitle: const EngiText('Manage your own projects and shared projects'),
        trailing: const Icon(Icons.chevron_right), onTap: () => _select(AccountSection.projects)),
      const Divider(),
      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.forum_outlined),
        title: const EngiText('My posts'), subtitle: const EngiText('Manage your community contributions'),
        trailing: const Icon(Icons.chevron_right), onTap: () => _select(AccountSection.posts)),
    ])),
  ]);

  bool _deleting = false;

  Future<void> _deleteSelf() async {
    if (_deleting || widget.role == 'OWNER') return;
    final password = await confirmAccountDeletion(context, email: widget.email, administrative: false);
    if (!mounted || password == null || _deleting) return;
    setState(() => _deleting = true);
    try {
      await authSession.deleteAccount(password);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Widget _security(BuildContext context) => _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    EngiText('Security & sign-in', style: _heading(context)),
    const SizedBox(height: 12),
    ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.lock_outline),
      title: const EngiText('Change password'), subtitle: const EngiText('Update your password and sign in again on all devices.'),
      trailing: const Icon(Icons.chevron_right), onTap: widget.onChangePassword),
    const Divider(),
    ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
      title: const EngiText('Sign out'), subtitle: const EngiText('Sign out and revoke your active sessions.'),
      onTap: widget.onSignOut),
    if (widget.role != 'OWNER') ...[
      const Divider(),
      const SizedBox(height: 12),
      EngiText('Danger Zone', style: _heading(context)?.copyWith(color: Theme.of(context).colorScheme.error)),
      const SizedBox(height: 6),
      const EngiText('Permanently delete your account and associated personal data.'),
      const SizedBox(height: 12),
      Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
        key: const ValueKey('delete-own-account'),
        onPressed: _deleting ? null : _deleteSelf,
        style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
        icon: const Icon(Icons.delete_outline),
        label: EngiText(_deleting ? 'Deleting account…' : 'Delete Account'),
      )),
    ],
  ]));

  Widget _preferences(BuildContext context) => ListenableBuilder(
    listenable: appPreferences,
    builder: (context, _) => _panel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EngiText('Preferences', style: _heading(context)),
        const SizedBox(height: 8),
        const EngiText('Choose your display language and appearance.'),
        const SizedBox(height: 24),
        const Row(children: [Icon(Icons.language), SizedBox(width: 10), EngiText('Language')]),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 8, children: [
          ChoiceChip(key: const ValueKey('language-en'), label: const EngiText('English'),
            selected: appPreferences.locale.languageCode == 'en',
            onSelected: (_) => appPreferences.setLanguage('en')),
          ChoiceChip(key: const ValueKey('language-ar'), label: const Text('العربية'),
            selected: appPreferences.locale.languageCode == 'ar',
            onSelected: (_) => appPreferences.setLanguage('ar')),
        ]),
        const Divider(height: 36),
        const Row(children: [Icon(Icons.palette_outlined), SizedBox(width: 10), EngiText('Appearance')]),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 8, children: [
          for (final option in const [
            (ThemeMode.light, Icons.light_mode_outlined, 'Light'),
            (ThemeMode.dark, Icons.dark_mode_outlined, 'Dark'),
            (ThemeMode.system, Icons.settings_brightness, 'System'),
          ]) ChoiceChip(key: ValueKey('theme-${option.$1.name}'),
            avatar: Icon(option.$2, size: 18), label: EngiText(option.$3),
            selected: appPreferences.themeMode == option.$1,
            onSelected: (_) => appPreferences.setThemeMode(option.$1)),
        ]),
        const Divider(height:36),
        Text(context.isArabic?'الأصوات':'Sounds',style:Theme.of(context).textTheme.titleMedium),
        SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(context.isArabic?'مؤثرات صوتية':'Sound effects'),value:appPreferences.soundsEnabled,onChanged:appPreferences.setSoundsEnabled),
        Text('${context.isArabic?'مستوى الصوت':'Volume'} · ${(appPreferences.soundVolume*100).round()}%'),
        Slider(value:appPreferences.soundVolume,onChanged:appPreferences.soundsEnabled?appPreferences.setSoundVolume:null,
          onChangeEnd:appPreferences.soundsEnabled?(_) => soundService.play(EngiSound.interaction):null),
        for(final entry in {'interaction':context.isArabic?'التفاعلات والحفظ':'Interactions & saves',
          'send':context.isArabic?'الإرسال':'Outgoing messages & comments',
          'incoming':context.isArabic?'الرسائل الواردة':'Incoming messages',
          'notification':context.isArabic?'الإشعارات':'Notifications',
          'feedback':context.isArabic?'النجاح والأخطاء':'Success & errors'}.entries)
          SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(entry.value),value:appPreferences.soundCategories[entry.key] ?? false,
            onChanged:appPreferences.soundsEnabled?(value) => appPreferences.setSoundCategory(entry.key,value):null),
        OutlinedButton.icon(onPressed:appPreferences.soundsEnabled?() => soundService.play(EngiSound.interaction):null,
          icon:const Icon(Icons.volume_up_outlined),label:Text(context.isArabic?'تجربة الصوت':'Preview sound')),
        const SizedBox(height: 20),
        EngiText('Saved on this device.', style: Theme.of(context).textTheme.bodySmall),
      ],
    )),
  );

  Widget _content(BuildContext context) {
    if (_section == AccountSection.editIdentity && widget.identity != null && widget.onIdentityChanged != null) {
      return ProfileIdentityEditor(profile: widget.identity!, onChanged: widget.onIdentityChanged!,
        onEditName: widget.onEditName, onBack: () => _select(AccountSection.overview));
    }
    if (_section == AccountSection.listings) {
      return MarketplaceScreen(repository: widget.repository, embedded: true, onListingsChanged: widget.onCatalogChanged);
    }
    if (_section == AccountSection.favorites && widget.favorites != null) {
      return FavoritesScreen(store: widget.favorites!, onDetails: widget.onProductDetails);
    }
    if (_section == AccountSection.contact) {
      return SellerContactPage(displayName: widget.displayName, embedded: true,
        onManageCommunityBlocks: () => openCommunityBlockedMembers(context));
    }
    final body = switch (_section) {
      AccountSection.overview => _overview(context),
      AccountSection.posts => authSession.user == null ? const SizedBox.shrink() : CommunityProfilePanel(userId: authSession.user!.id),
      AccountSection.security => _security(context),
      AccountSection.preferences => _preferences(context),
      _ => const SizedBox.shrink(),
    };
    return EngiPageScroll(maxWidth: 1180, showBackToTop: true, child: body);
  }

  // Keep the project workspace mounted after the first visit so its query,
  // scroll position and cached results survive switches within the profile.
  Widget _workspaceContent(BuildContext context) {
    final showProjects = _section == AccountSection.projects;
    return IndexedStack(index: showProjects ? 1 : 0, sizing: StackFit.expand, children: [
      showProjects ? const SizedBox.shrink() : _content(context),
      if (_projectsVisited)
        TickerMode(enabled: showProjects, child: ExcludeFocus(excluding: !showProjects,
          child: HardwareProjectsScreen(
            embedded: true, active: showProjects,
            repository: widget.projectsRepository, refreshVersion: widget.projectRevision,
            displayName: widget.displayName, favorites: widget.favorites,
            projectFavorites: widget.projectFavorites, enableSaved: widget.projectFavorites != null,
            onProjectsChanged: widget.onProjectsChanged,
            onProjectSavedChanged: widget.onProjectSavedChanged,
          ),
        ))
      else const SizedBox.shrink(),
    ]);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, viewport) {
    final wide = viewport.maxWidth >= 900;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 20, 16, 8),
          child: EngiText('My profile', style: _heading(context))),
        if (wide)
          Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 242, child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: SingleChildScrollView(primary: false,
                padding: const EdgeInsets.fromLTRB(16, 16, 0, 16), child: _menu(context, wide: true)))),
            Expanded(child: _workspaceContent(context)),
          ]))
        else ...[
          _menu(context, wide: false),
          Expanded(child: _workspaceContent(context)),
        ],
      ],
    );
  });
}
