import 'package:flutter/material.dart';
import 'services/auth_session.dart';

import 'design_system/design_tokens.dart';
import 'models/user_profile.dart';
import 'services/profile_repository.dart';
import 'widgets/edit_display_name_dialog.dart';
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

  static const _icons = <IconData>[
    Icons.space_dashboard_rounded,
    Icons.view_in_ar_outlined,
    Icons.storefront_outlined,
    Icons.auto_awesome_outlined,
  ];

  static const _selectedIcons = <IconData>[
    Icons.space_dashboard_rounded,
    Icons.view_in_ar_rounded,
    Icons.storefront_rounded,
    Icons.auto_awesome_rounded,
  ];

  int currentIndex = 0;
  int navigationVersion = 0;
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

  void changePage(int index) {
    if (index == currentIndex) return;
    setState(() {
      currentIndex = index;
      navigationVersion++;
    });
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
      0 => HomeScreen(onNavigate: changePage),
      1 => _legacyFeatureNotice('Engineering Projects'),
      2 => const ComponentsScreen(),
      _ => const AiToolsScreen(),
    };
    return KeyedSubtree(
      key: ValueKey<int>(navigationVersion),
      child: page,
    );
  }

  void _openAdministration() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const NestAdministrationScreen(),
    ));
  }

  Widget _brand(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            Icons.precision_manufacturing_outlined,
            color: scheme.onPrimary,
            size: 26,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'EngiBridge',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7,
              ),
            ),
            Text(
              'ENGINEERING HUB',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 1.4,
              ),
            ),
          ],
        ),
      ],
    );
  }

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
              vertical: 14,
            ),
            child: Row(
              children: [
                Icon(
                  selected ? _selectedIcons[index] : _icons[index],
                  size: 21,
                  color: selected ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 14),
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
                if (selected)
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: scheme.onPrimaryContainer,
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

  Widget _sidebar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 262,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          right: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 26, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _brand(context),
            const SizedBox(height: EngiSpace.xxl),
            Padding(
              padding: const EdgeInsets.only(
                left: EngiSpace.md,
                bottom: EngiSpace.md,
              ),
              child: Text(
                'WORKSPACE',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 1.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (var index = 0; index < _titles.length; index++)
              _navItem(context, index),
            if (authSession.user?.role == 'ADMIN' || authSession.user?.role == 'OWNER')
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('Administration'),
                onTap: _openAdministration,
              ),
            const Spacer(),
            FutureBuilder<UserProfile>(
              future: _profileFuture,
              builder: (context, snapshot) {
                final profile = _savedProfile ?? snapshot.data;
                final isLoading = profile == null &&
                    snapshot.connectionState != ConnectionState.done;
                final displayName = profile?.displayName ?? 'Profile unavailable';

                return Container(
                  padding: const EdgeInsets.all(EngiSpace.md),
                  decoration: BoxDecoration(
                    color: EngiColors.canvas.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(EngiRadius.md),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 19,
                        backgroundColor: scheme.primaryContainer,
                        child: isLoading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(
                                profile == null
                                    ? Icons.person_off_outlined
                                    : Icons.person_outline,
                                color: scheme.onPrimaryContainer,
                                size: 21,
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isLoading ? 'Loading profile...' : displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              profile != null
                                  ? 'Signed in'
                                  : isLoading
                                      ? 'Loading from EngiBridge'
                                      : 'Could not load profile',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isLoading && profile != null)
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          tooltip: 'Edit display name',
                          onPressed: _editProfile,
                        ),
                      if (!isLoading && profile == null)
                        IconButton(
                          icon: const Icon(Icons.refresh, size: 18),
                          tooltip: 'Retry profile load',
                          onPressed: _retryProfile,
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: EngiSpace.sm),
            TextButton.icon(
              onPressed: _changePassword,
              icon: const Icon(Icons.lock_reset_outlined, size: 18),
              label: const Text('Change password'),
            ),
            TextButton.icon(
              onPressed: _isSigningOut ? null : _signOut,
              icon: _isSigningOut
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sign out'),
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.all(EngiSpace.md),
                foregroundColor: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, viewport) {
        final desktop = viewport.maxWidth >= EngiBreakpoints.desktop;
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: desktop ? null : AppBar(
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.precision_manufacturing_outlined,
                    color: scheme.primary),
                const SizedBox(width: 9),
                const Text(
                  'EngiBridge',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Change password',
                icon: const Icon(Icons.lock_reset_outlined),
                onPressed: _changePassword,
              ),
              if (authSession.user?.role == 'ADMIN' || authSession.user?.role == 'OWNER')
                IconButton(
                  tooltip: 'Administration',
                  icon: const Icon(Icons.admin_panel_settings_outlined),
                  onPressed: _openAdministration,
                ),
              IconButton(
                onPressed: _editProfile,
                tooltip: 'Edit display name',
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                onPressed: _isSigningOut ? null : _signOut,
                tooltip: 'Sign out',
                icon: _isSigningOut
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.logout_outlined),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            child: desktop
                ? Row(
                    children: [
                      _desktopNavigation(context),
                      Expanded(child: _activePage()),
                    ],
                  )
                : _activePage(),
          ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  selectedIndex: currentIndex,
                  onDestinationSelected: changePage,
                  height: 72,
                  destinations: [
                    for (var i = 0; i < _titles.length; i++)
                      NavigationDestination(
                        icon: Icon(_icons[i]),
                        selectedIcon: Icon(_selectedIcons[i]),
                        label: _titles[i],
                      ),
                  ],
                ),
        );
      },
    );
  }
}
