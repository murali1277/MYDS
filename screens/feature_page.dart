import 'package:cine_connect/widgets/cc_signed_image.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'package:cine_connect/theme/runtime_theme.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cine_connect/l10n/app_localizations.dart';
import 'package:cine_connect/l10n/localization_lookup.dart';
import 'package:cine_connect/data/cine_repository.dart';
import 'package:cine_connect/features/media/cc_youtube_link.dart';
import 'package:cine_connect/features/media/cc_youtube_player.dart';
import 'package:cine_connect/features/home/all_crafts_dialog.dart';
import 'package:cine_connect/features/home/cinematic_media_loader.dart';
import 'package:cine_connect/features/home/home_search_bar.dart';
import 'notifications_screen.dart';
import 'cc_collaboration_screen.dart';
import 'magazine_landing_page.dart';
import 'professional_profile_form_page.dart';
import 'professional_profile_details_screen.dart';
import 'production_services_screen.dart';
import 'cinematic_section_header.dart';

Uri? _mediaUriForKey(String storageKey) {
  final key = storageKey.trim();
  if (key.isEmpty) return null;
  return Uri.tryParse(cineRepo.mediaUriByKey(key) ?? '');
}

const featureTables = <String, String>{
  'Home': 'cinema_buzz_posts',
  'Create': 'cinema_buzz_posts',
  'Messages': 'conversations',
  'Profile': 'professional_profiles',
  'Cinema Buzz': 'cinema_buzz_posts',
  '24 Crafts': 'crafts',
  'Classifieds': 'classifieds',
  'Influencers': 'influencers',
  'Academy': 'workshops',
  'Work Opportunities': 'opportunities',
  'Learning Hub': 'learning_resources',
  'Mentorship': 'mentors',
  'Resource Library': 'learning_resources',
  'Demo Film Studio': 'collaboration_calls',
  'Applications & Saved': 'opportunity_applications',
  'My Growth': 'learning_progress',
  'Production Readiness Planner': 'production_projects',
  'Media Storage': 'media_server_configs',
  'Notifications': 'notifications',
  'OTT & Film Library': 'movies',
  'Movie Reviews': 'movie_reviews',
  'Book Your Tickets': 'cinema_shows',
  'Awards': 'professional_awards',
  'Filmography': 'project_credits',
  'Projects': 'projects',
  'Reviews & Feedback': 'professional_reviews',
};

const featureLinks = <String, List<String>>{
  'Home': [
    'Cinema Buzz',
    'Talk of the Industry Professionals',
    '24 Crafts',
    'Academy',
    'Influencers',
    'Classifieds',
    'OTT & Film Library',
    'Work Opportunities',
  ],
  'Discover': [
    'Magazine',
    'Learning Hub',
    'Collaborations',
    'Work Opportunities',
  ],
  'Create': [
    'Create Cinema Buzz Post',
    'Create Collaboration Call',
    'Submit Industry Showcase',
    'Post Opportunity',
    'Post Classified',
  ],
  'Production Ready': [
    'Production Readiness Planner',
    'Media Storage',
    'OTT & Film Library',
    'Movie Reviews',
    '3D & Animation',
    'Book Your Tickets',
    '24 Crafts',
    'Classifieds',
  ],
  'Profile': [
    'Professional Profile',
    'Filmography',
    'Projects',
    'Awards',
    'Reviews & Feedback',
    'Edit Profile',
    'Settings',
  ],
  // Messages is a direct-conversation list. Inbox and collaboration requests
  // have separate destinations and are intentionally not shown as tiles here.
  'Messages': [],
};

class _CraftFeature {
  final String title;
  final String description;
  final IconData icon;
  final String kind;
  final String iconType;
  final String? mediaStorageKey;

  const _CraftFeature(
    this.title,
    this.description,
    this.icon,
    this.kind, {
    this.iconType = 'material',
    this.mediaStorageKey,
  });
}

class _HomeStat {
  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final Color tint;

  const _HomeStat({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.tint,
  });
}

class FeaturePage extends StatefulWidget {
  final String title;
  final String languageCode;
  final ValueChanged<String>? onOpenFeature;
  final VoidCallback? onSignOut;
  final VoidCallback? onProfileSaved;
  final void Function(double progress, String phase, int done, int total)?
      onHomeStartupProgress;
  final VoidCallback? onHomeStartupReady;

  const FeaturePage({
    super.key,
    required this.title,
    required this.languageCode,
    this.onOpenFeature,
    this.onSignOut,
    this.onProfileSaved,
    this.onHomeStartupProgress,
    this.onHomeStartupReady,
  });

  @override
  State<FeaturePage> createState() => _FeaturePageState();
}

class _FeaturePageState extends State<FeaturePage> {
  final TextEditingController search = TextEditingController();
  final PageController _spotlightController = PageController();
  Timer? _spotlightTimer;
  int _spotlightPage = 0;

  static const List<String> _spotlightAssets = <String>[
    'assets/cinema_spotlight/film_premiere.png',
    'assets/cinema_spotlight/audio_launch.png',
    'assets/cinema_spotlight/casting_collaboration.png',
    'assets/cinema_spotlight/learning_hub.png',
  ];

  static const List<String> _spotlightLabels = <String>[
    'Film Premieres & Events',
    'Audio Launches & Celebrations',
    'Casting & Collaboration',
    'Learning Hub & Masterclasses',
  ];

  static const List<String> _spotlightDestinations = <String>[
    'Cinema Buzz',
    'Cinema Buzz',
    'Work Opportunities',
    'Learning Hub',
  ];

  String filter = 'All';
  List<Map<String, dynamic>> data = [];
  List<Map<String, dynamic>> homeMovies = [];
  List<Map<String, dynamic>> homeProfessionals = [];
  List<Map<String, dynamic>> homeInterests = [];
  List<Map<String, dynamic>> homeServices = [];
  List<Map<String, dynamic>> homeExploreInterests = [];
  bool _homeDataLoaded = false;
  String? _homeExploreInterestsError;
  String? _homeServicesError;
  List<Map<String, dynamic>> allCraftCatalog = [];
  bool loading = false;
  String error = '';
  RealtimeChannel? _inboxMessagesChannel;
  String? _inboxMessagesUserId;
  RealtimeChannel? _homeOpportunitiesChannel;
  Timer? _homeOpportunitiesRefreshTimer;
  bool _inboxRefreshInProgress = false;
  double _destinationMediaProgress = 0.08;
  int _destinationImagesDone = 0;
  int _destinationImagesTotal = 0;
  String _destinationPhase = 'Finding cinema professionals...';
  int? _craftCount = 30;
  int? _professionalCount = 20;
  int? _opportunityCount = 5;
  // int? _verifiedPercent = 100;
  bool _statsLoading = false;
  String _tx(String key, String fallback) =>
      AppLocalizations.of(context).text(key, fallback);

  // Only allow known Material icon names from the database.
  // This avoids trying to evaluate arbitrary icon names at runtime.
  static const Map<String, IconData> _interestIcons = {
    'theater_comedy': Icons.theater_comedy,
    'movie_creation_outlined': Icons.movie_creation_outlined,
    'videocam_outlined': Icons.videocam_outlined,
    'edit_note': Icons.edit_note,
    'rate_review_outlined': Icons.rate_review_outlined,
    'lightbulb_outline': Icons.lightbulb_outline,
    'palette_outlined': Icons.palette_outlined,
    'brush_outlined': Icons.brush_outlined,
    'construction_outlined': Icons.construction_outlined,
    'checkroom_outlined': Icons.checkroom_outlined,
    'face_retouching_natural': Icons.face_retouching_natural,
    'content_cut': Icons.content_cut,
    'movie_filter_outlined': Icons.movie_filter_outlined,
    'color_lens_outlined': Icons.color_lens_outlined,
    'music_note': Icons.music_note,
    'lyrics_outlined': Icons.lyrics_outlined,
    'headphones_outlined': Icons.headphones_outlined,
    'mic_none': Icons.mic_none,
    'speaker': Icons.speaker,
    'mic': Icons.mic,
    'directions_run': Icons.directions_run,
    'sports_martial_arts': Icons.sports_martial_arts,
    'assignment_outlined': Icons.assignment_outlined,
    'campaign_outlined': Icons.campaign_outlined,
    'star_outline': Icons.star_outline,
    'view_in_ar_outlined': Icons.view_in_ar_outlined,
    'photo_camera': Icons.photo_camera,
    'local_shipping': Icons.local_shipping,
    'theaters': Icons.theaters,
    'event': Icons.event,
    'campaign': Icons.campaign,
    'fact_check': Icons.fact_check,
  };

  static const Map<String, String> _interestDestinations = {
    'actors': 'Actors',
    'directors': 'Directors',
    'dop': 'Cinematography',
    'cinematography': 'Cinematography',
    'script_writers': 'Writers & Lyricist',
    'writers_lyricist': 'Writers & Lyricist',
    'movie_reviews': 'Movie Reviews',
  };

  bool hasProfile = false;

  Map<String, dynamic>? _craftAnnouncement;
  bool _loadingAnnouncement = false;
  String? _announcementError;

