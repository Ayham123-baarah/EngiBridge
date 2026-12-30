import 'community_profile_panel.dart';
import '../l10n/engi_localization.dart';
import 'package:flutter/material.dart';
import '../design_system/widgets/engi_notice.dart';
import '../design_system/widgets/engi_skeleton_rows.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/profile_identity.dart';
import '../services/profile_identity_repository.dart';
import '../services/hardware_projects_repository.dart';
import '../services/auth_session.dart';
import '../services/messaging_repository.dart';
import '../services/messaging_realtime.dart';
import 'messages_screen.dart';
import '../models/messaging.dart';
import '../design_system/widgets/engi_floating_messenger.dart';
import 'profile_published_projects.dart';
import 'profile_portfolio_listings.dart';
import 'components_screen.dart';
import '../services/favorites_store.dart';
import '../services/project_favorites_store.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/profile_identity_header.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({super.key, required this.userId, this.onListing, this.favorites, this.projectFavorites, this.onSavedChanged,
    this.session, this.repository = const ProfileIdentityRepository(),
    this.projectsRepository = const HardwareProjectsRepository()});
  final String userId;
  final ValueChanged<String>? onListing;
  final FavoritesStore? favorites;
  final ProjectFavoritesStore? projectFavorites;
  final VoidCallback? onSavedChanged;
  final AuthSession? session;
  final ProfileIdentityRepository repository;
  final HardwareProjectsRepository projectsRepository;
  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}
class _PublicProfileScreenState extends State<PublicProfileScreen> {
  AuthSession get _session => widget.session ?? authSession;
  late Future<ProfileIdentity> _profile = widget.repository.view(widget.userId);
  bool _contacting = false;
  bool _openingChat = false;
  ChatConversation? _chat;
  AuthUser? _chatOwner;
  bool _chatMinimized = false, _chatExpanded = false;
  int _chatRequest = 0;
  bool _refreshing = false;
  Future<bool>? _contactAvailability;
  AuthUser? _contactViewer;

