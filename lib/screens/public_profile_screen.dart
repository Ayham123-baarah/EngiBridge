import 'package:flutter/material.dart';
import '../design_system/widgets/engi_notice.dart';
import '../design_system/widgets/engi_skeleton_rows.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/profile_identity.dart';
import '../services/profile_identity_repository.dart';
import '../services/auth_session.dart';
import '../services/messaging_repository.dart';
import '../services/messaging_realtime.dart';
import 'messages_screen.dart';
import 'profile_published_projects.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/profile_identity_header.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({super.key, required this.userId, this.onListing});
  final String userId;
  final ValueChanged<String>? onListing;
  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}
class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late Future<ProfileIdentity> _profile = const ProfileIdentityRepository().view(widget.userId);
  bool _contacting = false;
  bool _openingChat = false;

  Future<void> _message() async {
    if (_openingChat) return;
    final user = authSession.user;
    if (user == null || user.id == widget.userId) return;
    setState(() => _openingChat = true);
    try {
      final repository = MessagingRepository();
      final chat = await repository.open(widget.userId);
      if (!mounted || !identical(authSession.user, user)) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Messages')),
        body: ListenableBuilder(listenable: authSession, builder: (_, _) =>
          identical(authSession.user, user)
            ? MessagesScreen(viewerId: user.id, repository: repository, initialConversation: chat, realtime: messagingRealtime)
            : const Center(child: Text('Session changed. Return to sign in.'))),
      )));
    } catch (error) {
      if (mounted) EngiNotice.show(context, error is AuthApiException ? error.message : 'Could not open conversation.', kind: EngiNoticeKind.error);
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  Future<void> _contact() async {
    if (_contacting) return;
    setState(() => _contacting = true);
    try {
      final path = '/profiles/${widget.userId}/contact';
      final result = await authSession.authorizedRequest('GET', path);
      if (!mounted) return;
      final number = result['whatsappNumber'];
      if (number is! String || !RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(number)) {
        throw const AuthApiException('This seller has not shared a WhatsApp number.');
      }
      final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const Text('Open WhatsApp?'),
        content: const Text('You will leave EngiBridge to contact this seller.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continue'))],
      ));
      if (!mounted || confirmed != true) return;
      final latest = await authSession.authorizedRequest('GET', path);
      if (!mounted) return;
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
    appBar: AppBar(title: const Text('Member profile')),
    body: ListenableBuilder(listenable: authSession, builder: (context, _) {
      if (!authSession.isAuthenticated) return const Center(child: Text('Sign in to view this profile.'));
      return FutureBuilder<ProfileIdentity>(future: _profile, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const EngiPageScroll(child: EngiSkeletonRows());
        if (!snapshot.hasData) {
          return Center(child: TextButton(onPressed: () => setState(() =>
            _profile = const ProfileIdentityRepository().view(widget.userId)), child: const Text('Profile unavailable. Retry')));
        }
        final p = snapshot.data!;
        final api = AuthApi();
        final photos = {for (final item in p.listings) item['id']: api.resolveListingImage((item['imageUrls'] as List?)?.firstOrNull)};
        api.close();
        return EngiPageScroll(maxWidth: 1050, showBackToTop: true, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ProfileIdentityHeader(name: p.name, identity: p, actions: [
            if (p.githubUsername.isNotEmpty) OutlinedButton.icon(icon: const Icon(Icons.code),
              label: const Text('GitHub'), onPressed: () async {
                await launchUrl(Uri.https('github.com', '/${p.githubUsername}'), mode: LaunchMode.externalApplication);
              }),
            if (p.id != authSession.user?.id)
              FilledButton.icon(onPressed: _openingChat ? null : _message,
                icon: const Icon(Icons.chat_bubble_outline), label: const Text('Send message')),
            if (p.id != authSession.user?.id && p.listings.isNotEmpty)
              OutlinedButton.icon(onPressed: _contacting ? null : _contact, icon: const Icon(Icons.chat_outlined),
                label: const Text('Contact via WhatsApp')),
          ]),
          const SizedBox(height: 24),
          ProfilePublishedProjects(key: ValueKey(p.id), ownerId: p.id),
          const SizedBox(height: 32),
          Text('Published listings (${p.listings.length})', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          if (p.listings.isEmpty) const Text('No available listings.')
          else for (final item in p.listings) Card(child: ListTile(
            leading: SizedBox(width: 56, height: 56, child: photos[item['id']] == null ? const Icon(Icons.memory)
              : Image.network(photos[item['id']]!, fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.memory))),
            title: Text(item['title']?.toString() ?? 'Component'),
            subtitle: Text('${item['categoryName']} · ${item['itemCondition']}'),
            trailing: Text('₪${item['priceIls']}'),
            onTap: widget.onListing == null ? null : () {
              Navigator.pop(context);
              widget.onListing!(item['id'].toString());
            },
          )),
        ]));
      });
    }),
  );
}
