import 'services/sound_service.dart';
import 'config/feature_flags.dart';
import 'l10n/engi_localization.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'design_system/widgets/engi_animated_sidebar.dart';
import 'design_system/widgets/engi_sidebar_item.dart';
import 'services/auth_session.dart';
import 'services/community_repository.dart';
import 'services/favorites_store.dart';
import 'services/hardware_projects_repository.dart';
import 'models/hardware_project.dart';
import 'services/project_favorites_store.dart';
import 'services/messaging_repository.dart';
import 'services/messaging_realtime.dart';
import 'services/messaging_visibility.dart';
import 'models/messaging.dart';
import 'screens/messaging_activity_screen.dart';
import 'screens/marketplace_orders_screen.dart';
import 'services/unread_messages_counter.dart';

import 'design_system/design_tokens.dart';
import 'design_system/widgets/engi_brand.dart';
import 'models/user_profile.dart';
import 'services/profile_repository.dart';
import 'widgets/edit_display_name_dialog.dart';
import 'screens/account_screen.dart';
import 'models/profile_identity.dart';
import 'services/profile_identity_repository.dart';
import 'widgets/change_password_dialog.dart';
import 'screens/ai_tools_screen.dart';
import 'screens/home_screen.dart';
import 'screens/components_screen.dart';
import 'design_system/widgets/engi_global_header.dart';
import 'design_system/widgets/engi_context_search.dart';
import 'design_system/widgets/engi_workspace_header.dart';
import 'screens/community_screen.dart';
import 'screens/community_activity_panel.dart';
import 'screens/workspace_global_search.dart';
import 'design_system/widgets/engi_floating_messenger.dart';
import 'design_system/widgets/engi_workspace_stack.dart';
import 'screens/nest_administration_screen.dart';
import 'screens/messages_screen.dart';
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
    'Community',
  ];

  // Presentation order is independent of the stable page IDs used by Home.
  static const _navigationOrder = [0, 2, 1, 7, if (aiToolsPreviewEnabled) 3];
  static const _icons = <IconData>[
    Icons.home_outlined,
    Icons.folder_open_outlined,
    Icons.storefront_outlined,
    Icons.build_outlined,
    Icons.person_outline,
    Icons.chat_bubble_outline,
    Icons.notifications_outlined,
    Icons.groups_outlined,
  ];

  int currentIndex = 0;
  bool _sidebarCollapsed = false;
  bool _panelOpen = false;
  bool _messagesOpen = false, _notificationsOpen = false;
  bool _messengerMinimized = false, _messengerExpanded = false;
  int _chatRequest = 0;
  final _messagesKey = GlobalKey();
  final _notificationsKey = GlobalKey();
  int navigationVersion = 0;
  final _workspaceKey = GlobalKey();
  (HardwareProject, bool)? _projectDetail;
  String? _focusProjectComment,_focusProjectParent;
  int _focusProjectRequest=0;

  void _openProjectDetail(HardwareProject project, bool mine, {String? commentId,String? parentId}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      currentIndex = 1;
      _projectDetail = (project, mine);
      _focusProjectComment=commentId; _focusProjectParent=parentId;
      if (commentId!=null) { _focusProjectRequest++; }
    });
  }

  void _openMessagedProject(HardwareProject project) {
    if (_messagesOpen && !_messengerMinimized) _minimizeMessenger();
    _openProjectDetail(project, false);
  }

  void _closeProjectDetail() => setState(() { _projectDetail = null; });
  int _catalogRevision = 0;
  int _catalogNavigation = 0;
  int _projectRevision = 0, _homeSavedRevision = 0, _exploreProjectsVersion = 0;
  void _projectsChanged() {
    if (mounted) {
      setState(() => _projectRevision++);
      unawaited(_invitations.refresh());
    }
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
  AccountSection _accountSection = AccountSection.overview;
  AiToolsView _initialAiView = AiToolsView.list;
  int _toolSelection = 0;
  final _headerSearch = TextEditingController();
  final _marketSearch = EngiContextSearch('Search components...');
  final _projectsSearch = EngiContextSearch('Search projects...');
  final _toolsSearch = EngiContextSearch('Search tools...');
  final _marketKey = GlobalKey<ComponentsScreenState>();
  final _projectsKey = GlobalKey<HardwareProjectsScreenState>();
  final _toolsQuery = ValueNotifier<String>('');
  final _favorites = FavoritesStore(authSession);
  final _projectFavorites = ProjectFavoritesStore(const HardwareProjectsRepository());
  bool _isSigningOut = false;
  late final UnreadMessagesCounter _unread;
  late final UnreadMessagesCounter _invitations;
  late final UnreadMessagesCounter _communityUnread;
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
    _invitations = UnreadMessagesCounter(
      interval: const Duration(seconds: 8), onLoaded: _onInvitationSound,
      load: () async {
        final rows = await const HardwareProjectsRepository().invitations();
        final pending=rows.where((row) => row['status'] == 'PENDING').toList();
        if (mounted && identical(sessionUser,authSession.user)) { _pendingInvitations=pending; }
        return pending.length;
      },
      canRefresh: () => mounted && !_isSigningOut && sessionUser != null &&
        identical(authSession.user, sessionUser) &&
        messagingCanRefresh(WidgetsBinding.instance.lifecycleState),
    )..start();
    _communityUnread = UnreadMessagesCounter(interval: const Duration(seconds: 8), onLoaded: _onCommunitySound,
      load: _loadActivityCount,
      canRefresh: () => mounted && !_isSigningOut && sessionUser != null &&
        identical(authSession.user,sessionUser) && messagingCanRefresh(WidgetsBinding.instance.lifecycleState),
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
    _invitations.dispose();
    _communityUnread.dispose();
    _toastTimer?.cancel();
    _favorites.dispose();
    _projectFavorites.dispose();
    _headerSearch.dispose();
    _marketSearch.dispose();
    _projectsSearch.dispose();
    _toolsSearch.dispose();
    _toolsQuery.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_unread.refresh());
      unawaited(_invitations.refresh());
      unawaited(_communityUnread.refresh());
    }
  }

  int? _lastInvitationCount;
  List<Map<String,dynamic>> _pendingInvitations=[];
  Set<String>? _seenActivityKeys;
  List<Map<String,dynamic>> _activitySnapshot=[];
  Map<String,dynamic>? _activityToast;
  Timer? _toastTimer;

  Future<int> _loadActivityCount() async {
    final owner=authSession.user;
    final data=await CommunityRepository().activity();
    if (mounted && identical(owner,authSession.user)) {
      _activitySnapshot=communityItems(data);
    }
    return data['unread'] as int;
  }
  String _activityKey(Map<String,dynamic> row)=>'${row['id']}:${row['createdAt']}';

  void _dismissActivityToast() {
    _toastTimer?.cancel();
    if (mounted && _activityToast!=null) {
      setState(()=>_activityToast=null);
    }
  }
  void _showActivityToast(Map<String,dynamic> item) {
    if (!mounted || _notificationsOpen || _panelOpen || _isSigningOut ||
        !(ModalRoute.isCurrentOf(context) ?? false) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _toastTimer?.cancel();
    setState(()=>_activityToast=item);
    _toastTimer=Timer(const Duration(seconds:5),_dismissActivityToast);
  }
  void _onCommunitySound(int count) {
    final before=_seenActivityKeys;
    _seenActivityKeys=_activitySnapshot.map(_activityKey).toSet();
    if (before==null || count==0) return;
    final fresh=_activitySnapshot.where((row)=>row['unread']==true && !before.contains(_activityKey(row))).firstOrNull;
    if (fresh!=null) {
      soundService.play(EngiSound.notification);
      _showActivityToast(fresh);
    }
  }
  void _onInvitationSound(int count) {
    if (_lastInvitationCount != null && count>_lastInvitationCount!) {
      soundService.play(EngiSound.notification);
      final invitation=_pendingInvitations.firstOrNull;
      final project=invitation?['project'];
      _showActivityToast({'kind':'TEAM_INVITATION','createdAt':DateTime.now().toIso8601String(),
        if (project is Map) 'author':project['owner'],
        if (project is Map) 'preview':project['title']});
    }
    _lastInvitationCount=count;
  }
  Future<void> _showMessageToast(String? id) async {
    final owner=authSession.user;
    final item=<String,dynamic>{'kind':'NEW_MESSAGE','conversationId':id,
      'createdAt':DateTime.now().toIso8601String()};
    _showActivityToast(item);
    if (id==null || owner==null || !identical(_activityToast,item)) return;
    try {
      final conversation=await MessagingRepository().getConversation(id);
      if (!mounted || !identical(authSession.user,owner) || !identical(_activityToast,item) ||
          _notificationsOpen || _panelOpen) { return; }
      final peer=conversation.otherParticipant(owner.id);
      setState(()=>_activityToast={...item,'author':{'id':peer.id,'name':peer.name,'username':peer.username,
        'avatarUrl':Uri.tryParse(peer.avatarUrl??'')?.path}});
    } catch (_) { /* A generic message notice is still useful. */ }
  }

  Future<void> _tapActivityToast(Map<String,dynamic> item) async {
    _dismissActivityToast();
    final owner=authSession.user;
    if (item['kind']=='NEW_MESSAGE' && item['conversationId'] is String) {
      await _openNotificationChat(item['conversationId'] as String);
      return;
    }
    final hasTarget=item['projectId'] is String || item['postId'] is String ||
      item['listingId'] is String || item['orderId'] is String || item['kind']=='FOLLOW';
    if (!hasTarget) { await _quickNotifications(); return; }
    try {
      if (item['unread']==true) {
        await CommunityRepository().markActivityItemRead(item['id'] as String,item['createdAt'] as String);
      }
    } catch (_) { /* Navigation is still available. */ }
    if (!mounted || !identical(owner,authSession.user)) return;
    unawaited(_communityUnread.refresh());
    await _openActivity(item);
  }

  void _onMessageEvent(Map<String, dynamic> event) {
    if (!mounted || !identical(authSession.user, _realtimeOwner)) return;
    if (event['type'] == 'ready' || event['type'] == 'changed') {
      unawaited(_unread.refresh());
      unawaited(_invitations.refresh());
    }
    if (event['type'] == 'activity_changed' || event['type'] == 'ready') {
      unawaited(_communityUnread.refresh());
      unawaited(_invitations.refresh());
    }
    if (event['type'] == 'changed' && event['incoming'] == true && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      soundService.play(EngiSound.incoming);
    }
    if (event['type'] == 'changed' && event['incoming'] == true &&
        (!_messagesOpen || _messengerMinimized) && !_notificationsOpen && (ModalRoute.isCurrentOf(context) ?? false) &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      unawaited(_showMessageToast(event['conversationId'] as String?));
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
      _openChat(chat);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: EngiText('Conversation unavailable.')));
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
        const SnackBar(content: EngiText('Profile is unavailable. Please retry.')),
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
      const SnackBar(content: EngiText('Display name updated.')),
    );
  }

  void changePage(int index) {
    if (index == 3 && !aiToolsPreviewEnabled) return;
    if (index == 5) { _showMessenger(); return; }
    if (index == 6) { unawaited(_quickNotifications()); return; }
    if (index == currentIndex && index != 3 && _projectDetail == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (index == 3) {
      _toolsSearch.controller.clear();
      _toolsQuery.value = '';
    }
    setState(() {
      _projectDetail = null;
      currentIndex = index;
      _accountSection = AccountSection.overview;
      _initialAiView = AiToolsView.list;
      _catalogQuery = '';
      _catalogComponentId = null;
      _headerSearch.clear();
      navigationVersion++;
    });
  }

  void _openAiTool(AiToolsView view) {
    if (!aiToolsPreviewEnabled) return;
    _toolsSearch.controller.clear();
    _toolsQuery.value = '';
    setState(() {
      _toolSelection++;
      _initialAiView = view;
      _catalogQuery = '';
      _catalogComponentId = null;
      _headerSearch.clear();
      _projectDetail = null;
      currentIndex = 3;
      navigationVersion++;
    });
  }

  void _openFavorites() => _openAccountSection(AccountSection.favorites);

  void _openAccountSection(AccountSection section) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _accountSection = section;
      _catalogQuery = '';
      _catalogComponentId = null;
      _headerSearch.clear();
      _projectDetail = null;
      currentIndex = 4;
      navigationVersion++;
    });
  }

  void _accountAction(GlobalAccountAction action) {
    switch (action) {
      case GlobalAccountAction.profile:
        _openAccountSection(AccountSection.overview);
      case GlobalAccountAction.listings:
        _openAccountSection(AccountSection.listings);
      case GlobalAccountAction.projects:
        _openAccountSection(AccountSection.projects);
      case GlobalAccountAction.favorites:
        _openFavorites();
      case GlobalAccountAction.settings:
        _openAccountSection(AccountSection.preferences);
      case GlobalAccountAction.security:
        _openAccountSection(AccountSection.security);
      case GlobalAccountAction.administration:
        if (const ['ADMIN', 'OWNER'].contains(authSession.user?.role)) {
          unawaited(_openAdministration());
        }
      case GlobalAccountAction.signOut:
        unawaited(_signOut());
    }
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

  EngiContextSearch? get _contextSearch => switch (currentIndex) {
    2 => _marketSearch,
    1 => _projectDetail == null ? _projectsSearch : null,
    3 => _toolsSearch,
    _ => null,
  };

  void _globalSearch(String value) {
    final binding = _contextSearch;
    if (binding != null) {
      binding.focusNode.requestFocus();
      return;
    }
    unawaited(_showGlobalSearch(value,
      scope: currentIndex == 1 ? WorkspaceSearchScope.projects : currentIndex == 2 ? WorkspaceSearchScope.components : WorkspaceSearchScope.all,
      lockedScope: currentIndex == 1 || currentIndex == 2, communityOnly: currentIndex == 7));
  }

  Widget? _contextSearchField() {
    final binding = _contextSearch;
    if (binding == null) return null;
    final page = currentIndex;
    return ValueListenableBuilder<String>(key: ValueKey('context-search-$page'),
      valueListenable: binding, builder: (context, hint, _) => EngiWorkspaceHeader(
        controller: binding.controller, focusNode: binding.focusNode,
        inline: true, shellField: true, showWelcome: false, hint: hint,
        recentSearches: binding.recentSearches,
        maxLength: page == 1 ? 160 : null,
        suggestions: page == 2 ? (query) => _marketKey.currentState?.searchSuggestions(query) ?? [] : null,
        onSuggestionSelected: page == 2 ? (value) => _marketKey.currentState?.selectSearchSuggestion(value) : null,
        onChanged: (value) {
          if (page == 2) { _marketKey.currentState?.searchChanged(value); }
          else if (page == 1) { _projectsKey.currentState?.searchChanged(value); }
          else { _toolsQuery.value = value; }
        },
        onSubmitted: (value) {
          if (page == 2) { _marketKey.currentState?.submitSearch(value); }
          else if (page == 1) { _projectsKey.currentState?.submitSearch(value); }
          else { _toolsQuery.value = value; }
          binding.focusNode.unfocus();
        },
        onClear: () {
          binding.controller.clear();
          if (page == 2) { _marketKey.currentState?.clearSearch(); }
          else if (page == 1) { _projectsKey.currentState?.clearSearch(); }
          else { _toolsQuery.value = ''; }
        },
      ));
  }

  Future<void> _showGlobalSearch(String value, {WorkspaceSearchScope scope = WorkspaceSearchScope.all, bool lockedScope = false, bool communityOnly = false}) async {
    if (_panelOpen) return;
    final owner = authSession.user;
    if (owner == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final query = value.trim();
    _panelOpen = true;
    WorkspaceSearchResult? result;
    try {
      result = await showDialog<WorkspaceSearchResult>(context: context,
        builder: (_) => WorkspaceGlobalSearch(initialQuery: query.length <= 80 ? query : query.substring(0, 80),
          initialScope: scope, lockedScope: lockedScope, communityOnly: communityOnly));
    } finally { _panelOpen = false; }
    if (!mounted || !identical(authSession.user, owner) || result == null) return;
    _headerSearch.clear();
    switch (result.scope) {
      case WorkspaceSearchScope.components:
        _openCatalogComponent(result.id);
      case WorkspaceSearchScope.projects:
        final project = result.project;
        if (project != null) _openProjectDetail(project, false);
      case WorkspaceSearchScope.people:
        await _openMemberProfile(result.id);
      case WorkspaceSearchScope.posts:
        await openCommunityView(context,postId: result.id);
      case WorkspaceSearchScope.all:
        break;
    }
  }

  void _showMessenger() {
    if (authSession.user == null || _panelOpen) return;
    setState(() { _messagesOpen = true; _messengerMinimized = false; });
  }

  void _openChat(ChatConversation chat) {
    if (authSession.user == null) return;
    setState(() {
      _initialChat = chat;
      _chatRequest++;
      _messagesOpen = true;
      _messengerMinimized = false;
    });
  }

  void _minimizeMessenger() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _messengerMinimized = !_messengerMinimized);
  }

  void _closeMessenger() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _messagesOpen = false;
      _messengerMinimized = false;
      _messengerExpanded = false;
      _initialChat = null;
    });
  }

  Widget _floatingMessenger() {
    final owner = authSession.user;
    if (owner == null) return const SizedBox.shrink();
    return EngiFloatingMessenger(
      key: const ValueKey('workspace-messenger'),
      minimized: _messengerMinimized, expanded: _messengerExpanded,
      onMinimize: _minimizeMessenger,
      onExpand: () => setState(() => _messengerExpanded = !_messengerExpanded),
      onClose: _closeMessenger,
      child: MessagesScreen(
        key: ValueKey(owner.id), viewerId: owner.id,
        initialConversation: _initialChat, conversationRequest: _chatRequest,
        floating: true, active: !_messengerMinimized,
        realtime: messagingRealtime, onUnreadChanged: () => unawaited(_unread.refresh()),
        onOpenProject: _openMessagedProject,
        onOpenListing: (id) {
          if (MediaQuery.sizeOf(context).width < 760 && !_messengerMinimized) {
            _minimizeMessenger();
          }
          _openCatalogComponent('listing:$id');
        },
      ),
    );
  }

  Future<void> _openActivity(Map<String,dynamic> item) async {
    final owner = authSession.user;
    if (owner == null || !mounted) return;
    final kind = item['kind'];
    final projectId = item['projectId'];
    final version = navigationVersion;
    final listingId = item['listingId'];
    final postId = item['postId'];
    final orderId = item['orderId'];
    try {
      if (orderId is String) {
        await showMarketplaceOrderDetails(context, orderId, onChanged: _catalogChanged);
      } else if (projectId is String) {
        if (kind == 'TEAM_REMOVED') {
          _openAccountSection(AccountSection.projects);
          return;
        }
        const repo = HardwareProjectsRepository();
        final mine = kind == 'PROJECT_REJECTED' || kind == 'PROJECT_HIDDEN' ||
          kind == 'TEAM_ACCEPTED' || kind == 'TEAM_DECLINED' || kind == 'TEAM_LEFT';
        final project = await repo.detail(projectId,mine:mine);
        if (!mounted || !identical(owner,authSession.user) || version!=navigationVersion) { return; }
        _openProjectDetail(project,mine,commentId:item['commentId'] as String?,parentId:item['parentCommentId'] as String?);
      } else if (listingId is String) {
        if (kind == 'LISTING_REJECTED') {
          _openAccountSection(AccountSection.listings);
        } else {
          _openCatalogComponent('listing:$listingId');
        }
      } else if (postId is String) {
        await openCommunityView(context,postId:postId,focusCommentId:item['commentId'] as String?);
      } else if (kind == 'FOLLOW' && item['author'] is Map) {
        final id = (item['author'] as Map)['id'];
        if (id is String) { await _openMemberProfile(id); }
      }
    } catch (_) {
      if (mounted && identical(owner,authSession.user)) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:Text(
          context.isArabic ? 'المحتوى غير متاح حالياً.' : 'This content is no longer available.')));
      }
    }
  }

  Future<void> _quickNotifications() async {
    if (_panelOpen) return;
    final owner = authSession.user;
    if (owner == null) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _dismissActivityToast();
    _panelOpen = true;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _notificationsOpen = true;
      if (_messagesOpen) _messengerMinimized = true;
    });
    Object? result;
    try {
      result = await showGeneralDialog<Object>(context: context,
        barrierDismissible: true,
        barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
        barrierColor: Colors.black.withValues(alpha: .10),
        transitionDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
        pageBuilder: (routeContext, _, _) => Align(alignment: AlignmentDirectional.centerEnd,
          child: Material(
            color: Theme.of(routeContext).colorScheme.surface, elevation: 16,
            child: SizedBox(width: MediaQuery.sizeOf(routeContext).width.clamp(0.0, 400.0).toDouble(),
              height: double.infinity,
              child: SafeArea(child: MessagingActivityScreen(
                repository: MessagingRepository(), realtime: messagingRealtime, unreadCount: _unread, communityUnread: _communityUnread,
                onCommunityReadChanged: () => unawaited(_communityUnread.refresh()),
                onProjectInvitationsChanged: _projectsChanged,
                onReadChanged: () => unawaited(_unread.refresh()),
                onClose: () => Navigator.pop(routeContext),
                onOpenConversation: (id) => Navigator.pop(routeContext, id),
                onOpenActivity: (item) async {
                  if (routeContext.mounted) { Navigator.pop(routeContext,item); }
                },
              ))),
          )),
        transitionBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween(begin: Offset(context.isArabic ? -1 : 1, 0), end: Offset.zero)
            .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: child),
      );
    } finally {
      _panelOpen = false;
      if (mounted) setState(() => _notificationsOpen = false);
    }
    if (!mounted || !identical(authSession.user, owner)) return;
    if (result is String) { await _openNotificationChat(result); }
    if (result is Map<String,dynamic>) { await _openActivity(result); }
  }

  Widget _globalHeader(bool compact) => FutureBuilder<UserProfile>(
    future: _profileFuture,
    builder: (context, snapshot) => EngiGlobalHeader(
      controller: _headerSearch, compact: compact, activePage: currentIndex,
      searchOverride: _contextSearchField(),
      searchHint: currentIndex == 7 ? (context.isArabic?'البحث في المجتمع...':'Search community...') : currentIndex == 1 ? 'Search projects...' : currentIndex == 2 ? 'Search components...' : 'Search EngiBridge...',
      name: (_savedProfile ?? snapshot.data)?.displayName ?? authSession.user?.name ?? 'Account',
      username: _identity?.username ?? '', avatarUrl: _identity?.avatarUrl,
      unread: _unread, invitations: _invitations, communityUnread: _communityUnread,
      messagesKey: _messagesKey, notificationsKey: _notificationsKey,
      messagesOpen: _messagesOpen, notificationsOpen: _notificationsOpen,
      admin: const ['ADMIN', 'OWNER'].contains(authSession.user?.role),
      onSearch: _globalSearch,
      onMessages: () {
        if (_messagesOpen) { _minimizeMessenger(); } else { _showMessenger(); }
      },
      onNotifications: () => unawaited(_quickNotifications()),
      onAccount: _accountAction,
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
        const SnackBar(content: EngiText('Could not clear saved session.')),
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
          retainedIndices: const {0, 1, 2, 3}, pageBuilder: _page))),
      if (detail != null) HardwareProjectOverview(
        key: ValueKey('shell-project-${detail.$1.id}-${detail.$2}-${_focusProjectComment==null ? '' : _focusProjectRequest}'),
        focusCommentId:_focusProjectComment,focusParentId:_focusProjectParent,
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
          key: _projectsKey, headerSearch: _projectsSearch,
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
          key: _marketKey, headerSearch: _marketSearch, onOpenConversation: _openChat,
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
          initialSection: _accountSection,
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
        onOpenListing: (id) => _openCatalogComponent('listing:$id'), onOpenProject: _openMessagedProject),
      6 => MessagingActivityScreen(repository: MessagingRepository(), realtime: messagingRealtime,
        onOpenConversation: _openNotificationChat, unreadCount: _unread, communityUnread: _communityUnread,
        onCommunityReadChanged: () => unawaited(_communityUnread.refresh()),
        onProjectInvitationsChanged: _projectsChanged,onOpenActivity:_openActivity),
      7 => CommunityScreen(onFindPeople: () => unawaited(_findPeople()),
        onOpenProfile: (id) => unawaited(_openMemberProfile(id)), avatarUrl: _identity?.avatarUrl,
        onOpenReference: (kind, id) async {
          if (kind == 'PROJECT') {
            final project = await const HardwareProjectsRepository().detail(id);
            if (mounted) _openProjectDetail(project, false);
          } else if (mounted) {
            _openCatalogComponent(kind == 'LISTING' ? 'listing:$id' : id);
          }
        }),
      _ => ValueListenableBuilder<String>(valueListenable: _toolsQuery,
        builder: (_, query, _) => AiToolsScreen(initialView: _initialAiView, searchQuery: query,
          onOpenSource: (source) async {
            if (source.kind == 'PROJECT') {
              final owner = authSession.user;
              final version = navigationVersion;
              final project = await const HardwareProjectsRepository().detail(source.id);
              if (mounted && identical(owner, authSession.user) && currentIndex == 3 &&
                  version == navigationVersion) {
                _openProjectDetail(project, false);
              }
            } else {
              _openCatalogComponent(source.kind == 'MARKETPLACE' ? 'listing:${source.id}' : source.id);
            }
          })),
    };
    if (index <= 2) return page;
    return TweenAnimationBuilder<double>(
      key: index == 3 ? ValueKey((authSession.user?.id, _toolSelection)) : ValueKey<int>(navigationVersion),
      tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1.0 : .86, end: 1.0),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: page,
    );
  }

  Future<void> _findPeople() => _showGlobalSearch('', scope: WorkspaceSearchScope.people, lockedScope: true);

  Future<void> _openMemberProfile(String id) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
      PublicProfileScreen(userId: id, favorites: _favorites,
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

  Widget _brand(BuildContext context) => const SizedBox(height: 64,
    child: Align(alignment: AlignmentDirectional.centerStart, child: EngiBrand(onBrown: true, showMonogram: false)));

  Widget _sidebarToggle() {
    final label = context.tr(_sidebarCollapsed ? 'Expand sidebar' : 'Collapse sidebar');
    final icon = _sidebarCollapsed == !context.isArabic ? Icons.keyboard_double_arrow_right : Icons.keyboard_double_arrow_left;
    return Tooltip(message: label, child: TextButton(
      key: const ValueKey('sidebar-toggle'),
      onPressed: () => setState(() => _sidebarCollapsed = !_sidebarCollapsed),
      style: TextButton.styleFrom(foregroundColor: EngiColors.canvas,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.sm))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 22),
        if (!_sidebarCollapsed) ...[
          const SizedBox(width: 8),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ]),
    ));
  }

  Widget _navItem(BuildContext context, int index) => EngiSidebarItem(
    key: ValueKey('primary-nav-$index'), label: context.isArabic && index == 3 ? 'الأدوات الذكية' : context.tr(_titles[index]), icon: _icons[index],
    selected: currentIndex == index, quietSelection: true, onTap: () => changePage(index),
  );

  Widget _mobileNavigation(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(color: scheme.surface, child: SafeArea(top: false,
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: scheme.outlineVariant))),
        child: Row(children: [
          for (final index in _navigationOrder)
            Expanded(child: Semantics(selected: currentIndex == index, button: true,
              child: InkWell(
                key: ValueKey('mobile-primary-$index'), onTap: () => changePage(index),
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 1),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 44, height: 29, alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: currentIndex == index ? EngiColors.accent.withValues(alpha: .16) : Colors.transparent,
                        borderRadius: BorderRadius.circular(20)),
                      child: Icon(_icons[index], size: 21,
                        color: currentIndex == index ? scheme.secondary : scheme.onSurfaceVariant)),
                    const SizedBox(height: 4),
                    Text(context.isArabic && index == 3 ? 'الأدوات الذكية' : context.tr(_titles[index]), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, fontWeight: currentIndex == index
                        ? FontWeight.w700 : FontWeight.w500,
                        color: currentIndex == index ? scheme.secondary : scheme.onSurfaceVariant)),
                  ])),
              ))),
        ]),
      ),
    ));
  }

  Widget _desktopNavigation(BuildContext context) {
    final base = Theme.of(context);
    final scheme = base.colorScheme.copyWith(
      surface: base.brightness == Brightness.dark ? EngiColors.darkSurface : EngiColors.primary,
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
      child: EngiAnimatedSidebar(collapsed: _sidebarCollapsed,
        child: Builder(builder: _sidebar)),
    );
  }

  Widget _sidebar(BuildContext context) {
    if (_sidebarCollapsed) return _compactSidebar(context);
    final rule = EngiColors.canvas.withValues(alpha: 0.22);
    return SizedBox(
      width: EngiSidebar.width,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        child: Padding(
          padding: EngiSidebar.padding,
          child: LayoutBuilder(
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _brand(context),
                const SizedBox(height: 12),
                Divider(color: rule, height: 1),
                const SizedBox(height: 16),
                Expanded(
                  child: ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                  child: ListView(
                    primary: false, padding: EdgeInsets.zero,
                    children: [
                      for (final index in _navigationOrder)
                        _navItem(context, index),
                    ],
                  )),
                ),
                Divider(color: rule, height: 1),
                const SizedBox(height: 6),
                _sidebarToggle(),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _compactSidebar(BuildContext context) => SizedBox(width: 76,
    child: Material(color: Theme.of(context).colorScheme.surface, child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 22, 10, 8),
      child: Column(children: [
        const SizedBox(height: 64, child: Center(child: EngiBrand(onBrown: true,
          compact: true, markOnly: true, showMonogram: false, markSize: 40))),
        const SizedBox(height: 12),
        Divider(color: EngiColors.canvas.withValues(alpha: .22), height: 1),
        const SizedBox(height: 16),
        Expanded(child: ListView(children: [
          for (final index in _navigationOrder)
            EngiSidebarItem(key: ValueKey('compact-nav-$index'), label: context.isArabic && index == 3 ? 'الأدوات الذكية' : context.tr(_titles[index]),
              icon: _icons[index], selected: currentIndex == index, quietSelection: true,
              compact: true, onTap: () => changePage(index)),
        ])),
        Divider(color: EngiColors.canvas.withValues(alpha: .22), height: 1),
        const SizedBox(height: 6),
        _sidebarToggle(),
        const SizedBox(height: 4),
      ]),
    )),
  );

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => _globalSearch(''),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () => _globalSearch(''),
      },
      child: Focus(autofocus: true, child: LayoutBuilder(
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
          body: SafeArea(
            child: Stack(fit: StackFit.expand, children: [
              desktop ? Row(children: [
                    _desktopNavigation(context),
                    Expanded(child: Column(children: [
                      _globalHeader(false),
                      Expanded(child: _activePage()),
                    ])),
                  ])
                : Column(children: [
                    _globalHeader(true),
                    Expanded(child: _activePage()),
                  ]),
              if (_messagesOpen) _floatingMessenger(),
              if (_activityToast != null && !_notificationsOpen && !_isSigningOut)
                PositionedDirectional(top:80,end:16,width:(viewport.maxWidth-32).clamp(0.0,380.0).toDouble(),
                  child: Material(elevation:8,borderRadius:BorderRadius.circular(14),clipBehavior:Clip.antiAlias,
                    color:Theme.of(context).colorScheme.surface,
                    child: Column(mainAxisSize:MainAxisSize.min,children:[
                      Padding(padding:const EdgeInsetsDirectional.only(start:12),child:Row(children:[
                        Expanded(child:Text(context.isArabic?'إشعار جديد':'New notification',
                          style:Theme.of(context).textTheme.labelLarge)),
                        IconButton(tooltip:context.tr('Close'),onPressed:_dismissActivityToast,icon:const Icon(Icons.close,size:18)),
                      ])),
                      CommunityActivityTile(item:_activityToast!,onOpen:_tapActivityToast),
                    ]))),
            ]),
          ),
          bottomNavigationBar: desktop ? null : _mobileNavigation(context),
        );
      },
    )));
  }
}