  Future<void> _openExternalUrl(String url) async {
    var rawUrl = url.trim();
    if (rawUrl.isEmpty) return;
    if (!rawUrl.startsWith('http://') && !rawUrl.startsWith('https://')) {
      rawUrl = 'https://$rawUrl';
    }
    final uri = Uri.tryParse(rawUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // Craft keys are immutable identifiers supplied by public.crafts.
  // Never generate a key from a display title or special-case craft names.
  String _catalogCraftKey(String title) {
    final target = title.trim().toLowerCase();
    if (target.isEmpty) return '';
    for (final row in allCraftCatalog) {
      final names = [row['craft_name'], row['label'], row['feature_key']];
      if (names.any((name) =>
          name != null && name.toString().trim().toLowerCase() == target)) {
        return (row['craft_key'] ?? '').toString().trim();
      }
    }
    return '';
  }

  Future<String> _resolveCraftKeyFromDatabase() async {
    // The main shell currently routes by display title alone. Resolve that
    // legacy title against the authoritative Supabase crafts table; this also
    // works when this screen was opened without loading the catalog first.
    final cached = _catalogCraftKey(widget.title);
    if (cached.isNotEmpty) return cached;

    try {
      allCraftCatalog = await cineRepo.featureCatalog();
      final key = _catalogCraftKey(widget.title);
      if (key.isNotEmpty) return key;
    } catch (error) {
      // A catalog-loading failure should not prevent an exact database lookup.
      debugPrint('Craft catalog lookup failed: $error');
    }

    // Explicit lookup for a catalog that is filtered or has a different label.
    // Do not guess 'craft_<title>' because keys need not resemble names.
    final row = await Supabase.instance.client
        .from('crafts')
        .select('craft_key')
        .ilike('craft_name', widget.title.trim())
        .maybeSingle();
    return (row?['craft_key'] ?? '').toString().trim();
  }

  Future<void> _loadCraftAnnouncement() async {
    if (!mounted) return;
    setState(() {
      _loadingAnnouncement = true;
      _craftAnnouncement = null;
      _announcementError = null;
    });
    try {
      final craftKey = await _resolveCraftKeyFromDatabase();
      if (craftKey.isEmpty) {
        throw StateError('Craft not found in Supabase crafts catalog: '
            '${widget.title}');
      }
      final ann = await cineRepo.fetchCraftAnnouncement(craftKey);
      if (mounted) {
        setState(() {
          _craftAnnouncement = ann;
          _loadingAnnouncement = false;
        });
      }
    } catch (error) {
      debugPrint('Craft announcement fetch failed for ${widget.title}: $error');
      if (mounted) {
        setState(() {
          _announcementError = 'Unable to load craft announcement.';
          _loadingAnnouncement = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _spotlightTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_spotlightController.hasClients) return;
      final next = (_spotlightPage + 1) % _spotlightAssets.length;
      _spotlightController.animateToPage(
        next,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _configureInboxRealtime();
      _configureHomeOpportunitiesRealtime();
      load();
      _loadHomeStats();
      _checkMyProfile();
    });
  }

  Future<void> _checkMyProfile() async {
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

  @override
  void didUpdateWidget(covariant FeaturePage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.title != widget.title) {
      _configureInboxRealtime();
      _configureHomeOpportunitiesRealtime();

      // Home collections are retained while this FeaturePage State is reused
      // for other destinations. Avoid refetching them when returning to Home.
      final returningToCachedHome =
          widget.title.trim().toLowerCase() == 'home' &&
          _homeDataLoaded &&
          !loading;

      if (returningToCachedHome) {
        widget.onHomeStartupReady?.call();
      } else {
        load();
      }
    }
  }

  void _configureHomeOpportunitiesRealtime() {
    final isHome = widget.title.trim().toLowerCase() == 'home';
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (!isHome || userId == null || userId.isEmpty) {
      final oldChannel = _homeOpportunitiesChannel;
      _homeOpportunitiesChannel = null;
      _homeOpportunitiesRefreshTimer?.cancel();
      _homeOpportunitiesRefreshTimer = null;
      if (oldChannel != null) {
        unawaited(Supabase.instance.client.removeChannel(oldChannel));
      }
      return;
    }
    if (_homeOpportunitiesChannel != null) return;
    _homeOpportunitiesChannel = Supabase.instance.client
        .channel('home-opportunities-${identityHashCode(this)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'opportunities',
          callback: (_) {
            _homeOpportunitiesRefreshTimer?.cancel();
            _homeOpportunitiesRefreshTimer = Timer(
              const Duration(milliseconds: 350),
              _refreshHomeOpportunityCount,
            );
          },
        )
        .subscribe();
  }

  Future<void> _refreshHomeOpportunityCount() async {
    if (!mounted || widget.title.trim().toLowerCase() != 'home') return;
    try {
      final count = await _countPublishedOpportunities();
      if (mounted) setState(() => _opportunityCount = count);
    } catch (e) {
      debugPrint('Unable to refresh Home opportunities count: $e');
    }
  }

  void _configureInboxRealtime() {
    final isInbox = widget.title == 'Messages' || widget.title == 'Inbox';
    final userId = Supabase.instance.client.auth.currentUser?.id;

    if (!isInbox || userId == null || userId.isEmpty) {
      final oldChannel = _inboxMessagesChannel;
      _inboxMessagesChannel = null;
      _inboxMessagesUserId = null;
      if (oldChannel != null) {
        unawaited(Supabase.instance.client.removeChannel(oldChannel));
      }
      return;
    }

    if (_inboxMessagesChannel != null && _inboxMessagesUserId == userId) {
      return;
    }

    final oldChannel = _inboxMessagesChannel;
    _inboxMessagesChannel = null;
    if (oldChannel != null) {
      unawaited(Supabase.instance.client.removeChannel(oldChannel));
    }

    _inboxMessagesUserId = userId;
    _inboxMessagesChannel = Supabase.instance.client
        .channel('inbox-messages-$userId-${identityHashCode(this)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'user_messages',
          callback: (payload) {
            final row = payload.newRecord;
            final senderId = (row['sender_id'] ?? '').toString();
            final receiverId = (row['receiver_id'] ?? '').toString();
            if (senderId != userId && receiverId != userId) return;
            _refreshInboxConversations();
          },
        )
        .subscribe();
  }

  Future<void> _refreshInboxConversations() async {
    if (!mounted || _inboxRefreshInProgress ||
        (widget.title != 'Messages' && widget.title != 'Inbox')) {
      return;
    }
    _inboxRefreshInProgress = true;
    try {
      final latest = await cineRepo.fetchUserInboxConversations();
      if (!mounted) return;
      setState(() {
        data = latest;
        error = '';
      });
    } catch (e) {
      debugPrint('Inbox realtime refresh failed: ${e.runtimeType}');
    } finally {
      _inboxRefreshInProgress = false;
    }
  }

  @override
  void dispose() {
    final inboxChannel = _inboxMessagesChannel;
    _inboxMessagesChannel = null;
    if (inboxChannel != null) {
      unawaited(Supabase.instance.client.removeChannel(inboxChannel));
    }
    final homeChannel = _homeOpportunitiesChannel;
    _homeOpportunitiesChannel = null;
    _homeOpportunitiesRefreshTimer?.cancel();
    _homeOpportunitiesRefreshTimer = null;
    if (homeChannel != null) {
      unawaited(Supabase.instance.client.removeChannel(homeChannel));
    }
    _spotlightTimer?.cancel();
    _spotlightController.dispose();
    search.dispose();
    super.dispose();
  }

  String? get table => featureTables[widget.title];

  /// Reads exact counts from tables that exist in the current public schema.
  Future<int> _countRows(String table, {required String column}) async {
    final response = await Supabase.instance.client
        .from(table)
        .select(column)
        .count(CountOption.exact);
    return response.count;
  }

  Future<int> _countPublishedOpportunities() async {
    final response = await Supabase.instance.client
        .from('opportunities')
        .select('id')
        .eq('status', 'published')
        .count(CountOption.exact);
    return response.count;
  }

  Future<void> _loadHomeStats() async {
    if (!Supabase.instance.isInitialized || _statsLoading) return;
    setState(() => _statsLoading = true);

    try {
      final results = await Future.wait<int>([
        _countRows('crafts', column: 'craft_key'),
        _countRows('professional_profiles', column: 'user_id'),
        _countPublishedOpportunities(),
      ]);

      if (!mounted) return;
      setState(() {
        _craftCount = results[0];
        _professionalCount = results[1];
        _opportunityCount = results[2];
      });
    } catch (e) {
      debugPrint('Unable to load Home statistics: $e');
    } finally {
      if (mounted) setState(() => _statsLoading = false);
    }
  }

  String _compactStat(int? value) {
    if (value == null) return '—';
    if (value >= 1000000) {
      final millions = value / 1000000;
      return '${millions == millions.roundToDouble() ? millions.toInt() : millions.toStringAsFixed(1)}M+';
    }
    if (value >= 1000) {
      final thousands = value / 1000;
      return '${thousands == thousands.roundToDouble() ? thousands.toInt() : thousands.toStringAsFixed(1)}K+';
    }
    return '$value+';
  }

  bool get _ccCollaborationRoute => const {'collaborate','collaborations','demo film studio','create collaboration call','call out for collaboration'}.contains(widget.title.trim().toLowerCase());

  Future<void> load() async {
    if (_ccCollaborationRoute || widget.title == 'Work Opportunities') return;
    if (!mounted) {
      return;
    }

    setState(() {
      loading = true;
      error = '';
      _destinationMediaProgress = 0.08;
      _destinationImagesDone = 0;
      _destinationImagesTotal = 0;
      _destinationPhase = 'Finding cinema professionals...';
    });

    try {
      if (widget.title == 'Home') {
        widget.onHomeStartupProgress
            ?.call(0.08, 'Connecting to Cine Connect media...', 0, 0);
        // Resolve the active media tunnel once before building all Home cards.
        try {
          await cineRepo.getMediaApiBaseUrl(forceRefresh: true);
        } catch (_) {
          // The repository keeps its last-known endpoint, while Home can
          // still show its data and image placeholders.
        }
        widget.onHomeStartupProgress
            ?.call(0.20, 'Loading cinema collections...', 0, 0);
        final results = await Future.wait<List<Map<String, dynamic>>>([
          cineRepo.buzzingMovies(limit: 5),
          cineRepo.searchProfessionals(),
          cineRepo.homeInterests(),
        ]);
        homeMovies = results[0];
        homeProfessionals = results[1];
        homeInterests = results[2];
        // Independent Home sections and their imagery should be requested in
        // parallel, not held behind the previous section's network roundtrip.
        Future<List<Map<String, dynamic>>> safeServices() async {
          _homeServicesError = null;
          try {
            return await cineRepo.homeServiceTypes();
          } catch (exception) {
            debugPrint('Explore Services query note: $exception');
            return await cineRepo.homeServiceTypes();
          }
        }

        Future<List<Map<String, dynamic>>> safeExplore() async {
          _homeExploreInterestsError = null;
          try {
            return await cineRepo.homeExploreInterests();
          } catch (exception) {
            debugPrint('Explore Your Interests query note: $exception');
            return await cineRepo.homeExploreInterests();
          }
        }

        widget.onHomeStartupProgress
            ?.call(0.38, 'Loading crafts, services and interests...', 0, 0);
        // Both calls begin before either is awaited.
        final servicesPending = safeServices();
        final explorePending = safeExplore();
        final sections = await Future.wait([servicesPending, explorePending]);
        homeServices = sections[0];
        homeExploreInterests = sections[1];
        widget.onHomeStartupProgress
            ?.call(0.57, 'Preparing icons, posters and photographs...', 0, 0);
        // Warm just the small Home assets, with bounded concurrency. The UI
        // uses the same cacheWidth values, so its Image.network widgets reuse
        // the decoded images instead of fetching them again.
        if (mounted) {
          // The startup gate waits for the real bounded thumbnail batch,
          // rather than releasing after the old 2.6-second race.
          await _warmHomeImages();
        }
        // The Home collections and their first-screen image preparation are
        // now available for reuse when the user returns from another tab.
        _homeDataLoaded = true;
        data = [];
      } else if (widget.title == 'Cinema Crafts & Features') {
        final catalog = await cineRepo.featureCatalog();
        allCraftCatalog = catalog;
        data = [];
      } else if (widget.title == 'Discover' ||
          widget.title == 'Talk of the Industry Professionals') {
        data = await cineRepo.searchProfessionals();
        if (widget.title == 'Discover' && mounted) {
          setState(() {
            _destinationPhase = 'Preparing professional photos...';
            _destinationMediaProgress = 0.15;
          });
          await prewarmCinematicThumbnails(
            context: context,
            imageUrls: data.map((person) => (person['profile_photo_url'] ??
                    person['photo_url'] ??
                    person['avatar_url'] ??
                    person['image_url'] ??
                    '')
                .toString()),
            cacheWidth: 224,
            onProgress: (done, total) {
              if (!mounted) return;
              setState(() {
                _destinationImagesDone = done;
                _destinationImagesTotal = total;
                _destinationMediaProgress =
                    0.15 + 0.85 * (total == 0 ? 1 : done / total);
              });
            },
          );
        }
      } else if (_isCraftDetail) {
        // Start both independent reads. Announcement retrieval resolves the
        // craft_key from Supabase rather than synthesizing it from the title.
        final announcementLoad = _loadCraftAnnouncement();
        data = await cineRepo.searchProfessionals(craft: widget.title);
        await announcementLoad;
      } else if (widget.title == 'Messages' || widget.title == 'Inbox') {
        data = await cineRepo.fetchUserInboxConversations();
      } else if (table != null) {
        data = await cineRepo.rows(
          table!,
          orderBy: table == 'crafts' ? 'name' : 'created_at',
        );
      } else {
        data = [];
      }
    } catch (e) {
      error = e.toString();
    }

    if (mounted) {
      setState(() {
        loading = false;
      });
      if (widget.title == 'Home') {
        // Data and all bounded first-screen image requests have settled.
        // Failures continue as the existing tile-level placeholders.
        widget.onHomeStartupReady?.call();
      }
    }
  }

  List<Map<String, dynamic>> get visible {
    final q = search.text.toLowerCase();

    final results = data.where((record) {
      return q.isEmpty ||
          record.values.any(
            (value) => value.toString().toLowerCase().contains(q),
          );
    }).toList();

    if (widget.title == 'Messages' || widget.title == 'Inbox') {
      DateTime timestamp(Map<String, dynamic> record) =>
          DateTime.tryParse((record['created_at'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      results.sort((a, b) => timestamp(b).compareTo(timestamp(a)));
    }

    return results;
  }

  /// Home content keys use the Media Server's public image endpoint. Unlike
  /// Magazine storage-path images, these keys are not served by the thumbnail
  /// endpoint, so this keeps the existing Home artwork available.
  String? _homeMediaUriForKey(String storageKey) {
    return cineRepo.mediaUriByKey(storageKey);
  }

  // Prepare first-screen Home artwork before revealing cards. Network
  // requests overlap (six at a time), but decoded bitmaps remain small to
  // avoid the Android image-decoder OOM seen in the previous build.
  Future<void> _warmHomeImages() async {
    if (!mounted) return;
    final sizes = <String, int>{};
    void add(String? url, int width) {
      if (url == null || !url.startsWith('http')) return;
      sizes[url] = width;
    }

    for (final craft in homeInterests) {
      if ((craft['icon_type'] ?? '').toString().toLowerCase() != 'image')
        continue;
      final key = (craft['media_storage_key'] ?? '').toString().trim();
      if (key.isNotEmpty) add(_homeMediaUriForKey(key), 160);
    }
    for (final service in homeServices.take(3)) {
      final pathKey = (service['storage_path_key'] ?? '').toString();
      final fileName = (service['icon_key'] ?? '').toString();
      add(
          cineRepo.mediaThumbnailUriByStoragePath(pathKey, fileName,
                  maxDimension: 160) ??
              cineRepo.mediaUriByStoragePath(pathKey, fileName),
          160);
    }
    for (final interest in homeExploreInterests.take(3)) {
      add(_interestIconUrl(interest), 320);
    }
    // Movie artwork uses the exact same bounded decode size in its carousel.
    // Never predecode full-resolution movie posters into Android memory.
    for (final movie in homeMovies.take(5)) {
      final direct = (movie['thumbnail_url'] ??
              movie['poster_url'] ??
              movie['image_url'] ??
              movie['poster_path'] ??
              movie['thumbnail'] ??
              movie['poster'])
          ?.toString()
          .trim();
      final key = (movie['thumbnail_storage_key'] ??
              movie['poster_storage_key'] ??
              movie['media_storage_key'] ??
              movie['thumbnail_key'] ??
              movie['poster_key'])
          ?.toString()
          .trim();
      add(
          direct != null && direct.startsWith('http')
              ? direct
              : (key == null || key.isEmpty ? null : _homeMediaUriForKey(key)),
          768);
    }
    for (final person in homeProfessionals.take(8)) {
      add(
          (person['profile_photo_url'] ??
                  person['photo_url'] ??
                  person['avatar_url'] ??
                  person['image_url'])
              ?.toString(),
          512);
    }
    final urls = sizes.entries.toList(growable: false);
    var next = 0;
    var completed = 0;
    if (urls.isEmpty) {
      widget.onHomeStartupProgress?.call(0.99, 'Cinema artwork is ready', 0, 0);
      return;
    }
    widget.onHomeStartupProgress
        ?.call(0.60, 'Preparing cinema artwork...', 0, urls.length);
    Future<void> worker() async {
      while (mounted && next < urls.length) {
        final item = urls[next++];
        try {
          await precacheImage(
            ResizeImage.resizeIfNeeded(
                item.value, null, ccImageProvider(item.key)),
            context,
          ).timeout(const Duration(seconds: 8));
        } catch (_) {
          // Normal widget errorBuilder handles unavailable images.
        } finally {
          completed++;
          if (mounted) {
            widget.onHomeStartupProgress?.call(
                0.60 + 0.39 * completed / urls.length,
                'Preparing icons and artwork...',
                completed,
                urls.length);
          }
        }
      }
    }

    await Future.wait(
        List.generate(urls.length < 6 ? urls.length : 6, (_) => worker()));
  }

  void _openAllCraftsDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => AllCraftsDialog(
        initialCrafts: allCraftCatalog,
        loadCrafts: cineRepo.featureCatalog,
        icons: _interestIcons,
        translate: _tx,
        mediaUriForKey: _homeMediaUriForKey,
        onSelectCraft: _openFeature,
      ),
    );
  }

  bool get _isCraftDetail {
    final isKnownCraft = _allInterestItems.any(
      (item) => item.kind == 'craft' && item.title == widget.title,
    );
    final isCatalogCraft = allCraftCatalog.any((row) {
      final label = (row['label'] ?? row['feature_key'] ?? '').toString();
      final kind = (row['kind'] ?? row['item_type'] ?? row['type'] ?? 'craft')
          .toString()
          .toLowerCase();
      return label == widget.title && kind != 'feature' && kind != 'service';
    });
    final isCanonicalPage = featureTables.containsKey(widget.title) ||
        featureLinks.containsKey(widget.title) ||
        featureLinks.values.any((items) => items.contains(widget.title)) ||
        widget.title == 'Cinema Crafts & Features';
    return isKnownCraft ||
        isCatalogCraft ||
        (table == null && !isCanonicalPage && widget.title.trim().isNotEmpty);
  }

  Future<void> _onRegisterPressed() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      CineConnectMessageBox.show(context, message: _tx('professional_profile.sign_in_required', 'Please sign in before creating a professional profile.'), type: CineConnectMessageType.warning);
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfessionalProfileFormPage(
          craftTitle: widget.title,
          languageCode: widget.languageCode,
        ),
      ),
    );

    if (saved == true && mounted) {
      setState(() => hasProfile = true);
      await load();
      await _loadHomeStats();
      if (!mounted) return;
      widget.onProfileSaved?.call();
    }
  }

  void _openProfessionalProfile(Map<String, dynamic> profile) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfessionalProfileDetailsScreen(
          profile: profile,
          languageCode: widget.languageCode,
          onOpenFeature: _openFeature,
          onSignOut: widget.onSignOut,
        ),
      ),
    );
  }

  _CraftFeature? get _currentCraftFeature {
    final titleLower = widget.title.toLowerCase();
    for (final item in _allInterestItems) {
      if (item.title.toLowerCase() == titleLower) return item;
    }
    for (final item in _visibleInterestItems) {
      if (item.title.toLowerCase() == titleLower) return item;
    }
    return null;
  }

  Widget _craftHeaderIconWidget() {
    final feature = _currentCraftFeature;
    final iconData = feature?.icon ?? Icons.movie_creation_outlined;
    final storageKey = feature?.mediaStorageKey;
    final uri = feature?.iconType == 'image' && storageKey != null
        ? _mediaUriForKey(storageKey)
        : null;

    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: const Color(0xFF1F172E),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF2B223B), width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: uri != null
          ? ccImageNetwork(
              uri.toString(),
              width: 38,
              height: 38,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Icon(iconData, color: const Color(0xFF8B20F5), size: 22),
              cacheWidth: 128,
            )
          : Icon(iconData, color: const Color(0xFF8B20F5), size: 22),
    );
  }

  Widget _craftAnnouncementWidget() {
    final annText =
        (_craftAnnouncement?['anouncement'] ?? '').toString().trim();
    final urlLink = (_craftAnnouncement?['url_link'] ?? '').toString().trim();
    final rawLinkText = (_craftAnnouncement?['url_text'] ??
            _craftAnnouncement?['url_link_text'] ??
            '')
        .toString()
        .trim();
    final urlLinkText = rawLinkText.isNotEmpty ? rawLinkText : 'Learn More';

    if (_loadingAnnouncement) {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1425),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF2E223D)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Color(0xFF8B20F5)),
            ),
            SizedBox(width: 6),
            Text('Loading announcement...',
                style: TextStyle(color: Colors.white54, fontSize: 11)),
          ],
        ),
      );
    }

    if (_announcementError != null) {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF15101A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF2B223B)),
        ),
        child: Text(_announcementError!,
            style: const TextStyle(color: Color(0xFFD6AE63), fontSize: 11)),
      );
    }

    if (annText.isNotEmpty) {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF2B1D3D), Color(0xFF181222)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: const Color(0xFF8B20F5).withOpacity(0.6), width: 1.2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x338B20F5),
              blurRadius: 6,
              offset: Offset(0, 2),
            )
          ],
        ),
        child: InkWell(
          onTap: urlLink.isNotEmpty ? () => _openExternalUrl(urlLink) : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.campaign_outlined,
                  color: Color(0xFF8B20F5), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      annText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    if (urlLink.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(urlLinkText,
                              style: const TextStyle(
                                  color: Color(0xFFC9A5E8),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(width: 2),
                          const Icon(Icons.arrow_forward_ios,
                              size: 9, color: Color(0xFFC9A5E8)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF15101A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF2B223B)),
      ),
      child: const Row(
        children: [
          Icon(Icons.campaign_outlined, size: 15, color: Colors.white38),
          SizedBox(width: 6),
          Expanded(
            child: Text(
              '📢 No active announcements for this craft.',
              style: TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                  fontStyle: FontStyle.italic),
            ),
          ),
        ],
      ),
    );
  }

  Widget _craftDetailHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _craftHeaderIconWidget(),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            if (!hasProfile) ...[
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _onRegisterPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD6AE63),
                  foregroundColor: Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                child: Text(
                  _tx('common.register', 'Register'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 11),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: _craftAnnouncementWidget(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.title.trim().toLowerCase() == 'collaboration calls') {
      return const CcWorkOpportunities();
    }
    if (_ccCollaborationRoute) return CcCollaborationForm(key: ValueKey(widget.title));
    if (widget.title == 'Work Opportunities') return const CcWorkOpportunities();
    if (widget.title == 'Home') {
      if (loading) {
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF8B20F5)),
              SizedBox(height: 16),
              Text(
                'Loading cinema collections…',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        );
      }
      return _buildHome();
    }

    if (widget.title == 'Profile') {
      return ProfessionalProfileDetailsScreen(
        languageCode: widget.languageCode,
        onOpenFeature: _openFeature,
        onSignOut: widget.onSignOut,
        isEmbedded: true,
      );
    }

    if (widget.title == 'Edit Profile' ||
        widget.title == 'Actor Profile' ||
        widget.title == 'Professional Profile Form') {
      return ProfessionalProfileFormPage(
        languageCode: widget.languageCode,
        isEmbedded: true,
        onSaved: () {
          _checkMyProfile();
          widget.onProfileSaved?.call();
        },
      );
    }

    if (widget.title == 'Notifications') {
      return NotificationsScreen(
        onOpenFeature: _openFeature,
      );
    }

    if (widget.title == 'Magazine') {
      return const MagazineLandingPage();
    }

    if (widget.title == 'Cinema Crafts & Features') {
      return _buildAllInterests();
    }

    // Messages uses the member conversation list as its primary interface;
    // the legacy Inbox and Collaboration Requests shortcut tiles are hidden
    // here because collaboration requests have their own dedicated page.
    final links = widget.title == 'Messages'
        ? <String>[]
        : (featureLinks[widget.title] ?? []);

    return RefreshIndicator(
      onRefresh: () async {
        await load();
        await _loadHomeStats();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isCraftDetail)
            _craftDetailHeader()
          else if (widget.title != 'Messages') ...[
            Text(
              _headline(widget.title),
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _subhead(widget.title),
              style: const TextStyle(color: Colors.white70),
            ),
          ],
          if (widget.title == 'Home') ...[
            const SizedBox(height: 18),
            _banner(_tx(
                'home.headline', 'Your craft. Your people. Your next story.')),
            const SizedBox(height: 18),
            Text(
              _tx('home.your_interests', 'Explore Your Crafts'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          if (widget.title == 'Discover' ||
              widget.title == '24 Crafts' ||
              widget.title == 'Classifieds' ||
              widget.title == 'Academy' ||
              widget.title == 'Work Opportunities' ||
              widget.title == 'Influencers')
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: _tx('common.search_hint_records',
                      'Search and filter records'),
                ),
              ),
            ),
          if (links.isNotEmpty) ...[
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.1,
              ),
              itemCount: links.length,
              itemBuilder: (context, index) {
                return _linkCard(context, links[index]);
              },
            ),
          ],
          if (widget.title != 'Home' && widget.title != 'Discover') ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title == 'Messages'
                        ? 'Messages'
                        : table == null
                            ? '${_tx('common.explore_prefix', 'Explore')} ${widget.title}'
                            : '${widget.title} Members',
                    style: TextStyle(
                      fontSize: widget.title == 'Messages' ? 25 : 17,
                      fontWeight: widget.title == 'Messages'
                          ? FontWeight.bold
                          : FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: load,
                  icon: const Icon(Icons.refresh, color: Colors.white70),
                ),
              ],
            ),
            if (widget.title == 'Messages')
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 10),
                child: TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'search sender by Name, Craft, Location',
                    hintStyle: const TextStyle(color: Colors.white54),
                    prefixIcon: const Icon(Icons.search, color: Colors.white70),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              search.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close, color: Colors.white70),
                          ),
                    filled: true,
                    fillColor: const Color(0xFF15121E),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF2B223B)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF2B223B)),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (loading)
              widget.title == 'Discover'
                  ? CinematicMediaLoader(
                      title: 'Discover Cinema Professionals',
                      phase: _destinationPhase,
                      progress: _destinationMediaProgress,
                      completed: _destinationImagesDone,
                      total: _destinationImagesTotal,
                    )
                  : const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    ),
            if (!loading && visible.isEmpty)
              _emptyState(
                widget.title == 'Messages'
                    ? 'No messages'
                    : _tx('common.no_records_setup',
                        'No member profiles found for this craft yet.'),
              ),
            if (error.isNotEmpty)
              Text(
                error,
                style: const TextStyle(color: Colors.redAccent),
              ),
            if (!loading) ...visible.map((record) => _recordCard(record)),
          ],
        ],
      ),
    );
  }

  static const List<_CraftFeature> _allInterestItems = [
    _CraftFeature('Direction', 'Directors who shape the story and vision.',
        Icons.movie_creation_outlined, 'craft'),
    _CraftFeature(
        'Story & Screenplay',
        'Writers who create stories and screenplays.',
        Icons.edit_note,
        'craft'),
    _CraftFeature('Acting', 'Actors who bring characters to life.',
        Icons.theater_comedy, 'craft'),
    _CraftFeature(
        'Cinematography',
        'DOPs and camera professionals shaping visuals.',
        Icons.videocam_outlined,
        'craft'),
    _CraftFeature('Lighting', 'Lighting designers and technicians.',
        Icons.lightbulb_outline, 'craft'),
    _CraftFeature(
        'Production Design',
        'Professionals creating the visual world.',
        Icons.palette_outlined,
        'craft'),
    _CraftFeature(
        'Art Direction',
        'Art directors building sets and environments.',
        Icons.brush_outlined,
        'craft'),
    _CraftFeature('Set Construction', 'Teams that build cinematic sets.',
        Icons.construction_outlined, 'craft'),
    _CraftFeature('Costume Design', 'Costume designers and stylists.',
        Icons.checkroom_outlined, 'craft'),
    _CraftFeature('Makeup', 'Makeup artists and character makeup teams.',
        Icons.face_retouching_natural, 'craft'),
    _CraftFeature('Hair', 'Hair stylists and hair designers.',
        Icons.content_cut, 'craft'),
    _CraftFeature('Editing', 'Editors shaping story, pace and emotion.',
        Icons.movie_filter_outlined, 'craft'),
    _CraftFeature('DI & Color', 'Colorists and digital intermediate artists.',
        Icons.color_lens_outlined, 'craft'),
    _CraftFeature(
        'Music', 'Music directors and composers.', Icons.music_note, 'craft'),
    _CraftFeature('Lyrics', 'Lyricists creating songs and themes.',
        Icons.lyrics_outlined, 'craft'),
    _CraftFeature('Sound Design', 'Sound designers and audio creators.',
        Icons.headphones_outlined, 'craft'),
    _CraftFeature('Dubbing & Sync', 'Dubbing, sync and dialogue professionals.',
        Icons.mic_none, 'craft'),
    _CraftFeature('Re-Recording', 'Re-recording mixers and final sound teams.',
        Icons.speaker, 'craft'),
    _CraftFeature('Playback Singing', 'Playback singers and vocal artists.',
        Icons.mic, 'craft'),
    _CraftFeature('Choreography', 'Choreographers and dance teams.',
        Icons.directions_run, 'craft'),
    _CraftFeature(
        'Action & Stunts',
        'Stunt coordinators and action performers.',
        Icons.sports_martial_arts,
        'craft'),
    _CraftFeature('Dance', 'Dance performers and supporting teams.',
        Icons.directions_run, 'craft'),
    _CraftFeature(
        'Production',
        'Producers, line producers and production teams.',
        Icons.assignment_outlined,
        'craft'),
    _CraftFeature(
        'Publicity & Distribution',
        'Publicity, marketing and distribution professionals.',
        Icons.campaign_outlined,
        'craft'),
    _CraftFeature('Movie Reviews', 'Read and write reviews for Telugu movies.',
        Icons.star_outline, 'feature'),
    _CraftFeature(
        'Influencers',
        'Discover cinema and entertainment influencers.',
        Icons.star_outline,
        'feature'),
    _CraftFeature('3D & Animation', 'Explore animation and visual effects.',
        Icons.view_in_ar_outlined, 'feature'),
  ];

  List<_CraftFeature> get _visibleInterestItems {
    // All Crafts comes from public.crafts; never silently substitute stale static data.
    return allCraftCatalog.map((row) {
      final label =
          (row['label'] ?? row['craft_name'] ?? row['feature_key'] ?? '')
              .toString();
      final iconKey = (row['icon_key'] ?? '').toString();
      final iconType = (row['icon_type'] ?? 'material').toString();
      final mediaStorageKey = row['media_storage_key']?.toString();
      return _CraftFeature(
        label,
        'Explore $label and connect with cinema professionals.',
        _interestIcons[iconKey] ?? Icons.movie_outlined,
        'craft',
        iconType: iconType,
        mediaStorageKey: mediaStorageKey,
      );
    }).toList();
  }

  Widget _craftIcon(_CraftFeature item) {
    final storageKey = item.mediaStorageKey;
    final uri = item.iconType == 'image' && storageKey != null
        ? _mediaUriForKey(storageKey)
        : null;

    if (uri != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: ccImageNetwork(
          uri.toString(),
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              item.icon,
              color: const Color(0xFF8B20F5),
              size: 25,
            );
          },
          cacheWidth: 160,
        ),
      );
    }

    return Icon(
      item.icon,
      color: const Color(0xFF8B20F5),
      size: 25,
    );
  }

  String _craftTranslationKey(String title) {
    final normalized = title
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return normalized;
  }

  String _craftsSearchQuery = '';

  Widget _buildAllInterests() {
    final query = _craftsSearchQuery.trim().toLowerCase();
    final filteredCrafts = _visibleInterestItems.where((item) {
      if (query.isEmpty) return true;
      final itemKey = _craftTranslationKey(item.title);
      final translatedTitle =
          _tx('craft.title.$itemKey', item.title).toLowerCase();
      return item.title.toLowerCase().contains(query) ||
          translatedTitle.contains(query);
    }).toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 28),
      children: [
        Text(
          _tx('page.crafts.title', 'All Crafts'),
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _tx('page.crafts.intro',
              'Explore the creative crafts that bring cinema to life.'),
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 14,
            height: 1.35,
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 14),

        // Search Bar for Crafts
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFF181424),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFF8B20F5), width: 1.4),
          ),
          child: TextField(
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: Colors.white70),
              suffixIcon: _craftsSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear,
                          color: Colors.white54, size: 20),
                      onPressed: () => setState(() => _craftsSearchQuery = ''),
                    )
                  : null,
              hintText: _tx('crafts.search_hint',
                  'Search crafts (e.g. Acting, Direction, Editing)...'),
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            ),
            onChanged: (val) => setState(() => _craftsSearchQuery = val),
          ),
        ),
        const SizedBox(height: 18),

        if (filteredCrafts.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                _tx('crafts.no_matching', 'No matching crafts found.'),
                style: const TextStyle(color: Colors.white60, fontSize: 14),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final columns = width >= 1000
                  ? 4
                  : width >= 650
                      ? 3
                      : 2;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredCrafts.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: width >= 1000
                      ? 3.6
                      : width >= 650
                          ? 3.2
                          : 2.8,
                ),
                itemBuilder: (context, index) {
                  final item = filteredCrafts[index];
                  final itemKey = _craftTranslationKey(item.title);
                  final translatedTitle =
                      _tx('craft.title.$itemKey', item.title);
                  return Material(
                    color: const Color(0xFF15121E),
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openFeature(item.title),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF15121E),
                          border: Border.all(
                            color: const Color(0xFF2B223B),
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFF221A30),
                                border:
                                    Border.all(color: const Color(0xFF3B2B4B)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: _craftIcon(item),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                translatedTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        const SizedBox(height: 20),
        Text(
          _tx('page.crafts.more_label', 'MORE TO EXPLORE'),
          style: const TextStyle(
            color: Color(0xFFD6AE63),
            fontSize: 11,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w800,
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _tx('page.crafts.more_title', 'More Cine Connect Features'),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _tx('page.crafts.more_description',
              'Discover films and entertainment beyond the 24 crafts.'),
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 14,
            height: 1.35,
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: _moreFeatureCard(
                    icon: Icons.live_tv_outlined,
                    title:
                        _tx('feature.ott_film_library', 'OTT & Film Library'),
                    description: _tx('feature.ott_film_library.description',
                        'Browse films by language, genre and title.'),
                    actionLabel: _tx('feature.explore_films',
                        'Explore films ÃƒÂ¢Ã¢â‚¬Â Ã¢â‚¬â„¢'),
                    onTap: () => _openFeature('OTT & Film Library'),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _moreFeatureCard(
                    icon: Icons.confirmation_number_outlined,
                    title: _tx('feature.book_tickets', 'Book Your Tickets'),
                    description: _tx('feature.book_tickets.description',
                        'Browse cinema show listings.'),
                    actionLabel: _tx(
                        'feature.find_shows', 'Find shows ÃƒÂ¢Ã¢â‚¬Â Ã¢â‚¬â„¢'),
                    onTap: () => _openFeature('Book Your Tickets'),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _moreFeatureCard({
    required IconData icon,
    required String title,
    required String description,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFF111317),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF292D35)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: const Color(0xFFD6AE63), size: 22),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.3,
                  color: Colors.white70,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFD6AE63),
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // CC_HOME_PAIRED_SECTION_LINES_V1
  // Visually frames Home sections only. No data or navigation behavior changes.
  Widget _ccHomeHalfRule({required bool fromLeft, double verticalGap = 9}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalGap),
      child: Align(
        alignment: fromLeft ? Alignment.centerLeft : Alignment.centerRight,
        child: FractionallySizedBox(
          widthFactor: 0.53,
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: fromLeft
                    ? [
                        RuntimeTheme.paint(context, Color(0xAA76359E), 'border'),
                        RuntimeTheme.paint(context, Color(0x553D2754), 'border'),
                        Colors.transparent
                      ]
                    : [
                        Colors.transparent,
                        RuntimeTheme.paint(context, Color(0x553D2754), 'border'),
                        RuntimeTheme.paint(context, Color(0xAA76359E), 'border')
                      ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHome() {
    final query = search.text.trim().toLowerCase();
    final matchingMovies = homeMovies
        .where((movie) =>
            query.isEmpty ||
            movie.values.any((value) =>
                value != null &&
                value.toString().toLowerCase().contains(query)))
        .toList();
    final matchingProfessionals = homeProfessionals
        .where((person) =>
            query.isEmpty ||
            person.values.any((value) =>
                value != null &&
                value.toString().toLowerCase().contains(query)))
        .toList();

    return RefreshIndicator(
      onRefresh: () async {
        await load();
        await _loadHomeStats();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        children: [
          HomeSearchBar(
            controller: search,
            hintText: _tx(
              'home.search_hint',
              'Search professionals, movies, influencers, workshops, classifieds',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (query.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
                _tx('home.matching_results',
                    'Matching movies and professionals'),
                style: _sectionStyle),
            if (matchingMovies.isEmpty && matchingProfessionals.isEmpty)
              _emptyState(_tx('home.no_matching_results',
                  'No matching movies or professionals found in the currently loaded records.')),
            ...matchingMovies
                .map((movie) => _searchResultCard(movie, isMovie: true)),
            ...matchingProfessionals
                .map((person) => _searchResultCard(person, isMovie: false)),
          ] else ...[
            const SizedBox(height: 12),
            // 1. Buzzing Movies ALWAYS ON TOP (1st Section)
            if (homeMovies.isNotEmpty) _homeYoutubeFeaturedSection(),

            // 2. Explore Your Crafts
            if (homeInterests.isNotEmpty) ...[
              CinematicSectionHeader(
                title: _tx('home.your_interests', 'Explore Your Crafts'),
                subtitle: _tx('home.crafts_section_subtitle',
                    'Find your people. Build your career.'),
                icon: Icons.movie_creation_outlined,
                topSpacing: 12,
                bottomSpacing: 10,
              ),
              _homeCraftsGrid(),
              _ccHomeHalfRule(fromLeft: false),
            ],

            _exploreYourInterestsSection(),
            _ccHomeHalfRule(fromLeft: false),
            _exploreServicesSection(),
            _ccHomeHalfRule(fromLeft: false),
            const SizedBox(height: 18),
            _cinemaSpotlightSection(),
            _ccHomeHalfRule(fromLeft: false),
            if (error.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(error, style: const TextStyle(color: Colors.redAccent)),
            ],
            const SizedBox(height: 32),
            _ccHomeHalfRule(fromLeft: true),
            _homeStatsBar(),
            _ccHomeHalfRule(fromLeft: false),
          ],
        ],
      ),
    );
  }

  void _openProductionServices({String? serviceTypeId, String? serviceName}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ProductionServicesScreen(
        serviceTypeId: serviceTypeId,
        serviceName: serviceName,
      ),
    ));
  }

  Widget _cinemaSpotlightSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CinematicSectionHeader(
          title: _tx('home.cinema_spotlight', 'Cinema Spotlight'),
          subtitle: _tx('home.cinema_spotlight_subtitle',
              'Discover the moments that move cinema.'),
          icon: Icons.local_movies_outlined,
          topSpacing: 18,
          bottomSpacing: 12,
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: AspectRatio(
            aspectRatio: 2.0, // 50% taller than the previous 3:1 carousel
            child: PageView.builder(
              controller: _spotlightController,
              itemCount: _spotlightAssets.length,
              onPageChanged: (index) {
                if (mounted) setState(() => _spotlightPage = index);
              },
              itemBuilder: (context, index) => InkWell(
                onTap: () => _openFeature(_spotlightDestinations[index]),
                child: Container(
                  decoration: BoxDecoration(
                    color: RuntimeTheme.paint(context, Color(0xFF130F19), 'surface'),
                    border: Border.all(
                      color: RuntimeTheme.paint(context, Color(0xFFAD7F3B), 'border'),
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    _spotlightAssets[index],
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit
                        .fill, // Fill the full 2:1 carousel, without letterboxing.
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (context, error, stackTrace) {
                      debugPrint('Cinema Spotlight asset failed: '
                          '${_spotlightAssets[index]} — $error');
                      return Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 30,
                          color: RuntimeTheme.paint(context, Color(0xFFAD7F3B), 'border'),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _spotlightAssets.length; i++)
              InkWell(
                onTap: () => _spotlightController.animateToPage(
                  i,
                  duration: Duration(milliseconds: 360),
                  curve: Curves.easeInOut,
                ),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 240),
                    width: i == _spotlightPage ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _spotlightPage
                          ? RuntimeTheme.paint(context, Color(0xFFAA43FF), 'primary')
                          : RuntimeTheme.paint(context, Color(0xFF62546D), 'border'),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Display all Home-visible crafts in database order, four columns per row.
  /// The final More tile retains the existing AllCraftsDialog navigation flow.
  Widget _homeCraftsGrid() {
    // A dedicated More action is always displayed exactly once, even if an
    // old database row also happens to be named "More".
    final crafts = homeInterests.where((craft) {
      final key = (craft['feature_key'] ?? '').toString().trim().toLowerCase();
      final label = (craft['label'] ?? '').toString().trim().toLowerCase();
      return key != 'more' && key != 'craft_more' && label != 'more';
    }).toList();

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: crafts.length + 1, // All crafts, followed by More.
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 12,
        crossAxisSpacing: 0,
        mainAxisExtent: 88,
      ),
      itemBuilder: (context, index) {
        if (index == crafts.length) {
          return Center(
            child: _exploreServicesRoundTile(
              title: _tx('common.more', 'More'),
              fallbackIcon: Icons.apps_rounded,
              onTap: _openAllCraftsDialog,
            ),
          );
        }

        final craft = crafts[index];
        final label =
            (craft['label'] ?? craft['feature_key'] ?? '').toString().trim();
        final key = (craft['feature_key'] ?? '').toString().trim();
        final iconType =
            (craft['icon_type'] ?? '').toString().trim().toLowerCase();
        final iconKey = (craft['icon_key'] ?? '').toString().trim();
        final storageKey = (craft['media_storage_key'] ?? '').toString().trim();
        final url = iconType == 'image' && storageKey.isNotEmpty
            ? _homeMediaUriForKey(storageKey)
            : null;
        final destination = _interestDestinations[key] ??
            _interestDestinations[key.replaceFirst(RegExp(r'^craft_'), '')] ??
            label;

        return Center(
          child: _exploreServicesRoundTile(
            title: label,
            fallbackIcon: _interestIcons[iconKey] ?? Icons.movie_outlined,
            url: url,
            onTap: () => _openFeature(destination),
          ),
        );
      },
    );
  }

  Widget _exploreServicesSection() {
    final services = homeServices
        .where((row) =>
            (row['service_key'] ?? '').toString().trim().toLowerCase() !=
            'more')
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CinematicSectionHeader(
          title: _tx('home.explore_services', 'Explore Services'),
          subtitle: _tx('home.services_section_subtitle',
              'Everything you need for your next production.'),
          icon: Icons.miscellaneous_services_outlined,
          topSpacing: 28,
          bottomSpacing: 14,
        ),
        if (_homeServicesError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _homeServicesError!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 11),
            ),
          ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: services.length + 1,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 0,
            mainAxisExtent: 74,
          ),
          itemBuilder: (context, index) {
            if (index == services.length) {
              return Center(
                child: _exploreServicesMoreTile(),
              );
            }
            return Center(
              child: _exploreServiceTile(services[index]),
            );
          },
        ),
      ],
    );
  }

  Widget _exploreServiceTile(Map<String, dynamic> service) {
    final title = (service['service_name'] ?? '').toString();
    final pathKey = (service['storage_path_key'] ?? '').toString();
    final fileName = (service['icon_key'] ?? '').toString();
    final url = cineRepo.mediaThumbnailUriByStoragePath(
          pathKey,
          fileName,
          maxDimension: 160,
        ) ??
        cineRepo.mediaUriByStoragePath(pathKey, fileName);

    return _exploreServicesRoundTile(
      title: title,
      url: url,
      fallbackIcon: Icons.miscellaneous_services_outlined,
      onTap: () => _openProductionServices(
        serviceTypeId: (service['id'] ?? '').toString(),
        serviceName: title,
      ),
    );
  }

  Widget _exploreServicesMoreTile() {
    return _exploreServicesRoundTile(
      title: 'More',
      fallbackIcon: Icons.window_rounded,
      onTap: () => _openProductionServices(),
    );
  }

  Widget _exploreServicesRoundTile({
    required String title,
    required IconData fallbackIcon,
    required VoidCallback onTap,
    String? url,
  }) {
    // Reproduce the Crafts _InterestTile visual structure without modifying
    // its own widget: 52x52 circular frame, 76x84 tile and the same typography.
    Widget fallback() => Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [RuntimeTheme.paint(context, Color(0xFF2D1F45), 'surface'), RuntimeTheme.paint(context, Color(0xFF1F172E), 'surface')],
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            fallbackIcon,
            color: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary'),
            size: 18,
          ),
        );

    return Tooltip(
      message: title,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: SizedBox(
          width: 70,
          height: 74,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: RuntimeTheme.paint(context, Color(0xFF1F172E), 'surface'),
                  border: Border.all(
                    color: RuntimeTheme.paint(context, Color(0xFF2B223B), 'border'),
                    width: 1.2,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: url == null || url.isEmpty
                    ? fallback()
                    : Transform.scale(
                        scale: 1.23,
                        child: ccImageNetwork(
                          url,
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                          cacheWidth: 160,
                          filterQuality: FilterQuality.medium,
                          gaplessPlayback: true,
                          errorBuilder: (context, error, stackTrace) {
                            debugPrint(
                                '[HOME SERVICE ICON] Failed to load: $error');
                            return fallback();
                          },
                          loadingBuilder: (_, child, progress) =>
                              progress == null ? child : fallback(),
                        ),
                      ),
              ),
              SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: RuntimeTheme.paint(context, Colors.white, 'text'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Populate the Home interest cards from public.explore_interests.
  /// Only three appear in this row; the fourth slot remains the Discover/More
  /// shortcut as in the previously approved Home layout. Names and images are
  /// always sourced from the database, never from a Flutter asset list.
  /// Home: every active and Home-visible Supabase interest, four columns per row.
  /// The View All action opens the same live-loaded set as a scrollable catalogue.
  /// No hardcoded interest count and no permanent More tile.
  Widget _exploreYourInterestsSection() {
    final visible = homeExploreInterests
        .where(
            (row) => (row['interest_name'] ?? '').toString().trim().isNotEmpty)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CinematicSectionHeader(
          title: _tx('home.explore_your_interests', 'Explore Your Interests'),
          subtitle: _tx('home.interests_section_subtitle',
              'Discover stories, learning and opportunities.'),
          icon: Icons.auto_awesome_outlined,
          topSpacing: 28,
          bottomSpacing: 4,
        ),
        if (_homeExploreInterestsError != null)
          Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              _homeExploreInterestsError!,
              style: TextStyle(color: Colors.orangeAccent, fontSize: 11),
            ),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed:
                visible.isEmpty ? null : () => _openAllInterestsDialog(visible),
            icon: Icon(Icons.grid_view_rounded, size: 15),
            label: Text(_tx('common.view_all', 'View All')),
            style: TextButton.styleFrom(
              foregroundColor: RuntimeTheme.paint(context, Color(0xFFD4A2FF), 'primary'),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 0),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        if (visible.isEmpty && _homeExploreInterestsError == null)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No interests available.',
                style: TextStyle(color: RuntimeTheme.paint(context, Colors.white54, 'text'), fontSize: 12)),
          ),
        if (visible.isNotEmpty)
          GridView.builder(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: visible.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 12,
              mainAxisSpacing: 14,
              mainAxisExtent: 128,
            ),
            itemBuilder: (context, index) {
              final row = visible[index];
              final name = (row['interest_name'] ?? '').toString().trim();
              return _homeInterestTile(
                title: name,
                imageUrl: _interestIconUrl(row),
                fallbackIcon: Icons.auto_awesome_outlined,
                onTap: () => _openConfiguredInterest(row),
              );
            },
          ),
      ],
    );
  }

  void _openAllInterestsDialog(List<Map<String, dynamic>> interests) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final screen = MediaQuery.sizeOf(dialogContext);
        return Dialog(
          backgroundColor: RuntimeTheme.paint(context, Color(0xFF15101E), 'surface'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: RuntimeTheme.paint(context, Color(0xFF7633AE), 'border')),
          ),
          insetPadding:
              EdgeInsets.symmetric(horizontal: 14, vertical: 24),
          child: SizedBox(
            width: screen.width < 540 ? screen.width - 28 : 512,
            height: screen.height * 0.68,
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 10, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _tx('home.explore_your_interests',
                              'Explore Your Interests'),
                          style: TextStyle(
                            fontSize: 16,
                            color: RuntimeTheme.paint(context, Colors.white, 'text'),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: Icon(Icons.close, color: RuntimeTheme.paint(context, Colors.white70, 'text')),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: EdgeInsets.fromLTRB(12, 8, 12, 16),
                    itemCount: interests.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: screen.width < 370 ? 3 : 4,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 14,
                      mainAxisExtent: 128,
                    ),
                    itemBuilder: (context, index) {
                      final row = interests[index];
                      final name =
                          (row['interest_name'] ?? '').toString().trim();
                      return _homeInterestTile(
                        title: name,
                        imageUrl: _interestIconUrl(row),
                        fallbackIcon: Icons.auto_awesome_outlined,
                        onTap: () {
                          Navigator.of(dialogContext).pop();
                          _openConfiguredInterest(row);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openConfiguredInterest(Map<String, dynamic> row) {
    final name = (row['interest_name'] ?? row['title'] ?? '').toString().toLowerCase();
    final page = (row['page'] ?? '').toString().toLowerCase();
    final path = (row['storage_path_key'] ?? '').toString().toLowerCase();

    String destination = 'Collaborate';

    if (name.contains('collaborat') || path.contains('collaborat') || page.contains('collaborat')) {
      destination = 'Collaborate';
    } else if (name.contains('learn') || path.contains('learn') || page.contains('learn')) {
      destination = 'Learning Hub';
    } else if (name.contains('magazin') || name.contains('article') || path.contains('magazin') || page.contains('magazin')) {
      destination = 'Magazine';
    } else if (name.contains('work') || name.contains('crew') || name.contains('call') || name.contains('opportunit') || path.contains('work') || page.contains('work')) {
      destination = 'Work Opportunities';
    } else {
      destination = _interestDestinations[row['craft_key'] ?? ''] ?? 'Collaborate';
    }

    _openFeature(destination);
  }

  String? _interestIconUrl(Map<String, dynamic> row) {
    final pathKey = (row['storage_path_key'] ?? row['icon_path'] ?? row['media_storage_key'] ?? '').toString().trim();
    if (pathKey.isEmpty) return null;
    return cineRepo.mediaUriByKey(pathKey);
  }

  /// Retains the approved compact icon cards, 12 px column gaps and glow.
  Widget _homeInterestTile({
    required String title,
    required String? imageUrl,
    required IconData fallbackIcon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FractionallySizedBox(
            widthFactor: 0.82,
            alignment: Alignment.center,
            child: AspectRatio(
              aspectRatio: 0.82,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: RuntimeTheme.paint(context, Color(0xFF1B1126), 'surface'),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary'),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary').withOpacity(0.28),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imageUrl != null && imageUrl.isNotEmpty)
                      ccImageNetwork(
                        imageUrl,
                        fit: BoxFit.cover,
                        cacheWidth: 320,
                        filterQuality: FilterQuality.low,
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) => Icon(
                          fallbackIcon,
                          color: RuntimeTheme.paint(context, Color(0xFFD6C7FB), 'primary'),
                          size: 32,
                        ),
                      )
                    else
                      Icon(
                        fallbackIcon,
                        color: RuntimeTheme.paint(context, Color(0xFFD6C7FB), 'primary'),
                        size: 32,
                      ),
                    if (imageUrl == null || imageUrl.isEmpty)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary').withOpacity(0.88),
                            shape: BoxShape.circle,
                          ),
                          child:
                              Icon(fallbackIcon, size: 13, color: RuntimeTheme.paint(context, Colors.white, 'onPrimary')),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: 7),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: RuntimeTheme.paint(context, Colors.white, 'text'),
              fontSize: 11.5,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  void _openYoutubePlayerModal(BuildContext context, String videoId, String title) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RuntimeTheme.paint(context, Color(0xFF100B17), 'surface'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 12,
            bottom: MediaQuery.of(context).padding.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: RuntimeTheme.paint(context, Colors.white30, 'text'),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: RuntimeTheme.paint(context, Colors.white, 'text'),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: RuntimeTheme.paint(context, Colors.white70, 'text')),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary'), width: 1.2),
                ),
                child: CcYoutubePlayer(
                  key: ValueKey(videoId),
                  videoId: videoId,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  int _featuredMovieIndex = 0;
  late final PageController _buzzingMoviePageController = PageController();

  Widget _homeYoutubeFeaturedSection() {
    if (homeMovies.isEmpty) return const SizedBox.shrink();

    final validMovies = homeMovies.where((m) {
      final url = (m['you_tube_url'] ?? m['youtube_url'] ?? '').toString().trim();
      return CcYoutubeLink.videoId(url) != null;
    }).toList();

    if (validMovies.isEmpty) return const SizedBox.shrink();

    final currentIndex = _featuredMovieIndex % validMovies.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CinematicSectionHeader(
          title: _tx('home.buzzing_movies', 'Buzzing Movies'),
          subtitle: _tx('home.buzzing_movies_subtitle', 'Watch trailers, teasers & spotlights'),
          icon: Icons.play_circle_fill_rounded,
          topSpacing: 10,
          bottomSpacing: 10,
        ),
        SizedBox(
          height: 200,
          child: PageView.builder(
            controller: _buzzingMoviePageController,
            itemCount: validMovies.length,
            onPageChanged: (index) {
              setState(() {
                _featuredMovieIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final movie = validMovies[index];
              final title = (movie['title'] ?? movie['name'] ?? 'Movie').toString();
              final youtubeUrl = (movie['you_tube_url'] ?? movie['youtube_url'] ?? '').toString().trim();
              final videoId = CcYoutubeLink.videoId(youtubeUrl)!;
              final posterUrl = 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';

              return InkWell(
                onTap: () => _openYoutubePlayerModal(context, videoId, title),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF8B20F5).withOpacity(0.6), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8B20F5).withOpacity(0.25),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12.8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ccImageNetwork(
                          posterUrl,
                          fit: BoxFit.cover,
                          cacheWidth: 800,
                          errorBuilder: (_, __, ___) => Container(
                            color: const Color(0xFF1B1126),
                            child: const Center(
                              child: Icon(Icons.movie_outlined, color: Colors.white54, size: 40),
                            ),
                          ),
                        ),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF8B20F5), width: 1.5),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Color(0xFFD6AE63),
                              size: 36,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [Colors.black87, Colors.transparent],
                              ),
                            ),
                            child: Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (validMovies.length > 1) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(validMovies.length, (index) {
              final active = index == currentIndex;
              return InkWell(
                onTap: () {
                  if (_buzzingMoviePageController.hasClients) {
                    _buzzingMoviePageController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeInOut,
                    );
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: active ? 32 : 12,
                    height: 10,
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFFD6AE63) : Colors.white30,
                      borderRadius: BorderRadius.circular(10),
                      border: active
                          ? Border.all(color: const Color(0xFF8B20F5), width: 1.5)
                          : null,
                      boxShadow: active
                          ? const [
                              BoxShadow(
                                color: Color(0x888B20F5),
                                blurRadius: 6,
                                spreadRadius: 0.5,
                              )
                            ]
                          : null,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
        const SizedBox(height: 16),
        _ccHomeHalfRule(fromLeft: true, verticalGap: 5),
      ],
    );
  }

  Widget _homeStatsBar() {
    final stats = <_HomeStat>[
      _HomeStat(
        value: _compactStat(_craftCount),
        label: _tx('home.stats.crafts', 'Crafts'),
        icon: Icons.theater_comedy,
        color: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary'),
        tint: RuntimeTheme.paint(context, Color(0xFF231634), 'surface'),
      ),
      _HomeStat(
        value: _compactStat(_professionalCount),
        label: _tx('home.stats.professionals', 'Professionals'),
        icon: Icons.work_outline,
        color: RuntimeTheme.paint(context, Color(0xFF3FBF6B), 'primary'),
        tint: RuntimeTheme.paint(context, Color(0xFF142C23), 'surface'),
      ),
      _HomeStat(
        value: _compactStat(_opportunityCount),
        label: _tx('home.stats.opportunities', 'Opportunities'),
        icon: Icons.business_center_outlined,
        color: RuntimeTheme.paint(context, Color(0xFFD6AE63), 'primary'),
        tint: RuntimeTheme.paint(context, Color(0xFF2C2418), 'surface'),
      ),
    ];

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: RuntimeTheme.paint(context, Color(0xFF15121E), 'surface'),
        border: Border.all(color: RuntimeTheme.paint(context, Color(0xFF2B223B), 'border')),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: RuntimeTheme.paint(context, Color(0x338B20F5), 'primary'),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0) _homeStatDivider(),
            Expanded(
              child: _homeStatItem(stats[i]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _homeStatItem(_HomeStat stat) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: stat.tint,
              shape: BoxShape.circle,
            ),
            child: Icon(stat.icon, color: stat.color, size: 29),
          ),
          SizedBox(width: 4),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    stat.value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RuntimeTheme.paint(context, Colors.white, 'text'),
                    ),
                  ),
                ),
                SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    stat.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.05,
                      color: RuntimeTheme.paint(context, Color(0xFFD0D1D5), 'text'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _homeStatDivider({bool vertical = false}) {
    return Container(
      width: 1,
      height: 30,
      margin: EdgeInsets.symmetric(horizontal: vertical ? 6 : 3),
      color: RuntimeTheme.paint(context, Color(0xFF292D35), 'border'),
    );
  }

  static const TextStyle _sectionStyle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w800,
  );

  void _openFeature(String title) {
    final openInShell = widget.onOpenFeature;
    if (openInShell != null) {
      openInShell(title);
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FeaturePage(
          title: title,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  Widget _professionalTile(Map<String, dynamic> person) {
    final name = (person['display_name'] ??
            person['full_name'] ??
            person['name'] ??
            'Cinema Professional')
        .toString();
    final craft = (person['craft_name'] ??
            person['primary_craft'] ??
            person['headline'] ??
            'Film professional')
        .toString();
    final imageUrl = (person['profile_photo_url'] ??
            person['photo_url'] ??
            person['avatar_url'] ??
            person['image_url'])
        ?.toString();
    final verified = person['is_verified'] == true ||
        person['verified'] == true ||
        person['verification_status'] == 'verified';
    final isDemo = person['is_demo'] == true ||
        person['profile_status'] == 'demo' ||
        name.toLowerCase().contains('demo');
    return InkWell(
      onTap: () => _openProfessionalProfile(person),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 132,
        decoration: BoxDecoration(
          color: const Color(0xFF111317),
          border: Border.all(color: const Color(0xFF292D35)),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  imageUrl != null && imageUrl.startsWith('http')
                      ? ccImageNetwork(
                          imageUrl,
                          fit: BoxFit.contain,
                          alignment: Alignment.topCenter,
                          errorBuilder: (_, __, ___) => _personPlaceholder(),
                          cacheWidth: 512,
                        )
                      : _personPlaceholder(),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Icon(
                      verified
                          ? Icons.verified
                          : isDemo
                              ? Icons.movie_filter
                              : Icons.help,
                      color: verified
                          ? const Color(0xFF3FBF6B)
                          : isDemo
                              ? const Color(0xFF8B20F5)
                              : const Color(0xFFD6AE63),
                      size: 17,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    craft,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _personPlaceholder() => Container(
        color: const Color(0xFF24232C),
        child: const Center(
            child: Icon(Icons.person, color: Color(0xFFB68CFF), size: 42)),
      );

  Widget _searchResultCard(Map<String, dynamic> record,
      {required bool isMovie}) {
    final title = (record['display_name'] ??
            record['title'] ??
            record['name'] ??
            'Cine Connect item')
        .toString();
    final subtitle = (record['craft_name'] ??
            record['headline'] ??
            record['genre'] ??
            (isMovie ? 'Movie' : 'Professional'))
        .toString();
    final verified = !isMovie &&
        (record['is_verified'] == true ||
            record['verified'] == true ||
            record['verification_status'] == 'verified');
    return ListTile(
      onTap: isMovie ? null : () => _openProfessionalProfile(record),
      leading: Icon(isMovie ? Icons.movie_outlined : Icons.person_outline,
          color: const Color(0xFFD6AE63)),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (verified) ...[
            const SizedBox(width: 4),
            const Icon(Icons.verified, color: Color(0xFF3FBF6B), size: 16),
          ],
        ],
      ),
      subtitle: Text(subtitle),
    );
  }

  Widget _banner(String text) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF231634),
            Color(0xFF15121E),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF3B2B4B),
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  String _featureDisplayLabel(String name) {
    const keys = <String, String>{
      'Learning Hub': 'feature.learning_hub',
      'Mentorship': 'feature.mentorship',
      'Resource Library': 'feature.resource_library',
      'Demo Film Studio': 'feature.demo_film_studio',
      'Work Opportunities': 'feature.work_opportunities',
      'Applications & Saved': 'feature.applications_saved',
      'My Growth': 'feature.my_growth',
      '24 Crafts': 'feature.24_crafts',
      'Create Cinema Buzz Post': 'feature.create_buzz_post',
      'Create Collaboration Call': 'feature.create_collaboration_call',
      'Submit Industry Showcase': 'feature.submit_industry_showcase',
      'Post Opportunity': 'feature.post_opportunity',
      'Post Classified': 'feature.post_classified',
      'Production Readiness Planner': 'feature.production_readiness_planner',
      'Media Storage': 'feature.media_server_maintenance',
      'OTT & Film Library': 'feature.ott_film_library',
      'Movie Reviews': 'feature.movie_reviews',
      '3D & Animation': 'feature.animation_3d',
      'Book Your Tickets': 'feature.book_tickets',
      'Professional Profile': 'feature.professional_profile',
      'Filmography': 'feature.filmography',
      'Projects': 'feature.projects',
      'Media': 'feature.media',
      'Awards': 'feature.awards',
      'Reviews & Feedback': 'feature.reviews_feedback',
      'Edit Profile': 'feature.edit_profile',
      'Settings': 'feature.settings',
      'Inbox': 'feature.inbox',
      'Message Requests': 'feature.message_requests',
    };
    final key = keys[name];
    return key == null ? name : _tx(key, name);
  }

  Widget _linkCardIcon(String name) {
    if (name == 'Inbox') {
      return Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0xFF283995),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.mail_outline_rounded,
          color: Colors.white,
          size: 24,
        ),
      );
    }

    if (name == 'Collaboration Requests' || name == 'Message Requests') {
      return Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0xFF1E293B),
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Icon(
                Icons.groups_rounded,
                color: Color(0xFF1D4ED8),
                size: 24,
              ),
            ),
            const Positioned(
              top: 2,
              child: Icon(
                Icons.chat_bubble_rounded,
                color: Color(0xFF00B0FF),
                size: 16,
              ),
            ),
          ],
        ),
      );
    }

    String? storageKey;
    if (name == 'Magazine') {
      storageKey = 'objects/explore_your_interests/Magazine.png';
    } else if (name == 'Learning Hub') {
      storageKey = 'objects/explore_your_interests/LearningHub.png';
    } else if (name == 'Collaborations' || name == 'Demo Film Studio') {
      storageKey = 'objects/explore_your_interests/collaborate.png';
    }

    if (storageKey != null) {
      final url = _mediaUriForKey(storageKey)?.toString() ?? '';
      if (url.isNotEmpty) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ccImageNetwork(
            url,
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Icon(
              Icons.movie_filter,
              color: Color(0xFFD6AE63),
              size: 38,
            ),
            cacheWidth: 160,
          ),
        );
      }
    }

    return const Icon(
      Icons.movie_filter,
      color: Color(0xFFD6AE63),
      size: 38,
    );
  }

  Widget _linkCard(BuildContext context, String name) {
    if (name == 'Inbox') {
      return InkWell(
        onTap: () => _openFeature('Inbox'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF15121E),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF2B223B)),
          ),
          child: Row(
            children: [
              _linkCardIcon('Inbox'),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Inbox (0)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Colors.white,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (name == 'Collaboration Requests' || name == 'Message Requests') {
      return FutureBuilder<int>(
        future: ccUnreadCollaborationCount(),
        builder: (context, snapshot) {
          final count = snapshot.data ?? 0;
          return InkWell(
            onTap: () => _openFeature('My Collaborations'),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF15121E),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF2B223B)),
              ),
              child: Row(
                children: [
                  _linkCardIcon('Collaboration Requests'),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Collaboration Requests ($count)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.white,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return InkWell(
      onTap: () => _openFeature(name),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF15121E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF2B223B),
          ),
        ),
        child: Row(
          children: [
            _linkCardIcon(name),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _featureDisplayLabel(name),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: Colors.white,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recordCard(Map<String, dynamic> record) {
    if (record.containsKey('peer_id') || record.containsKey('last_message')) {
      final peerId = (record['peer_id'] ?? record['user_id'] ?? '').toString();
      final peerName = (record['display_name'] ?? record['peer_name'] ?? 'Cinema Professional').toString();
      final peerCraft = (record['headline'] ?? record['peer_craft'] ?? 'Professional').toString();
      final lastMsg = (record['last_message'] ?? '').toString();
      final unreadCount =
          int.tryParse((record['unread_count'] ?? 0).toString()) ?? 0;
      final hasUnread = unreadCount > 0;
      final imageUrl = (record['profile_photo_url'] ?? '').toString().trim();
      final location = [record['city'], record['state'], record['country']]
          .where((value) => value != null && value.toString().trim().isNotEmpty)
          .map((value) => value.toString().trim())
          .toSet()
          .join(', ');

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: hasUnread
              ? const Color(0xFF21172D)
              : const Color(0xFF15121E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hasUnread
                ? const Color(0xFFB77BFF)
                : const Color(0xFF2B223B),
            width: hasUnread ? 1.3 : 1,
          ),
        ),
        child: ListTile(
          onTap: () async {
            await showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: const Color(0xFF100B17),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              builder: (ctx) {
                return DirectMessagingSheet(
                  targetUserId: peerId,
                  targetUserName: peerName,
                  targetCraft: peerCraft,
                );
              },
            );
            if (mounted) await _refreshInboxConversations();
          },
          leading: CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xFF282033),
            child: imageUrl.isNotEmpty
                ? ClipOval(
                    child: ccImageNetwork(
                      imageUrl,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Center(
                        child: Text(
                          peerName.isNotEmpty ? peerName[0].toUpperCase() : 'M',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  )
                : Text(
                    peerName.isNotEmpty ? peerName[0].toUpperCase() : 'M',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
          ),
          title: Text(
            peerName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(peerCraft, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFC9A5E8), fontSize: 12)),
              if (location.isNotEmpty)
                Text(location, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 11)),
              if (lastMsg.isNotEmpty)
                Text(lastMsg, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
          trailing: hasUnread
              ? Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFB77BFF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: const TextStyle(
                      color: Color(0xFF100B17),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              : const Icon(Icons.chevron_right, color: Colors.white54),
        ),
      );
    }

    final isProfessional = record.containsKey('user_id') ||
        record.containsKey('display_name') ||
        record.containsKey('primary_craft') ||
        record.containsKey('craft_name');

    if (isProfessional) {
      final name = (record['display_name'] ??
              record['full_name'] ??
              record['name'] ??
              'Cinema Professional')
          .toString();
      final craft = (record['craft_name'] ??
              record['primary_craft'] ??
              record['headline'] ??
              'Film professional')
          .toString();
      final location = (record['city_name'] ??
              [record['city'], record['state'], record['country']]
                  .where((v) => v != null && v.toString().trim().isNotEmpty)
                  .join(', '))
          .toString();
      final imageUrl = (record['profile_photo_url'] ??
              record['photo_url'] ??
              record['avatar_url'] ??
              record['image_url'])
          ?.toString();

      final List<String> creditPills = [];
      final experience = record['professional_experience_entries'] ??
          record['professional_filmography'] ??
          record['filmography'] ??
          record['credits'];
      if (experience is List && experience.isNotEmpty) {
        int films = 0;
        int ott = 0;
        int tv = 0;
        int ads = 0;
        int ytb = 0;
        for (final item in experience) {
          if (item is Map) {
            final entryType =
                '${item['entry_type'] ?? item['role_meta'] ?? item['meta'] ?? item['type'] ?? ''}'
                    .toLowerCase()
                    .trim();
            final text =
                '${item['title'] ?? ''} ${item['role_or_description'] ?? ''} ${item['production_or_organization'] ?? ''}'
                    .toLowerCase();
            if (entryType == 'web' ||
                entryType == 'ott' ||
                text.contains('ott') ||
                text.contains('web series')) {
              ott++;
            } else if (entryType == 'tv' ||
                entryType == 'serial' ||
                text.contains('tv') ||
                text.contains('serial')) {
              tv++;
            } else if (entryType == 'ad' ||
                entryType == 'commercial' ||
                RegExp(r'\bad\b').hasMatch(text) ||
                text.contains('commercial')) {
              ads++;
            } else if (entryType == 'ytb' || text.contains('YouTube')) {
              ytb++;
            } else {
              films++;
            }
          }
        }
        if (films > 0) creditPills.add('$films Films');
        if (ott > 0) creditPills.add('$ott OTT');
        if (tv > 0) creditPills.add('$tv TV');
        if (ads > 0) creditPills.add('$ads Ad');
        if (ytb > 0) creditPills.add('$ytb YouTube');
      }
      if (creditPills.isEmpty) {
        creditPills.addAll(['2 Films', '3 OTT', '1 TV', '1 Ad']);
      }

      final isVerified = record['is_verified'] == true ||
          record['verified'] == true ||
          record['verification_status'] == 'verified';
      final isDemo = record['is_demo'] == true ||
          record['profile_status'] == 'demo' ||
          name.toLowerCase().contains('demo');

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF15121E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2B223B)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openProfessionalProfile(record),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color(0xFF8B20F5), width: 1.8),
                        color: const Color(0xFF24232C),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: imageUrl != null && imageUrl.startsWith('http')
                          ? ccImageNetwork(
                              imageUrl,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.person,
                                  color: Color(0xFFB68CFF),
                                  size: 32),
                              cacheWidth: 224,
                            )
                          : const Icon(Icons.person,
                              color: Color(0xFFB68CFF), size: 32),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Icon(
                                isVerified
                                    ? Icons.verified
                                    : isDemo
                                        ? Icons.movie_filter
                                        : Icons.help,
                                color: isVerified
                                    ? const Color(0xFF3FBF6B)
                                    : isDemo
                                        ? const Color(0xFF8B20F5)
                                        : const Color(0xFFD6AE63),
                                size: 18,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            craft,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          if (location.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFC9A5E8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ...creditPills.map((credit) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF221A30),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF292D35)),
                          ),
                          child: Text(
                            credit,
                            style: const TextStyle(
                              color: Color(0xFFD6AE63),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final title = (record['display_name'] ??
            record['name'] ??
            record['title'] ??
            record['headline'] ??
            record['category_name'] ??
            'Cine Connect item')
        .toString();

    final subtitle = record.entries
        .where(
          (entry) =>
              !{
                'id',
                'user_id',
                'created_at',
                'profile_status',
                'craft_names',
                'craft_keys',
                'professional_profile_crafts',
              }.contains(entry.key) &&
              entry.value != null &&
              entry.value.toString() != title,
        )
        .take(3)
        .map(
          (entry) => '${entry.key.replaceAll('_', ' ')}: ${entry.value}',
        )
        .join(' · ');

    return Card(
      child: InkWell(
        onTap: null,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              if (subtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState(String text) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF111317),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white70),
      ),
    );
  }

  String _headline(String title) {
    const keys = <String, String>{
      'Home': 'page.home.title',
      'Discover': 'page.discover.title',
      'Create': 'page.create.title',
      'Production Ready': 'page.production_ready.title',
      'Messages': 'page.messages.title',
      'Profile': 'page.profile.title',
      'Notifications': 'common.notifications',
      '24 Crafts': 'page.crafts.title',
      'Classifieds': 'page.classifieds.title',
      'Academy': 'page.academy.title',
      'Work Opportunities': 'page.work_opportunities.title',
    };
    final key = keys[title];
    return key == null ? title : _tx(key, title);
  }

  String _subhead(String title) {
    return switch (title) {
      'Home' => _tx('home.subhead',
          'Discover professionals, learning, opportunities and the latest from Cinema Buzz.'),
      'Discover' => _tx('page.discover.description',
          'Learn. Connect. Create. Move your craft forward.'),
      'Create' => _tx('page.create.description',
          'Create and share updates, opportunities and industry calls.'),
      'Production Ready' => _tx('page.production_ready.description',
          'Production planning, media administration, film library and cinema services.'),
      '24 Crafts' => _tx('page.crafts.subhead',
          'Explore cinema crafts and discover professionals.'),
      'Classifieds' => _tx('page.classifieds.subhead',
          'Find production services, equipment and locations.'),
      'Academy' => _tx('page.academy.subhead',
          'Classroom workshops and online craft classes.'),
      'Messages' =>
        _tx('page.messages.subhead', 'Conversations and message requests.'),
      'Profile' => _tx('page.profile.subhead', 'Your professional journey.'),
      'Work Opportunities' => _tx('page.work_opportunities.subhead',
          'Project calls, auditions and collaboration opportunities.'),
      _ => _tx('page.generic.description',
          'Content is loaded from Cine Connect Supabase tables.'),
    };
  }
}
