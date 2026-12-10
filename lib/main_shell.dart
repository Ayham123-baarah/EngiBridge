import 'dart:async';

import 'package:flutter/material.dart';
import 'design_system/widgets/engi_sidebar_item.dart';
import 'services/auth_session.dart';
import 'services/favorites_store.dart';
import 'services/hardware_projects_repository.dart';
import 'models/hardware_project.dart';
import 'services/project_favorites_store.dart';
import 'services/messaging_repository.dart';
import 'services/messaging_realtime.dart';
import 'services/messaging_visibility.dart';
import 'models/messaging.dart';
import 'screens/messaging_activity_screen.dart';
import 'services/unread_messages_counter.dart';

import 'design_system/design_tokens.dart';
import 'design_system/widgets/engi_brand.dart';
import 'models/user_profile.dart';
import 'services/profile_repository.dart';
import 'widgets/edit_display_name_dialog.dart';
import 'screens/account_screen.dart';
import 'models/profile_identity.dart';
import 'services/profile_identity_repository.dart';
import 'design_system/widgets/profile_identity_header.dart';
import 'widgets/change_password_dialog.dart';
import 'screens/ai_tools_screen.dart';
import 'screens/home_screen.dart';
import 'screens/components_screen.dart';
import 'design_system/widgets/engi_workspace_header.dart';
import 'design_system/widgets/engi_workspace_stack.dart';
import 'screens/nest_administration_screen.dart';
import 'screens/messages_screen.dart';
import 'screens/recipient_search_dialog.dart';
import 'screens/public_profile_screen.dart';
import 'screens/hardware_projects_screen.dart';

