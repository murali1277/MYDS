import 'package:flutter/material.dart';
import '../theme/runtime_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cine_repository.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localization_lookup.dart';
import 'feature_page.dart';
import 'login_screen.dart';
import '../widgets/cine_connect_app_header.dart';


class MainShell extends StatefulWidget {
  final String languageCode;
  final VoidCallback onChangeLanguage;
  final VoidCallback? onSignOut;
  final void Function(double progress, String phase, int done, int total)?
      onHomeStartupProgress;
  final VoidCallback? onHomeStartupReady;

  const MainShell({
    super.key,
    required this.languageCode,
    required this.onChangeLanguage,
    this.onSignOut,
    this.onHomeStartupProgress,
    this.onHomeStartupReady,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const Color _navPurple = Color(0xFF8B20F5);
  static const Color _navMuted = Color(0xFF9E9AA6);
  RuntimeTheme? get _runtime => RuntimeTheme.of(context);
  Color _color(String key, Color original) => _runtime?.color(key) ?? original;
  TextStyle _style(String role, TextStyle original) => _runtime?.style(role, original) ?? original;
  int index = 0;
  String? childPageTitle;

  final List<String> titles = [
    'Home',
    'Discover',
    'Create',
    'Production Ready',
    'Messages',
    'Profile',
  ];

  static const List<_PlusMenuItem> _fallbackPlusMenu = [
    _PlusMenuItem(
        actionKey: 'create',
        displayName: 'Create',
        iconKey: 'create',
        sortOrder: 0),
    _PlusMenuItem(
        actionKey: 'production_ready',
        displayName: 'Production Ready',
        iconKey: 'production_ready',
        sortOrder: 1),
  ];

  List<_PlusMenuItem> _plusMenuItems =
      List<_PlusMenuItem>.from(_fallbackPlusMenu);
  // Global availability for fixed bottom-navigation destinations.
  // Missing configuration defaults to active so navigation remains usable.
  final Map<String, bool> _stableMenuActive = {
    'home': true,
    'discover': true,
    'messages': true,
    'profile': true,
  };

  bool hasProfile = false;
  bool _initialHomeReady = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadStableMenuItems();
      _loadPlusMenuItems();
      _checkProfileStatus();

    });
  }

  void _markInitialHomeReady() {
    if (_initialHomeReady || !mounted) return;
    _initialHomeReady = true;
    widget.onHomeStartupReady?.call();
  }

  Future<void> _checkProfileStatus() async {
    if (!Supabase.instance.isInitialized || !cineRepo.signedIn) return;
    try {
      final profile = await cineRepo.myProfessionalProfile();
      if (!mounted) return;
      setState(() {
        hasProfile = profile != null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        hasProfile = false;
      });
    }
  }

  Future<void> _loadStableMenuItems() async {
    if (!Supabase.instance.isInitialized) return;
    try {
      final rows = await Supabase.instance.client
          .from('app_menu_items')
          .select('menu_key, active, is_visible')
          .eq('is_visible', true);
      if (!mounted) return;
      setState(() {
        for (final raw in rows) {
          final row = Map<String, dynamic>.from(raw);
          final key = (row['menu_key'] ?? '').toString();
          if (_stableMenuActive.containsKey(key)) {
            _stableMenuActive[key] =
                (row['active'] ?? '').toString().trim().toUpperCase() == 'X';
          }
        }
      });
    } catch (error) {
      debugPrint(
          'Stable-menu availability unavailable; using local defaults: $error');
    }
  }

  Future<void> _loadPlusMenuItems() async {
    if (!Supabase.instance.isInitialized) return;
    try {
      final rows = await Supabase.instance.client
          .from('app_plus_menu_items')
          .select(
              'action_key, display_name, icon_key, sort_order, is_visible, active')
          .eq('is_visible', true)
          .order('sort_order', ascending: true);

      final loaded = <_PlusMenuItem>[];
      for (final raw in rows) {
        final row = Map<String, dynamic>.from(raw);
        final actionKey = (row['action_key'] ?? '').toString();
        if (actionKey != 'create' && actionKey != 'production_ready') continue;
        final displayName = (row['display_name'] ?? '').toString().trim();
        if (displayName.isEmpty) continue;
        loaded.add(_PlusMenuItem(
          actionKey: actionKey,
          displayName: displayName,
          iconKey: (row['icon_key'] ?? actionKey).toString(),
          sortOrder: (row['sort_order'] as num?)?.toInt() ?? loaded.length,
          active: (row['active'] ?? '').toString().trim().toUpperCase() == 'X',
        ));
      }
      if (loaded.isNotEmpty && mounted) {
        loaded.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        setState(() => _plusMenuItems = loaded);
      }
    } catch (error) {
      debugPrint('Plus-menu configuration unavailable; using defaults: $error');
    }
  }

  String label(String key, String fallback) =>
      AppLocalizations.of(context).text(key, fallback);

  void _openChildPage(String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: CineConnectAppHeader(
            onBack: () => Navigator.of(context).pop(),
            onNotifications: title == 'Notifications'
                ? null
                : () => _openChildPage('Notifications'),
            onChangeLanguage: widget.onChangeLanguage,
            onSignOut: widget.onSignOut,
          ),
          body: SafeArea(
            bottom: true,
            child: FeaturePage(
              title: title,
              languageCode: widget.languageCode,
              onOpenFeature: _openChildPage,
              onSignOut: widget.onSignOut,
              onProfileSaved: _handleProfileSaved,
            ),
          ),
        ),
      ),
    );
  }

  void _returnToParent() {
    setState(() {
      childPageTitle = null;
    });
  }

  /// A profile can be created from a nested craft screen. Return to the main
  /// shell so the user sees Home immediately and the Profile menu becomes
  /// available without waiting for a full app restart.
  void _handleProfileSaved() {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (!mounted) return;
    setState(() {
      hasProfile = true;
      index = 0;
      childPageTitle = null;
    });
  }

  Future<void> _selectDestination(int destinationIndex) async {
    if (destinationIndex == 5) {
      if (!cineRepo.signedIn) {
        final ok = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
        if (!mounted || ok != true) return;
      }
      _openChildPage('Profile');
      return;
    }

    if (!mounted) return;
    setState(() {
      index = destinationIndex;
      childPageTitle = null;
    });
  }

  Widget _bottomItem({
    required IconData icon,
    required IconData selectedIcon,
    required String title,
    required bool selected,
    required bool active,
    required VoidCallback onTap,
  }) {
    final itemColor =
        active ? (selected ? _color('primary', _navPurple) : _color('text', _navMuted)) : const Color(0xFF626262);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: active ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                decoration: BoxDecoration(
                  color: selected ? (_runtime == null ? const Color(0xFF2D1F45) : _color('primary', _navPurple).withValues(alpha: 0.16)) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(selected ? selectedIcon : icon, color: itemColor, size: 22),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style('navigation', TextStyle(
                  color: itemColor,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _plusMenuButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _openPlusMenu,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 0, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 38,
              decoration: BoxDecoration(
                color: _color('primary', _navPurple),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.add, color: _color('onPrimary', Colors.white), size: 27),
            ),
            const SizedBox(height: 2),
            Text(
              label('common.more', 'More'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style('navigation', TextStyle(
                  color: _color('primary', _navPurple), fontSize: 10, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  void _openPlusMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _color('surface', const Color(0xFF111216)),
      barrierColor: Colors.black54,
      showDragHandle: true,
      useSafeArea: true,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(color: _color('border', const Color(0xFF34302A))),
      ),
      builder: (sheetContext) => SizedBox(
        height: 176,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _plusMenuItems.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: _buildPlusMenuCard(
                    sheetContext,
                    _plusMenuItems[i],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _plusMenuLabel(_PlusMenuItem item) {
    switch (item.actionKey) {
      case 'create':
        return label('nav.create', 'Create');
      case 'production_ready':
        return label('nav.production_ready', 'Production Ready');
      default:
        return item.displayName;
    }
  }

  Widget _buildPlusMenuCard(BuildContext sheetContext, _PlusMenuItem item) {
    final enabled = item.active;
    final isProductionReady = item.actionKey == 'production_ready';
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: enabled
          ? () {
              Navigator.of(sheetContext).pop();
              if (item.actionKey == 'create') {
                _selectDestination(2);
              } else if (isProductionReady && mounted) {
                _openChildPage('Production Ready');
              }
            }
          : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 104),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: enabled ? _color('surface', const Color(0xFF211D16)) : const Color(0xFF18191C),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: enabled ? _color('border', const Color(0xFF66502D)) : const Color(0xFF34302A),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isProductionReady
                  ? Icons.movie_filter_outlined
                  : Icons.add_circle_outline,
              size: 28,
              color: enabled ? _color('primary', _navPurple) : const Color(0xFF626262),
            ),
            const SizedBox(height: 5),
            Text(
              _plusMenuLabel(item),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _style('menu', TextStyle(
                color:
                    enabled ? _color('text', const Color(0xFFF1EEE7)) : const Color(0xFF626262),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              )),
            ),
            if (!enabled) ...[
              const SizedBox(height: 5),
              const Icon(Icons.lock_outline,
                  size: 15, color: Color(0xFF626262)),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      // On a child page, Android Back returns to its parent.
      // On another main destination, Back returns to Home.
      canPop: childPageTitle == null && index == 0,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if (childPageTitle != null) {
          _returnToParent();
        } else if (index != 0 && mounted) {
          setState(() {
            index = 0;
          });
        }
      },
      child: Scaffold(
        appBar: CineConnectAppHeader(
          onBack: childPageTitle == null ? null : _returnToParent,
          onNotifications: () => _openChildPage('Notifications'),
          onChangeLanguage: widget.onChangeLanguage,
          onSignOut: () async {
            if (widget.onSignOut != null) {
              widget.onSignOut!();
            } else {
              await cineRepo.signOut();
            }
          },
        ),
        // Keep every page's scrollable content above Android's system
        // navigation area, especially with edge-to-edge Android layouts.
        body: SafeArea(
          top: false, // AppBar already handles the top system inset.
          bottom: true,
          child: Stack(
            children: [
              FeaturePage(
                title: childPageTitle ?? titles[index],
                languageCode: widget.languageCode,
                onOpenFeature: _openChildPage,
                onSignOut: widget.onSignOut,
                onProfileSaved: _handleProfileSaved,
                onHomeStartupProgress: (progress, phase, done, total) {
                  if (childPageTitle == null && index == 0) {
                    widget.onHomeStartupProgress?.call(progress, phase, done, total);
                  }
                },
                onHomeStartupReady: _markInitialHomeReady,
              ),

            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            decoration: BoxDecoration(
              color: _color('surface', const Color(0xFF100D18)),
              border:
                  Border(top: BorderSide(color: _color('border', const Color(0xFF231C30)), width: 0.8)),
            ),
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
            child: Row(
              children: [
                _bottomItem(
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home,
                  title: label('nav.home', 'Home'),
                  selected: childPageTitle == null && index == 0,
                  active: _stableMenuActive['home'] ?? true,
                  onTap: () => _selectDestination(0),
                ),
                _bottomItem(
                  icon: Icons.explore_outlined,
                  selectedIcon: Icons.explore,
                  title: label('nav.discover', 'Discover'),
                  selected: childPageTitle == null && index == 1,
                  active: _stableMenuActive['discover'] ?? true,
                  onTap: () => _selectDestination(1),
                ),
                Expanded(child: _plusMenuButton()),
                _bottomItem(
                  icon: Icons.chat_bubble_outline,
                  selectedIcon: Icons.chat_bubble,
                  title: label('nav.messages', 'Messages'),
                  selected: childPageTitle == null && index == 4,
                  active: _stableMenuActive['messages'] ?? true,
                  onTap: () => _selectDestination(4),
                ),
                if (hasProfile)
                  _bottomItem(
                    icon: Icons.person_outline,
                    selectedIcon: Icons.person,
                    title: label('nav.profile', 'Profile'),
                    selected: childPageTitle == null && index == 5,
                    active: _stableMenuActive['profile'] ?? true,
                    onTap: () => _selectDestination(5),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlusMenuItem {
  final String actionKey;
  final String displayName;
  final String iconKey;
  final int sortOrder;
  final bool active;

  const _PlusMenuItem({
    required this.actionKey,
    required this.displayName,
    required this.iconKey,
    required this.sortOrder,
    this.active = true,
  });
}
