import 'package:flutter/material.dart';
import 'services/auth_session.dart';

import 'design_system/design_tokens.dart';
import 'design_system/widgets/engi_brand.dart';
import 'models/user_profile.dart';
import 'services/profile_repository.dart';
import 'widgets/edit_display_name_dialog.dart';
import 'widgets/seller_contact_dialog.dart';
import 'widgets/change_password_dialog.dart';
import 'screens/ai_tools_screen.dart';
import 'screens/home_screen.dart';
import 'screens/components_screen.dart';
import 'screens/nest_administration_screen.dart';

/// Responsive application shell. Navigation and authentication are separate
/// from the content of each feature screen.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _titles = <String>[
    'Home',
    'Projects',
    'Marketplace',
    'AI Tools',
  ];

  // Presentation order is independent of the stable page IDs used by Home.
  static const _navigationOrder = [0, 2, 1, 3];
  static const _icons = <IconData>[
    Icons.home_outlined,
    Icons.folder_open_outlined,
    Icons.storefront_outlined,
    Icons.build_outlined,
  ];

  int currentIndex = 0;
  int navigationVersion = 0;
  int _catalogRevision = 0;
  String _catalogQuery = '';
  String? _catalogComponentId;
  AiToolsView _initialAiView = AiToolsView.list;
  final _headerSearch = TextEditingController();
  bool _isSigningOut = false;
  late Future<UserProfile> _profileFuture;
  // Show a confirmed saved profile immediately without waiting for a new
  // FutureBuilder snapshot or for the user to refresh the whole page.
  UserProfile? _savedProfile;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _headerSearch.dispose();
    super.dispose();
  }

  void _loadProfile() {
    _savedProfile = null;
    _profileFuture = ProfileRepository(authSession).getCurrentProfile();
  }

  void _retryProfile() {
    setState(_loadProfile);
  }

  Future<void> _editProfile() async {
    UserProfile profile;
    try {
      profile = _savedProfile ?? await _profileFuture;
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile is unavailable. Please retry.')),
      );
      return;
    }

    if (!mounted) return;
    final updated = await showDialog<UserProfile>(
      context: context,
      builder: (context) => EditDisplayNameDialog(
        profile: profile,
        repository: ProfileRepository(authSession),
      ),
    );

    if (!mounted || updated == null) return;
    // The update API returned the saved row: put it directly in UI state.
    // FutureBuilder remains responsible for the initial network read.
    setState(() => _savedProfile = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Display name updated.')),
    );
  }

  Future<void> _editSellerContact() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SellerContactPage(
        displayName: _savedProfile?.displayName ?? authSession.user?.name ?? '',
      ),
    ));
    if (!mounted || saved != true) return;
    setState(() => _catalogRevision++);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Contact settings saved.')));
  }

  void changePage(int index) {
    if (index == currentIndex && index != 3) return;
    setState(() {
      currentIndex = index;
      _initialAiView = AiToolsView.list;
      _catalogQuery = '';
      _catalogComponentId = null;
      _headerSearch.clear();
      navigationVersion++;
    });
  }

  void _openAiTool(AiToolsView view) {
    setState(() {
      _initialAiView = view;
      _catalogQuery = '';
      _catalogComponentId = null;
      _headerSearch.clear();
      currentIndex = 3;
      navigationVersion++;
    });
  }

  void _openCatalogComponent(String id) {
    setState(() {
      _catalogQuery = '';
      _headerSearch.clear();
      _catalogComponentId = id;
      currentIndex = 2;
      navigationVersion++;
    });
  }

  void _searchCatalog(String value) {
    final query = value.trim();
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _catalogQuery = query;
      _catalogComponentId = null;
      currentIndex = 2;
      navigationVersion++;
    });
  }

  Widget _desktopHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: EngiContent.desktopInset,
        vertical: 12,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: EngiColors.border)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: EngiContent.maxWidth),
          child: Row(
            children: [
              Flexible(
                flex: 3,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: TextField(
                    controller: _headerSearch,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _searchCatalog,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search components...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: IconButton(
                        tooltip: 'Search marketplace',
                        onPressed: () => _searchCatalog(_headerSearch.text),
                        icon: const Icon(Icons.arrow_forward, size: 18),
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Expanded(
                flex: 2,
                child: FutureBuilder<UserProfile>(
                  future: _profileFuture,
                  builder: (context, snapshot) {
                    final profile = _savedProfile ?? snapshot.data;
                    final name = profile?.displayName.trim();
                    final firstName = name == null || name.isEmpty
                        ? null : name.split(RegExp(r'\s+')).first;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(firstName == null ? 'Welcome' : 'Welcome, $firstName',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                        Text('Engineering workspace',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _changePassword() {
    showDialog<void>(
      context: context,
      builder: (_) => const ChangePasswordDialog(),
    );
  }

  Future<void> _signOut() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);
    try {
      await authSession.signOut();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not clear saved session.')),
      );
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  Widget _legacyFeatureNotice(String title) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.construction_outlined, size: 46),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            const Text(
              'Engineering Projects is under development. Project creation and '
              'sharing will be available in a future release.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _activePage() {
    final Widget page = switch (currentIndex) {
      0 => HomeScreen(onNavigate: changePage, onProductDetails: _openCatalogComponent,
        onAiTool: _openAiTool, catalogRevision: _catalogRevision),
      1 => _legacyFeatureNotice('Engineering Projects'),
      2 => FutureBuilder<UserProfile>(
        future: _profileFuture,
        builder: (context, snapshot) => ComponentsScreen(
          initialSearch: _catalogQuery, initialComponentId: _catalogComponentId,
          catalogRevision: _catalogRevision,
          displayName: (_savedProfile ?? snapshot.data)?.displayName ?? authSession.user?.name),
      ),
      _ => AiToolsScreen(initialView: _initialAiView),
    };
    return KeyedSubtree(
      key: ValueKey<int>(navigationVersion),
      child: page,
    );
  }

  Future<void> _openAdministration() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const NestAdministrationScreen(),
    ));
    // Reviews and catalog changes may have happened while this route was open.
    // Refresh the active catalog without resetting navigation or filters.
    if (mounted) setState(() => _catalogRevision++);
  }

  Widget _brand(BuildContext context) => const EngiBrand(onBrown: true);

  Widget _navItem(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final selected = currentIndex == index;

    return Padding(
      padding: const EdgeInsets.only(bottom: EngiSpace.sm),
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(EngiRadius.sm),
        child: InkWell(
          onTap: () => changePage(index),
          borderRadius: BorderRadius.circular(EngiRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: EngiSpace.md,
              vertical: 12,
            ),
            child: Row(
              children: [
                Icon(
                  _icons[index],
                  size: 21,
                  color: selected ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _titles[index],
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? scheme.onPrimaryContainer
                          : scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _desktopNavigation(BuildContext context) {
    final base = Theme.of(context);
    final scheme = base.colorScheme.copyWith(
      surface: EngiColors.primary,
      onSurface: EngiColors.canvas,
      onSurfaceVariant: EngiColors.canvas,
      primary: EngiColors.canvas,
      onPrimary: EngiColors.primary,
      outlineVariant: EngiColors.primary,
    );
    return Theme(
      data: base.copyWith(
        colorScheme: scheme,
        textTheme: base.textTheme.apply(
          bodyColor: EngiColors.canvas,
          displayColor: EngiColors.canvas,
        ),
        iconTheme: const IconThemeData(color: EngiColors.canvas),
        listTileTheme: const ListTileThemeData(
          textColor: EngiColors.canvas,
          iconColor: EngiColors.canvas,
        ),
      ),
      child: Builder(builder: _sidebar),
    );
  }

  String _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return 'EB';
    return words.take(2).map((word) => String.fromCharCode(word.runes.first))
        .join().toUpperCase();
  }

  Widget _accountMenu(BuildContext context) {
    return FutureBuilder<UserProfile>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final profile = _savedProfile ?? snapshot.data;
        final loading = profile == null &&
            snapshot.connectionState != ConnectionState.done;
        final name = profile?.displayName ?? 'Profile unavailable';
        return PopupMenuButton<String>(
          tooltip: 'Account menu',
          enabled: !_isSigningOut,
          color: const Color(0xFFFFFBF3),
          surfaceTintColor: Colors.transparent,
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.md)),
          position: PopupMenuPosition.over,
          onSelected: (action) {
            switch (action) {
              case 'edit':
                _editProfile();
                break;
              case 'retry':
                _retryProfile();
                break;
              case 'contact':
                _editSellerContact();
                break;
              case 'password':
                _changePassword();
                break;
              case 'logout':
                _signOut();
                break;
            }
          },
          itemBuilder: (_) => [
            if (profile != null)
              const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.person_outline, size: 20), SizedBox(width: 12), Text('Edit display name')])),
            if (!loading && profile == null)
              const PopupMenuItem(value: 'retry', child: Row(children: [Icon(Icons.refresh, size: 20), SizedBox(width: 12), Text('Retry profile')])),
            const PopupMenuItem(value: 'contact', child: Row(children: [Icon(Icons.contact_phone_outlined, size: 20), SizedBox(width: 12), Text('Seller contact settings')])),
            const PopupMenuItem(value: 'password', child: Row(children: [Icon(Icons.lock_outline, size: 20), SizedBox(width: 12), Text('Change password')])),
            const PopupMenuDivider(),
            const PopupMenuItem(value: 'logout', child: Row(children: [Icon(Icons.logout, size: 20), SizedBox(width: 12), Text('Sign out')])),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: EngiColors.accent,
                  foregroundColor: EngiColors.accentInk,
                  child: loading || _isSigningOut
                      ? const SizedBox(width: 16, height: 16,
                          child: CircularProgressIndicator(
                            color: EngiColors.accentInk, strokeWidth: 2))
                      : Text(profile == null ? 'EB' : _initials(name),
                          style: const TextStyle(fontSize: 12,
                            fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(loading ? 'Loading profile...' : name,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: EngiColors.canvas,
                          fontWeight: FontWeight.w600, fontSize: 13)),
                      Text(profile != null ? 'My account' : 'Account options',
                        style: const TextStyle(color: EngiColors.darkMuted,
                          fontSize: 11)),
                    ],
                  ),
                ),
                const Icon(Icons.expand_more, color: EngiColors.canvas, size: 18),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sidebar(BuildContext context) {
    final rule = EngiColors.canvas.withValues(alpha: 0.22);
    return SizedBox(
      width: 220,
      child: Material(
        color: EngiColors.primary,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 8),
          child: LayoutBuilder(
            builder: (context, area) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _brand(context),
                const SizedBox(height: 18),
                Divider(color: rule, height: 1),
                const SizedBox(height: 14),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final index in _navigationOrder)
                        _navItem(context, index),
                      if (authSession.user?.role == 'ADMIN' ||
                          authSession.user?.role == 'OWNER') ...[
                        Divider(color: rule, height: 20),
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                          leading: const Icon(Icons.admin_panel_settings_outlined, size: 21),
                          title: const Text('Administration', style: TextStyle(fontSize: 13)),
                          onTap: _openAdministration,
                        ),
                      ],
                    ],
                  ),
                ),
                if (area.maxHeight >= 480)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: EngiBridgeDecoration(),
                  ),
                Divider(color: rule, height: 1),
                _accountMenu(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, viewport) {
        // Chrome can briefly report a near-zero viewport while switching
        // responsive presets. Do not lay out a toolbar or navigation bar
        // until there is enough space for their controls.
        if (viewport.maxWidth < 320 || viewport.maxHeight < 200) {
          return ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: const SizedBox.expand(),
          );
        }
        final desktop = viewport.maxWidth >= EngiBreakpoints.desktop;

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: desktop ? null : AppBar(
            title: const EngiBrand(compact: true),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Account menu',
                enabled: !_isSigningOut,
                icon: const Icon(Icons.account_circle_outlined),
                onSelected: (action) {
                  switch (action) {
                    case 'contact': _editSellerContact(); break;
                    case 'password': _changePassword(); break;
                    case 'edit': _editProfile(); break;
                    case 'admin': _openAdministration(); break;
                    case 'logout': _signOut(); break;
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit display name')),
                  const PopupMenuItem(value: 'contact', child: Text('Seller contact settings')),
                  const PopupMenuItem(value: 'password', child: Text('Change password')),
                  if (authSession.user?.role == 'ADMIN' ||
                      authSession.user?.role == 'OWNER')
                    const PopupMenuItem(value: 'admin', child: Text('Administration')),
                  const PopupMenuDivider(),
                  const PopupMenuItem(value: 'logout', child: Text('Sign out')),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            child: desktop
                ? Row(
                    children: [
                      _desktopNavigation(context),
                      Expanded(child: Column(
                        children: [
                          if (currentIndex != 2) _desktopHeader(context),
                          Expanded(child: _activePage()),
                        ],
                      )),
                    ],
                  )
                : Column(
                    children: [
                      if (currentIndex == 0)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: TextField(
                            controller: _headerSearch,
                            textInputAction: TextInputAction.search,
                            onSubmitted: _searchCatalog,
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: 'Search components...',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: IconButton(
                                tooltip: 'Search marketplace',
                                onPressed: () => _searchCatalog(_headerSearch.text),
                                icon: const Icon(Icons.arrow_forward),
                              ),
                            ),
                          ),
                        ),
                      Expanded(child: _activePage()),
                    ],
                  ),
          ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  selectedIndex: _navigationOrder.indexOf(currentIndex),
                  onDestinationSelected: (index) => changePage(_navigationOrder[index]),
                  height: 72,
                  destinations: [
                    for (final i in _navigationOrder)
                      NavigationDestination(
                        icon: Icon(_icons[i]),
                        label: _titles[i],
                      ),
                  ],
                ),
        );
      },
    );
  }
}