  Future<bool> _canContact() async {
    final viewer = _session.user;
    if (viewer == null || viewer.id == widget.userId) return false;
    try {
      final result = await _session.authorizedRequest('GET', '/profiles/${widget.userId}/contact');
      final number = result['whatsappNumber'];
      return mounted && identical(viewer, _session.user) && number is String &&
        RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(number);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _sellerContactAvailability() {
    final viewer = _session.user;
    if (!identical(_contactViewer, viewer)) {
      _contactViewer = viewer;
      _contactAvailability = null;
    }
    return _contactAvailability ??= _canContact();
  }

  Future<void> _refreshListings() async {
    if (_refreshing) return;
    final viewer = _session.user;
    setState(() => _refreshing = true);
    ProfileIdentity? refreshed;
    try {
      refreshed = await retryPublicProfileRead(() {
        if (!mounted || !identical(viewer, _session.user)) {
          throw const AuthApiException('Session changed.');
        }
        return widget.repository.view(widget.userId);
      });
    } on AuthApiException catch (error) {
      if (mounted && identical(viewer, _session.user)) {
        final status = error.statusCode;
        final message = status == null
          ? error.message
          : status == 403 ? 'Access denied (HTTP 403).'
          : status == 404 ? 'Member profile unavailable (HTTP 404).'
          : 'Server request failed (HTTP $status).';
        EngiNotice.show(context, 'Could not refresh listings. $message', kind: EngiNoticeKind.error);
      }
    } on TypeError catch (error, stack) {
      debugPrint('Public profile response type mismatch: ${error.runtimeType}');
      debugPrintStack(stackTrace: stack);
      if (mounted && identical(viewer, _session.user)) {
        EngiNotice.show(context, 'Could not refresh listings. Invalid profile response. Please retry.', kind: EngiNoticeKind.error);
      }
    } on Exception catch (error, stack) {
      debugPrint('Public profile refresh failed: ${error.runtimeType}');
      debugPrintStack(stackTrace: stack);
      if (mounted && identical(viewer, _session.user)) {
        EngiNotice.show(context, 'Could not refresh listings. Please retry.', kind: EngiNoticeKind.error);
      }
    } finally {
      if (mounted) {
        // A setState callback must return void, not the Future being assigned.
        setState(() {
          _refreshing = false;
          final profile = refreshed;
          if (profile != null && identical(viewer, _session.user)) {
            _profile = Future<ProfileIdentity>.value(profile);
            _contactAvailability = null;
          }
        });
      }
    }
  }

  Future<void> _message() async {
    if (_openingChat) return;
    final user = _session.user;
    if (user == null || user.id == widget.userId) return;
    setState(() => _openingChat = true);
    try {
      final repository = MessagingRepository(session: _session);
      final chat = await repository.open(widget.userId);
      if (!mounted || !identical(_session.user, user)) return;
      setState(() { _chat = chat; _chatOwner = user; _chatRequest++; _chatMinimized = false; });
    } catch (error) {
      if (mounted) EngiNotice.show(context, error is AuthApiException ? error.message : 'Could not open conversation.', kind: EngiNoticeKind.error);
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  Future<void> _contact() async {
    final viewer = _session.user;
    if (_contacting || viewer == null || viewer.id == widget.userId) return;
    setState(() => _contacting = true);
    try {
      final path = '/profiles/${widget.userId}/contact';
      final result = await _session.authorizedRequest('GET', path);
      if (!mounted || !identical(viewer, _session.user)) return;
      final number = result['whatsappNumber'];
      if (number is! String || !RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(number)) {
        throw const AuthApiException('This seller has not shared a WhatsApp number.');
      }
      final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const EngiText('Open WhatsApp?'),
        content: const EngiText('You will leave EngiBridge to contact this seller.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Continue'))],
      ));
      if (!mounted || !identical(viewer, _session.user) || confirmed != true) return;
      final latest = await _session.authorizedRequest('GET', path);
      if (!mounted || !identical(viewer, _session.user)) return;
      if (latest['whatsappNumber'] != number) throw const AuthApiException('Contact settings changed.');
      if (!await launchUrl(Uri.https('wa.me', '/${number.substring(1)}'), mode: LaunchMode.externalApplication)) {
        throw const AuthApiException('Could not open WhatsApp.');
      }
    } catch (e) {
      if (mounted) {
        EngiNotice.show(context, e is AuthApiException ? e.message : 'Contact unavailable.', kind: EngiNoticeKind.error);
      }
    } finally {
      if (mounted) setState(() => _contacting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const EngiText('Member profile')),
    body: ListenableBuilder(listenable: _session, builder: (context, _) {
      if (!_session.isAuthenticated) return const Center(child: EngiText('Sign in to view this profile.'));
      return Stack(fit: StackFit.expand, children: [
        FutureBuilder<ProfileIdentity>(future: _profile, builder: (context, snapshot) {
        if (!snapshot.hasData && snapshot.connectionState != ConnectionState.done) return const EngiPageScroll(child: EngiSkeletonRows());
        if (!snapshot.hasData) {
          return Center(child: TextButton(onPressed: () => setState(() {
            _profile = widget.repository.view(widget.userId);
          }), child: const EngiText('Profile unavailable. Retry')));
        }
        final p = snapshot.data!;
        return EngiPageScroll(maxWidth: 1050, showBackToTop: true,
          child: ProfilePublishedProjects(
            key: ValueKey(p.id), ownerId: p.id, listingCount: p.listings.length,
            repository: widget.projectsRepository,
            favorites: widget.favorites, projectFavorites: widget.projectFavorites,
            onSavedChanged: widget.onSavedChanged,
            headerBuilder: (count) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [ProfileIdentityHeader(
              name: p.name, identity: p,
              portfolioStats: ProfilePortfolioStats(projectCount: count, listingCount: p.listings.length),
              actions: [
                if (p.githubUsername.isNotEmpty) OutlinedButton.icon(icon: const Icon(Icons.code),
                  label: const Text('GitHub'), onPressed: () async {
                    await launchUrl(Uri.https('github.com', '/${p.githubUsername}'), mode: LaunchMode.externalApplication);
                  }),
                if (p.id != _session.user?.id)
                  FilledButton.icon(onPressed: _openingChat ? null : _message,
                    icon: const Icon(Icons.chat_bubble_outline), label: const EngiText('Send message')),
                if (p.id != _session.user?.id && p.listings.isNotEmpty)
                  FutureBuilder<bool>(
                    future: _sellerContactAvailability(),
                    builder: (context, snapshot) => snapshot.connectionState == ConnectionState.done && snapshot.data == true
                      ? OutlinedButton.icon(onPressed: _contacting ? null : _contact,
                          icon: const Icon(Icons.chat_outlined), label: const EngiText('Contact via WhatsApp'))
                      : const SizedBox.shrink(),
                  ),
              ]),
              const SizedBox(height: 12), CommunityProfilePanel(key: ValueKey(p.id), userId: p.id, session: _session),
            ]),
            listings: ProfilePortfolioListings(profile: p, favorites: widget.favorites,
              onRefresh: _refreshListings, refreshing: _refreshing, onOpen: (id) {
              if (widget.onListing != null) {
                Navigator.pop(context);
                widget.onListing!(id);
              } else {
                Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => Scaffold(
                  appBar: AppBar(title: const EngiText('Marketplace product')),
                  body: ComponentsScreen(initialComponentId: 'listing:$id', favorites: widget.favorites,
                    projectFavorites: widget.projectFavorites, onProjectSavedChanged: widget.onSavedChanged),
                )));
              }
            }),
          ));
      }),
        if (_chat != null && identical(_session.user, _chatOwner)) EngiFloatingMessenger(
          minimized: _chatMinimized, expanded: _chatExpanded,
          onMinimize: () { FocusManager.instance.primaryFocus?.unfocus(); setState(() => _chatMinimized = !_chatMinimized); },
          onExpand: () => setState(() => _chatExpanded = !_chatExpanded),
          onClose: () { FocusManager.instance.primaryFocus?.unfocus(); setState(() { _chat = null; _chatOwner = null; _chatMinimized = false; _chatExpanded = false; }); },
          child: MessagesScreen(viewerId: _chatOwner!.id, repository: MessagingRepository(session: _session),
            initialConversation: _chat, conversationRequest: _chatRequest, realtime: messagingRealtime,
            floating: true, active: !_chatMinimized),
        ),
      ]);
    }),
  );
}