/// Responsive application shell. Navigation and authentication are separate
/// from the content of each feature screen.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  static const _titles = <String>[
    'Home',
    'Projects',
    'Marketplace',
    'AI Tools',
    'Profile',
    'Messages',
    'Notifications',
  ];

  // Presentation order is independent of the stable page IDs used by Home.
  static const _navigationOrder = [0, 2, 1, 3, 5, 6];
  static const _icons = <IconData>[
    Icons.home_outlined,
    Icons.folder_open_outlined,
    Icons.storefront_outlined,
    Icons.build_outlined,
    Icons.person_outline,
    Icons.chat_bubble_outline,
    Icons.notifications_outlined,
  ];

  int currentIndex = 0;
  int navigationVersion = 0;
  final _workspaceKey = GlobalKey();
  (HardwareProject, bool)? _projectDetail;

  void _openProjectDetail(HardwareProject project, bool mine) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      currentIndex = 1;
      _projectDetail = (project, mine);
    });
  }

  void _closeProjectDetail() => setState(() { _projectDetail = null; });
  int _catalogRevision = 0;
  int _catalogNavigation = 0;
  int _projectRevision = 0, _homeSavedRevision = 0, _exploreProjectsVersion = 0;
  void _projectsChanged() {
    if (mounted) setState(() => _projectRevision++);
  }
  void _homeProjectSaved() {
    if (mounted) setState(() => _homeSavedRevision++);
  }
  void _browseProjects() {
    _exploreProjectsVersion++;
    changePage(1);
  }
  void _catalogChanged() {
    if (mounted) setState(() => _catalogRevision++);
  }
  String _catalogQuery = '';
  String? _catalogComponentId;
  bool _initialFavorites = false;
  AiToolsView _initialAiView = AiToolsView.list;
  final _headerSearch = TextEditingController();
  final _favorites = FavoritesStore(authSession);
  final _projectFavorites = ProjectFavoritesStore(const HardwareProjectsRepository());
  bool _isSigningOut = false;
  late final UnreadMessagesCounter _unread;
  StreamSubscription<Map<String, dynamic>>? _messageEvents;
  ChatConversation? _initialChat;
  late final int _realtimeLease;
  late final AuthUser? _realtimeOwner;
  late Future<UserProfile> _profileFuture;
  // Show a confirmed saved profile immediately without waiting for a new
  // FutureBuilder snapshot or for the user to refresh the whole page.
  UserProfile? _savedProfile;
  ProfileIdentity? _identity;
  bool _identityLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _favorites.load();
    unawaited(_projectFavorites.load());
    _loadProfile();
    _loadIdentity();
    final sessionUser = authSession.user;
    _realtimeOwner = sessionUser;
    final messaging = MessagingRepository();
    _unread = UnreadMessagesCounter(
      load: messaging.unreadCount,
      canRefresh: () {
        final lifecycle = WidgetsBinding.instance.lifecycleState;
        return mounted && !_isSigningOut && sessionUser != null &&
            identical(authSession.user, sessionUser) &&
            messagingCanRefresh(lifecycle);
      },
    )..start();
    _messageEvents = messagingRealtime.events.listen(_onMessageEvent);
    _realtimeLease = messagingRealtime.start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_messageEvents?.cancel());
    messagingRealtime.stop(lease: _realtimeLease);
    _unread.dispose();
    _favorites.dispose();
    _projectFavorites.dispose();
    _headerSearch.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_unread.refresh());
    }
  }

  void _onMessageEvent(Map<String, dynamic> event) {
    if (!mounted || !identical(authSession.user, _realtimeOwner)) return;
    if (event['type'] == 'ready' || event['type'] == 'changed') {
      unawaited(_unread.refresh());
    }
    if (event['type'] == 'changed' && event['incoming'] == true &&
        currentIndex != 5 && currentIndex != 6 && (ModalRoute.isCurrentOf(context) ?? false) &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('You have a new message'),
        action: SnackBarAction(label: 'View', onPressed: () {
          if (event['conversationId'] is String) {
            unawaited(_openNotificationChat(event['conversationId'] as String));
          } else {
            changePage(5);
          }
        }),
        duration: const Duration(seconds: 3),
      ));
    }
  }

  Future<void> _openNotificationChat(String id) async {
    final owner = authSession.user;
    final version = navigationVersion;
    try {
      final chat = await MessagingRepository().getConversation(id);
      if (!mounted || !identical(authSession.user, owner) ||
          version != navigationVersion) {
        return;
      }
      setState(() {
        _initialChat = chat;
        _projectDetail = null;
      currentIndex = 5;
        navigationVersion++;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Conversation unavailable.')));
      }
    }
  }

  void _loadProfile() {
    _savedProfile = null;
    _profileFuture = ProfileRepository(authSession).getCurrentProfile();
  }

  Future<void> _loadIdentity() async {
    setState(() => _identityLoading = true);
    try {
      final identity = await const ProfileIdentityRepository().mine();
      if (mounted) setState(() { _identity = identity; _identityLoading = false; });
    } catch (_) {
      if (mounted) setState(() => _identityLoading = false);
    }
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
    setState(() { _savedProfile = updated; _catalogRevision++; });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Display name updated.')),
    );
  }

  void changePage(int index) {
    if (index == currentIndex && index != 3 && _projectDetail == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _projectDetail = null;
      currentIndex = index;
      _initialChat = null;
      _initialFavorites = false;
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
      _projectDetail = null;
      currentIndex = 3;
      navigationVersion++;
    });
  }

  void _openFavorites() {
    setState(() {
      _initialFavorites = true;
      _catalogQuery = '';
      _catalogComponentId = null;
      _headerSearch.clear();
      _projectDetail = null;
      currentIndex = 4;
      navigationVersion++;
    });
  }

  void _openCatalogComponent(String id) {
    setState(() {
      _catalogQuery = '';
      _headerSearch.clear();
      _catalogComponentId = id;
      _catalogNavigation++;
      _projectDetail = null;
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
      _catalogNavigation++;
      _projectDetail = null;
      currentIndex = 2;
      navigationVersion++;
    });
  }

  Widget _desktopHeader(BuildContext context) => FutureBuilder<UserProfile>(
    future: _profileFuture,
    builder: (context, snapshot) => EngiWorkspaceHeader(
      controller: _headerSearch, onSubmitted: _searchCatalog,
      displayName: (_savedProfile ?? snapshot.data)?.displayName ?? authSession.user?.name,
    ),
  );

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

  Widget _activePage() {
    final detail = _projectDetail;
    return IndexedStack(index: detail == null ? 0 : 1, sizing: StackFit.expand, children: [
      TickerMode(enabled: detail == null, child: ExcludeFocus(excluding: detail != null,
        child: EngiWorkspaceStack(
          key: _workspaceKey, index: currentIndex, pageCount: _titles.length,
          retainedIndices: const {0, 1, 2}, pageBuilder: _page))),
      if (detail != null) HardwareProjectOverview(
        key: ValueKey('shell-project-${detail.$1.id}-${detail.$2}'),
        repository: const HardwareProjectsRepository(), project: detail.$1, mine: detail.$2,
        favorites: _favorites, projectFavorites: _projectFavorites,
        onSavedChanged: _homeProjectSaved, onBack: _closeProjectDetail)
      else const SizedBox.shrink(),
    ]);
  }

  Widget _page(int index) {
    final Widget page = switch (index) {
      0 => HomeScreen(onNavigate: changePage, onProductDetails: _openCatalogComponent,
        onAiTool: _openAiTool, catalogRevision: _catalogRevision, favorites: _favorites,
        projectFavorites: _projectFavorites, projectRevision: _projectRevision + _catalogRevision,
        onProjectSavedChanged: _homeProjectSaved, onBrowseProjects: _browseProjects,
         onOpenProject: (project) => _openProjectDetail(project, false),
        active: currentIndex == 0),
      1 => FutureBuilder<UserProfile>(
        future: _profileFuture,
        builder: (context, snapshot) => HardwareProjectsScreen(
          refreshVersion: _catalogRevision + _projectRevision, active: currentIndex == 1,
          favorites: _favorites,
          enableSaved: true, projectFavorites: _projectFavorites,
          savedVersion: _homeSavedRevision, exploreVersion: _exploreProjectsVersion,
          onProjectsChanged: _projectsChanged, onPreview: _openProjectDetail,
          displayName: (_savedProfile ?? snapshot.data)?.displayName ?? authSession.user?.name),
      ),
      2 => FutureBuilder<UserProfile>(
        future: _profileFuture,
        builder: (context, snapshot) => ComponentsScreen(
          favorites: _favorites, onOpenFavorites: _openFavorites,
           projectFavorites: _projectFavorites, onProjectSavedChanged: _homeProjectSaved,
          initialSearch: _catalogQuery, initialComponentId: _catalogComponentId,
          catalogRevision: _catalogRevision, active: currentIndex == 2,
          navigationRequest: _catalogNavigation, onCatalogChanged: _catalogChanged,
          displayName: (_savedProfile ?? snapshot.data)?.displayName ?? authSession.user?.name),
      ),
      4 => FutureBuilder<UserProfile>(
        future: _profileFuture,
        builder: (context, snapshot) => AccountScreen(
          displayName: (_savedProfile ?? snapshot.data)?.displayName ?? authSession.user?.name ?? 'My account',
          email: authSession.user?.email ?? '',
          role: authSession.user?.role ?? 'USER',
          favorites: _favorites, onProductDetails: _openCatalogComponent,
          projectFavorites: _projectFavorites, onProjectSavedChanged: _homeProjectSaved,
          initialFavorites: _initialFavorites,
          projectRevision: _projectRevision + _catalogRevision,
          onProjectsChanged: _projectsChanged,
          onEditName: _editProfile,
          identity: _identity, identityLoading: _identityLoading,
          onRetryIdentity: _loadIdentity,
          onIdentityChanged: (identity) => setState(() { _identity = identity; _catalogRevision++; }),
          onCatalogChanged: _catalogChanged,
          onChangePassword: _changePassword,
          onSignOut: _isSigningOut ? null : _signOut,
        ),
      ),
      5 => MessagesScreen(viewerId: authSession.user!.id, initialConversation: _initialChat,
        realtime: messagingRealtime, onUnreadChanged: () => unawaited(_unread.refresh()),
        onOpenListing: (id) => _openCatalogComponent('listing:$id')),
      6 => MessagingActivityScreen(repository: MessagingRepository(), realtime: messagingRealtime,
        onOpenConversation: _openNotificationChat, unreadCount: _unread,
        onProjectInvitationsChanged: _projectsChanged),
      _ => AiToolsScreen(initialView: _initialAiView),
    };
    if (index <= 2) return page;
    return TweenAnimationBuilder<double>(
      key: ValueKey<int>(navigationVersion),
      tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1.0 : .86, end: 1.0),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: page,
    );
  }

  Future<void> _findPeople() async {
    final viewer = authSession.user;
    if (viewer == null) return;
    final member = await showDialog<ChatParticipant>(context: context,
      builder: (_) => RecipientSearchDialog.profiles(
        search: const ProfileIdentityRepository().search));
    if (!mounted || member == null || !identical(authSession.user, viewer)) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
      PublicProfileScreen(userId: member.id, favorites: _favorites,
        projectFavorites: _projectFavorites, onSavedChanged: _homeProjectSaved,
        onListing: (id) {
          if (mounted) _openCatalogComponent('listing:$id');
        })));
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
    Widget item(int? count) => EngiSidebarItem(
      label: _titles[index], icon: _icons[index],
      selected: currentIndex == index, onTap: () => changePage(index),
      count: count, countDescription: index == 6 ? 'unread notifications' : 'unread messages',
      accentCount: true,
    );
    if (index != 5 && index != 6) return item(null);
    return ValueListenableBuilder<int>(
      valueListenable: _unread,
      builder: (_, count, _) => item(count),
    );
  }

  Widget _mobileNavIcon(int index) {
    if (index != 5 && index != 6) return Icon(_icons[index]);
    return ValueListenableBuilder<int>(
      valueListenable: _unread,
      builder: (_, count, _) => Badge(
        backgroundColor: EngiColors.accentDark,
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: Icon(_icons[index], semanticLabel: count > 0 ? '$count unread messages' : null),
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

  Widget _accountMenu(BuildContext context) {
    return FutureBuilder<UserProfile>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final profile = _savedProfile ?? snapshot.data;
        final loading = profile == null &&
            snapshot.connectionState != ConnectionState.done;
        final name = profile?.displayName ?? 'Profile unavailable';
        return Material(
          color: currentIndex == 4 ? EngiColors.accent.withValues(alpha: .20) : Colors.transparent,
          borderRadius: BorderRadius.circular(EngiRadius.md),
          child: InkWell(
            onTap: _isSigningOut ? null : () => changePage(4),
            borderRadius: BorderRadius.circular(EngiRadius.md),
            child: Tooltip(message: 'My profile',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Row(
              children: [
                if (loading || _isSigningOut)
                  const SizedBox(width: 36, height: 36, child: CircularProgressIndicator(strokeWidth: 2))
                else ProfileAvatar(name: name, url: _identity?.avatarUrl, radius: 18),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(loading ? 'Loading profile...' : name,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: EngiColors.canvas,
                          fontWeight: FontWeight.w600, fontSize: 13)),
                      Text('My profile',
                        style: const TextStyle(color: EngiColors.darkMuted,
                          fontSize: 11)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: EngiColors.canvas, size: 18),
              ],
            ),
          ),
            ),
          ),
        );
      },
    );
  }

  Widget _sidebar(BuildContext context) {
    final rule = EngiColors.canvas.withValues(alpha: 0.22);
    return SizedBox(
      width: EngiSidebar.width,
      child: Material(
        color: EngiColors.primary,
        child: Padding(
          padding: EngiSidebar.padding,
          child: LayoutBuilder(
            builder: (context, area) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _brand(context),
                const SizedBox(height: 18),
                Divider(color: rule, height: 1),
                const SizedBox(height: 14),
                Expanded(
                  child: ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                  child: ListView(
                    primary: false, padding: EdgeInsets.zero,
                    children: [
                      _navItem(context, 0),
                      ListTile(
                        key: const ValueKey('find-people'),
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                        leading: const Icon(Icons.person_search_outlined, size: 21),
                        title: const Text('Find people', style: TextStyle(fontSize: 13)),
                        onTap: _findPeople,
                      ),
                      for (final index in _navigationOrder.skip(1))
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
                  )),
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
              IconButton(key: const ValueKey('find-people-mobile'),
                tooltip: 'Find people', onPressed: _findPeople,
                icon: const Icon(Icons.person_search_outlined)),
              if (authSession.user?.role == 'ADMIN' || authSession.user?.role == 'OWNER')
                IconButton(tooltip: 'Administration', onPressed: _openAdministration,
                  icon: const Icon(Icons.admin_panel_settings_outlined)),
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
                          if (currentIndex != 1 && currentIndex != 2 && currentIndex != 4 && currentIndex != 5 && currentIndex != 6) _desktopHeader(context),
                          Expanded(child: _activePage()),
                        ],
                      )),
                    ],
                  )
                : Column(
                    children: [
                      if (currentIndex == 0)
                        EngiWorkspaceHeader(controller: _headerSearch,
                          onSubmitted: _searchCatalog, showWelcome: false),
                      Expanded(child: _activePage()),
                    ],
                  ),
          ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  selectedIndex: currentIndex == 4 ? _navigationOrder.length : _navigationOrder.indexOf(currentIndex),
                  onDestinationSelected: (index) => changePage(index == _navigationOrder.length ? 4 : _navigationOrder[index]),
                  labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
                  height: 72,
                  destinations: [
                    for (final i in [..._navigationOrder, 4])
                      NavigationDestination(
                        icon: _mobileNavIcon(i),
                        label: i == 6 ? 'Alerts' : _titles[i],
                      ),
                  ],
                ),
        );
      },
    );
  }
}
