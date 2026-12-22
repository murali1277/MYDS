import 'dart:async';
import 'dart:convert';
import 'package:cine_connect/features/media/cc_external_showreel.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'profile_membership_screen.dart';
import '../services/profile_premium_api.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:cine_connect/data/cine_repository.dart';
import 'package:cine_connect/services/fcm_push_service.dart';
import 'package:cine_connect/l10n/app_localizations.dart';
import 'package:cine_connect/l10n/localization_lookup.dart';
import 'package:cine_connect/screens/professional_profile_form_page.dart';
import 'package:cine_connect/screens/movie_player_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cine_connect/widgets/cine_connect_app_header.dart';
import 'package:cine_connect/widgets/cc_signed_image.dart';
import 'package:cine_connect/widgets/cc_profile_share_sheet.dart';
import 'package:cine_connect/widgets/cc_v4_video_poster.dart';

// CC_V4_HLS_PROFILE_V1: Always mint a record-bound playback ticket before
// initiating professional video playback. No original MP4 downgrade.
Future<Uri> _ccV4ProfileHlsTicket({
  required String ownerId,
  required String recordId,
  required String kind,
}) async {
  final uuid =
      RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$');
  if (!uuid.hasMatch(ownerId) ||
      !uuid.hasMatch(recordId) ||
      !['showreel', 'experience'].contains(kind)) {
    throw StateError('Saved professional video record is required.');
  }
  final session = Supabase.instance.client.auth.currentSession;
  if (session == null) throw StateError('Sign in to watch this video.');
  final base =
      (await cineRepo.getMediaApiBaseUrl()).replaceAll(RegExp(r'/+$'), '');
  final response = await http
      .post(
        Uri.parse('$base/v1/cc-v4/playback/ticket'),
        headers: <String, String>{
          'Authorization': 'Bearer ${session.accessToken}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(<String, String>{
          'owner_id': ownerId,
          'record_id': recordId,
          'kind': kind,
        }),
      )
      .timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) {
    throw StateError('Authorized HLS unavailable (${response.statusCode}).');
  }
  final parsed = jsonDecode(response.body);
  final path = parsed is Map ? parsed['path']?.toString() ?? '' : '';
  if (!RegExp(r'^/v1/cc-v4/playback/stream/[A-Za-z0-9_-]{32,128}/master\.m3u8$')
      .hasMatch(path)) {
    throw StateError('Unexpected authorized playback address.');
  }
  return Uri.parse('$base$path');
}

class _CinematicProfileFeature {
  const _CinematicProfileFeature(this.label, this.icon);

  final String label;
  final IconData icon;
}

class ProfessionalProfileDetailsScreen extends StatefulWidget {
  /// Optional lightweight row supplied by Discover/search results.
  final Map<String, dynamic>? profile;

  /// Current app language; forwarded to the edit flow.
  final String languageCode;
  final ValueChanged<String>? onOpenFeature;
  final VoidCallback? onSignOut;
  final bool isEmbedded;

  const ProfessionalProfileDetailsScreen({
    super.key,
    this.profile,
    this.languageCode = 'en',
    this.onOpenFeature,
    this.onSignOut,
    this.isEmbedded = false,
  });

  @override
  State<ProfessionalProfileDetailsScreen> createState() =>
      _ProfessionalProfileDetailsScreenState();
}

class _ProfessionalProfileDetailsScreenState
    extends State<ProfessionalProfileDetailsScreen> {
  static const gold = Color(0xFF8B20F5);
  static const panel = Color(0xFF15121E);
  static const card = Color(0xFF15121E);
  static const border = Color(0xFF2B223B);
  static const chip = Color(0xFF221A30);
  static const lavender = Color(0xFFC9A5E8);

  int _selectedTab = 0;
  int _selectedFeature = 0;
  final bool _following = false;
  bool? _liked;
  bool? _disliked;
  int _likesCount = 42;
  int _dislikesCount = 2;
  String? _selectedEmoji;
  Map<String, int> _emojiCounts = {};
  final List<String> _emojis = ['😐', '🔥', '❤️', '👏', '🤩', '👍'];
  int _unreadMessagesCount = 0;
  int _followersCount = 0;
  bool _isFollowing = false;

  Map<String, String> _languageNamesMap = {};
  Map<String, dynamic>? _profileData;
  final _carouselController = PageController();
  final _featureNavigationController = ScrollController();
  // Measures the naturally sized details panel so additional text expands
  // upward over the photograph instead of being clipped or scrolled.
  final GlobalKey _heroDetailsPanelKey = GlobalKey();
  double _measuredHeroDetailsHeight = 0;
  int _currentCarouselPage = 0;
  final _videoController = ScrollController();
  final _imageController = ScrollController();

  static const bool _premiumMediaUiGate =
      bool.fromEnvironment('CC_PROFILE_MEDIA_UI_GATES', defaultValue: false);
  bool _loading = true;
  String? _loadError;

  // Visual order of the 11 profile features. Keep the panel switch in sync.
  static const List<_CinematicProfileFeature> _cinematicFeatures = [
    _CinematicProfileFeature('About Me', Icons.person_outline),
    _CinematicProfileFeature('Awards', Icons.emoji_events_outlined),
    _CinematicProfileFeature('Gallery', Icons.photo_library_outlined),
    _CinematicProfileFeature('Showreel', Icons.play_circle_outline),
    _CinematicProfileFeature('Projects', Icons.movie_filter_outlined),
    _CinematicProfileFeature('Screen Persona', Icons.straighten_outlined),
    _CinematicProfileFeature(
        'Skills / Accents / Talents', Icons.auto_awesome_outlined),
    _CinematicProfileFeature('Contact', Icons.contact_phone_outlined),
    _CinematicProfileFeature('Social Media', Icons.public_outlined),
  ];

  // CC_SCREEN_PERSONA_ACTOR_ONLY_V1: presentation-only feature filtering.
  // Supabase returns the primary and additional crafts in this same join.
  bool get _hasActorCraft => _craftRows.any((row) {
        final master = _asMap(row['crafts']);
        final name = (master?['craft_name'] ?? row['craft_name'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        final key = (row['craft_key'] ?? '').toString().trim().toLowerCase();
        return name == 'actor' ||
            name == 'actors' ||
            key == 'actor' ||
            key == 'actors';
      });

  // Preserve original feature IDs so counts, headings and content stay mapped.
  List<int> get _visibleFeatureIndices => [
        for (var index = 0; index < _cinematicFeatures.length; index++)
          if (index != 5 || _hasActorCraft) index,
      ];

  int get _effectiveFeatureIndex =>
      _selectedFeature == 5 && !_hasActorCraft ? 0 : _selectedFeature;

  // Counts come exclusively from the already-loaded profile collections.
  int? _featureCount(int index) => switch (index) {
        1 => _awards.length,
        2 => _images.length,
        4 => _films.length,
        _ => null,
      };

  Map<String, dynamic> get _profile => _profileData ?? <String, dynamic>{};
  // Actor-detail fields now live directly on professional_profiles.
  Map<String, dynamic> get _actor => _profile;
  List<Map<String, dynamic>> get _craftRows =>
      _asMaps(_profile['professional_profile_crafts']);
  List<Map<String, dynamic>> get _experience =>
      _asMaps(_profile['professional_experience_entries'])
        ..sort((a, b) => _intValue(a['sort_order'] ?? a['display_order'])
            .compareTo(_intValue(b['sort_order'] ?? b['display_order'])));
  List<Map<String, dynamic>> get _portfolio =>
      _asMaps(_profile['professional_portfolio_media'])
        ..sort((a, b) => _intValue(a['sort_order'] ?? a['display_order'])
            .compareTo(_intValue(b['sort_order'] ?? b['display_order'])));

  bool get _isOwnProfile {
    if (widget.profile == null) return true;
    final currentUserId = Supabase.instance.isInitialized
        ? Supabase.instance.client.auth.currentUser?.id
        : null;
    final profileUserId = (_profile['user_id'] ??
            widget.profile?['id'] ??
            widget.profile?['user_id'] ??
            '')
        .toString();
    return currentUserId != null &&
        profileUserId.isNotEmpty &&
        profileUserId == currentUserId;
  }

  String _tx(String key, String fallback) =>
      AppLocalizations.of(context).text(key, fallback);

  static Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is List && value.isNotEmpty && value.first is Map) {
      return Map<String, dynamic>.from(value.first as Map);
    }
    return null;
  }

  static List<Map<String, dynamic>> _asMaps(dynamic value) => value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];

  static int _intValue(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;

  static List<String> _stringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return <String>[];
  }

  String _assetUrl(dynamic id) {
    final assetId = id?.toString().trim() ?? '';
    if (assetId.isEmpty) return '';
    try {
      return cineRepo.actorPortfolioPublicUrl(assetId);
    } catch (_) {
      return '';
    }
  }

  String _hlsUrl(dynamic id) {
    final assetId = id?.toString().trim() ?? '';
    if (assetId.isEmpty) return '';
    try {
      final hls = cineRepo.actorPortfolioHlsUrl(assetId);
      if (hls.isNotEmpty) return hls;
      return cineRepo.actorPortfolioPublicUrl(assetId);
    } catch (_) {
      return cineRepo.actorPortfolioPublicUrl(assetId);
    }
  }

  @override
  void initState() {
    super.initState();
    _profileData = widget.profile == null
        ? null
        : Map<String, dynamic>.from(widget.profile!);
    _loadProfile();
    _loadLanguagesMap();
  }

  Future<void> _loadLanguagesMap() async {
    try {
      final map = await cineRepo.fetchLanguageNameMap();
      if (map.isNotEmpty && mounted) {
        setState(() {
          _languageNamesMap = map;
        });
      }
    } catch (_) {}
  }

  Future<void> _ccHydrateLookPresence() async {
    final profile = _profileData;
    if (profile == null || !Supabase.instance.isInitialized) return;
    const keys = [
      'overall_look',
      'screen_looks',
      'screen_energy',
      'facial_aapearance'
    ];
    if (keys.every(profile.containsKey)) return;
    final userId =
        (profile['user_id'] ?? widget.profile?['user_id'] ?? '').toString();
    if (userId.isEmpty) return;
    try {
      // Ordinary RLS applies. Never expose other users' private profile data.
      final rows = await Supabase.instance.client
          .from('professional_profiles')
          .select('overall_look,screen_looks,screen_energy,facial_aapearance')
          .eq('user_id', userId)
          .maybeSingle();
      if (rows != null) {
        for (final key in keys) {
          if (!profile.containsKey(key)) profile[key] = rows[key];
        }
      }
    } catch (_) {
      // Existing profile UI remains available if the secondary RLS read fails.
    }
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final currentUserId = Supabase.instance.isInitialized
          ? Supabase.instance.client.auth.currentUser?.id
          : null;
      final requestedId =
          (widget.profile?['user_id'] ?? widget.profile?['id'] ?? '')
              .toString();
      final own = widget.profile == null ||
          (currentUserId != null &&
              requestedId.isNotEmpty &&
              requestedId == currentUserId);

      final Map<String, dynamic>? fresh;
      if (own) {
        fresh = await cineRepo.loadActorProfile();
        if (fresh == null) {
          final basic = await cineRepo.myProfessionalProfile();
          if (basic != null) {
            _profileData = basic;
          } else {
            _profileData = null;
          }
        } else {
          _profileData = fresh;
        }
      } else {
        // Public profiles must pass the repository's published/public filters.
        if (await cineRepo.isUserBlocked(requestedId)) {
          throw StateError('This profile is blocked.');
        }
        final loaded = await cineRepo.professionalProfileDetail(requestedId);
        if (!_premiumMediaUiGate || loaded == null) {
          _profileData = loaded;
        } else {
          // Subscription status is never displayed publicly. Hide media only,
          // not biography, awards, roles or project text. Access additionally
          // must be denied by server-side RLS and Media Server routes.
          bool allowed = false;
          try {
            allowed = await ProfilePremiumApi.publicMediaVisible(requestedId);
          } catch (_) {
            allowed = false;
          }
          if (allowed) {
            _profileData = loaded;
          } else {
            final textOnly = Map<String, dynamic>.from(loaded);
            for (final key in [
              'profile_photo_asset_id',
              'cover_photo_asset_id',
              'profile_photo_url',
              'cover_photo_url'
            ]) {
              textOnly[key] = null;
            }
            textOnly['professional_portfolio_media'] = <Map<String, dynamic>>[];
            final experiences = textOnly['professional_experience_entries'];
            if (experiences is List) {
              textOnly['professional_experience_entries'] =
                  experiences.whereType<Map>().map((e) {
                final row = Map<String, dynamic>.from(e);
                for (final key in [
                  'media_storage_key',
                  'media_asset_id',
                  'media_asset_ids',
                  'poster_url',
                  'video_url'
                ]) {
                  row[key] = null;
                }
                return row;
              }).toList();
            }
            _profileData = textOnly;
          }
        }
      }
      await _ccHydrateLookPresence();
    } catch (e) {
      _loadError = e.toString().replaceFirst('StateError: ', '');
      // Do not display an unverified lightweight search row as a full profile.
      _profileData = null;
    } finally {
      // Profile visibility must not wait for follower/message/reaction requests.
      // These independent counters update themselves when their requests finish.
      if (mounted && _profileData != null) {
        await Future.any<void>([
          _warmVisibleProfileMedia(),
          Future<void>.delayed(const Duration(milliseconds: 1700)),
        ]);
      }
      if (mounted) setState(() => _loading = false);
      unawaited(_loadFollowAndMessageStats());
    }
  }

  // Concurrently pre-cache the first visible profile images. Do not decode
  // the entire gallery at once: unbounded full-resolution decoding previously
  // caused the Android process to run out of memory.
  Future<void> _warmVisibleProfileMedia() async {
    if (!mounted) return;
    final sources = <String, int>{};
    final photo = _photoUrl;
    if (photo != null && photo.startsWith('http')) sources[photo] = 1600;
    for (final item in _images.take(8)) {
      final key =
          item['media_storage_key'] ?? item['storage_key'] ?? item['asset_id'];
      final url = _assetUrl(key);
      if (url.startsWith('http')) sources.putIfAbsent(url, () => 768);
    }
    final entries = sources.entries.toList(growable: false);
    var next = 0;
    Future<void> worker() async {
      while (mounted && next < entries.length) {
        final item = entries[next++];
        try {
          await precacheImage(
            ResizeImage.resizeIfNeeded(
                item.value,
                null,
                ccImageProvider(item.key)),
            context,
          );
        } catch (_) {
          // Existing image errorBuilder retains its normal fallback.
        }
      }
    }

    await Future.wait(List.generate(
        entries.length < 4 ? entries.length : 4, (_) => worker()));
  }

  Future<void> _loadFollowAndMessageStats() async {
    final userId = (_profile['user_id'] ??
            widget.profile?['id'] ??
            widget.profile?['user_id'] ??
            '')
        .toString();
    if (userId.isEmpty) return;

    try {
      final unread = await cineRepo.fetchUnreadMessagesCount(userId);
      final followers = await cineRepo.fetchFollowersCount(userId);
      final reactions = await cineRepo.fetchShowreelReactions(userId);
      bool following = false;
      if (!_isOwnProfile) {
        following = await cineRepo.isFollowingUser(userId);
      }
      if (mounted) {
        setState(() {
          _unreadMessagesCount = unread;
          _followersCount = followers;
          _isFollowing = following;
          _likesCount = reactions['likes'] ?? 0;
          _dislikesCount = reactions['dislikes'] ?? 0;
          final userIsLike = reactions['userIsLike'] as bool?;
          _liked = userIsLike == true;
          _disliked = userIsLike == false;
          _selectedEmoji = reactions['userEmoji']?.toString();
          if (reactions['emojiCounts'] is Map) {
            _emojiCounts =
                Map<String, int>.from(reactions['emojiCounts'] as Map);
          }
        });
      }
    } catch (_) {}
  }

  String get _imdbUrl =>
      (_actor['social_imdb'] ?? _profile['imdb_url'] ?? 'https://www.imdb.com')
          .toString()
          .trim();

  String get _wikipediaUrl => (_actor['social_wikipedia'] ??
          _profile['wikipedia_url'] ??
          'https://www.wikipedia.org')
      .toString()
      .trim();

  Future<void> _openExternalUrl(String url) async {
    var rawUrl = url.trim();
    if (rawUrl.isEmpty) return;
    if (!rawUrl.startsWith('http://') && !rawUrl.startsWith('https://')) {
      rawUrl = 'https://$rawUrl';
    }
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;

    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      debugPrint('Failed to launch URL $uri: $e');
      if (mounted) {
        CineConnectMessageBox.show(context, message: 'Unable to open this link. Please check the link and try again.', type: CineConnectMessageType.error);
      }
    }
  }

  String get _name {
    final value = (_profile['display_name'] ?? _profile['full_name'] ?? '')
        .toString()
        .trim();
    return value.isEmpty
        ? _tx('professional_profile.name_unavailable', 'Professional')
        : value;
  }

  String get _craft {
    final names = _craftRows
        .map((row) {
          final nested = _asMap(row['crafts']);
          return (nested?['craft_name'] ??
                  row['craft_name'] ??
                  row['craft_key'] ??
                  '')
              .toString();
        })
        .where((name) => name.trim().isNotEmpty)
        .toList();
    if (names.isNotEmpty) return names.join(' · ');
    final headline = (_profile['headline'] ?? '').toString().trim();
    return headline.isEmpty
        ? _tx('professional_profile.craft_unavailable', 'Film professional')
        : headline;
  }

  String get _userEmail {
    final e = (_profile['email'] ??
            _privateContact?['representation_email'] ??
            _privateContact?['email'] ??
            (_isOwnProfile
                ? (Supabase.instance.isInitialized
                    ? Supabase.instance.client.auth.currentUser?.email
                    : null)
                : null) ??
            '')
        .toString()
        .trim();
    return e;
  }

  // Casting/industry age range is stored on professional_profiles.
  // Never invent an age when the persisted value is absent.
  String get _industryAgeRange =>
      (_profile['acting_age_range'] ?? '').toString().trim();

  String get _location =>
      [_profile['city'], _profile['state'], _profile['country']]
          .where((part) => part != null && part.toString().trim().isNotEmpty)
          .map((part) => part.toString().trim())
          .join(', ');

  String get _unionCard => (_profile['union_card'] ?? '').toString().trim();

  bool get _openToCollaborate => _profile['open_to_collaborate'] == true;

  List<String> get _languagesList {
    final rawCodes = _stringList(_actor['languages_spoken']);
    if (rawCodes.isEmpty) return [];
    return rawCodes.map((code) {
      return _languageNamesMap[code] ??
          _languageNamesMap[code.toLowerCase()] ??
          code;
    }).toList();
  }

  String get _bio => (_profile['biography'] ?? '').toString().trim();

  // Build a list of usable photo candidates rather than permanently choosing
  // the first URL. The profile-photo asset can be stale even while a working
  // photo URL or portfolio record still exists.
  List<String> get _heroPhotoUrls {
    final urls = <String>[];
    void addUrl(String? url) {
      if (url == null) return;
      final trimmed = url.trim();
      final uri = Uri.tryParse(trimmed);
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) return;
      if (!urls.contains(trimmed)) urls.add(trimmed);
    }

    void addAsset(dynamic id) {
      final value = id?.toString().trim() ?? '';
      if (value.isEmpty) return;
      if (value.startsWith('https://') || value.startsWith('http://')) {
        addUrl(value);
      } else {
        addUrl(_assetUrl(value));
      }
    }

    addAsset(_profile['profile_photo_asset_id']);

    for (final media in _portfolio) {
      final type = '${media['media_type'] ?? media['media_category'] ?? ''}'
          .trim()
          .toLowerCase();
      if (type != 'profile_photo') continue;
      // asset_id is the media UUID; storage keys may be filesystem paths and
      // should only be used as a final fallback for older records.
      addAsset(media['asset_id']);
      addAsset(media['media_asset_id']);
      addAsset(media['media_storage_key']);
      addAsset(media['storage_key']);
    }

    addUrl(_profile['profile_photo_url']?.toString());
    return urls;
  }

  String? get _photoUrl => _heroPhotoUrls.isEmpty ? null : _heroPhotoUrls.first;

  // Private portfolio references are resolved through the authorized image
  // provider; ordinary HTTPS image URLs continue to use Flutter's network
  // image loader. Never forward a Supabase bearer token to a third-party host.
  Widget _heroNetworkImage(List<String> urls, int index) {
    if (index >= urls.length) return _heroPhotoFallback();
    final url = urls[index];
    return ccImageNetwork(
      url,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      errorBuilder: (context, error, stackTrace) {
        // Do not print URLs, signed query strings, or authorization tokens.
        debugPrint('CineConnect hero photo failed: candidate '
            '${index + 1}/${urls.length}, error=${error.runtimeType}');
        return _heroNetworkImage(urls, index + 1);
      },
      cacheWidth: 1600,
    );
  }

  bool get _isVerified =>
      _profile['is_verified'] == true ||
      _profile['verified'] == true ||
      _profile['verification_status'] == 'verified';

  // The Admin Dashboard owns this explicit Supabase profile flag.
  // Demo is an account classification, NOT a profile publication status.
  bool get _isDemo => _profile['is_demo'] == true;

  List<Map<String, dynamic>> get _films => _experience
      .where((e) =>
          !['award', 'education'].contains('${e['entry_type']}'.toLowerCase()))
      .toList();

  List<String> _awardValues(dynamic value) {
    if (value == null) return <String>[];
    if (value is String) {
      final text = value.trim();
      return text.isEmpty ? <String>[] : <String>[text];
    }
    if (value is List) {
      return value.expand(_awardValues).toList();
    }
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final label = map['award'] ??
          map['award_name'] ??
          map['title'] ??
          map['name'] ??
          map['recognition'];
      if (label != null && label.toString().trim().isNotEmpty) {
        return <String>[label.toString().trim()];
      }
    }
    return <String>[];
  }

  List<Map<String, dynamic>> get _awards => _experience
      .map((entry) {
        final awards = _awardValues(entry['award']);
        if (awards.isEmpty) return null;
        return <String, dynamic>{
          ...entry,
          '_award_display': awards.join(' · '),
        };
      })
      .whereType<Map<String, dynamic>>()
      .toList();

  List<Map<String, dynamic>> get _videos => _portfolio.where((m) {
        final type =
            '${m['media_type'] ?? m['media_category'] ?? ''}'.toLowerCase();
        return ['showreel', 'video', 'acting_video'].contains(type);
      }).toList();

  List<Map<String, dynamic>> get _images => _portfolio.where((m) {
        final type =
            '${m['media_type'] ?? m['media_category'] ?? ''}'.toLowerCase();
        return !['showreel', 'video', 'acting_video'].contains(type);
      }).toList();

  List<String> get _skills => <String>{
        ..._stringList(_actor['skills']),
        ..._stringList(_actor['talents']),
      }.toList();

  List<String> get _openTo => _stringList(_actor['open_to']);
  String get _availability => (_actor['availability'] ?? '').toString().trim();
  String get _training => (_actor['training_summary'] ?? '').toString().trim();
  String get _educationText {
    final entries = _experience
        .where((e) => '${e['entry_type']}'.toLowerCase() == 'education')
        .map((e) => [
              e['title'],
              e['production_or_organization'],
              e['role_or_description'],
            ]
                .where((v) => v != null && v.toString().trim().isNotEmpty)
                .map((v) => v.toString().trim())
                .join(' · '))
        .where((v) => v.isNotEmpty)
        .toList();
    if (_training.isNotEmpty) entries.add(_training);
    return entries.isEmpty
        ? _tx('professional_profile.education_empty',
            'No education details added.')
        : entries.join('\\n');
  }

  String get _instagram => (_actor['social_instagram'] ?? '').toString().trim();
  String get _youtube => (_actor['social_youtube'] ?? '').toString().trim();
  String get _website => (_actor['social_website'] ?? '').toString().trim();

  Map<String, dynamic>? get _privateContact {
    if (!_isOwnProfile) return null;
    final value = _profile['professional_private_contact'];
    return _asMap(value);
  }

  String get _profileOwnerId => (_profile['user_id'] ??
          widget.profile?['user_id'] ??
          widget.profile?['id'] ??
          '')
      .toString()
      .trim();

  Future<void> _reportProfile() async {
    final reportedUserId = _profileOwnerId;
    if (reportedUserId.isEmpty) return;
    var reason = 'harassment';
    final details = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Report profile',
              style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: reason,
                dropdownColor: panel,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Reason'),
                items: const [
                  DropdownMenuItem(
                      value: 'harassment', child: Text('Harassment or abuse')),
                  DropdownMenuItem(
                      value: 'nudity', child: Text('Nudity or sexual content')),
                  DropdownMenuItem(
                      value: 'impersonation', child: Text('Impersonation')),
                  DropdownMenuItem(
                      value: 'copyright', child: Text('Copyright concern')),
                  DropdownMenuItem(
                      value: 'other', child: Text('Other safety concern')),
                ],
                onChanged: (value) =>
                    setDialogState(() => reason = value ?? reason),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: details,
                maxLines: 3,
                maxLength: 1000,
                style: const TextStyle(color: Colors.white),
                decoration:
                    const InputDecoration(labelText: 'Details (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Send report'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || submitted != true) {
      details.dispose();
      return;
    }
    try {
      await cineRepo.reportProfessionalProfile(
        reportedUserId: reportedUserId,
        reason: reason,
        details: details.text,
      );
      if (mounted) {
        CineConnectMessageBox.show(context, message: 'Report sent to Cine Connect moderation.', type: CineConnectMessageType.success);
      }
    } catch (_) {
      if (mounted) {
        CineConnectMessageBox.show(context, message: 'Unable to send the report. Please try again.', type: CineConnectMessageType.error);
      }
    } finally {
      details.dispose();
    }
  }

  Future<void> _blockProfile() async {
    final blockedUserId = _profileOwnerId;
    if (blockedUserId.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title:
            const Text('Block profile?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'You will no longer be able to engage with this profile from Cine Connect.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Block'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await cineRepo.blockUser(blockedUserId);
      if (!mounted) return;
      CineConnectMessageBox.show(context, message: 'Profile blocked.', type: CineConnectMessageType.success);
      Navigator.of(context).maybePop();
    } catch (_) {
      if (mounted) {
        CineConnectMessageBox.show(context, message: 'Unable to block this profile. Please try again.', type: CineConnectMessageType.error);
      }
    }
  }

  @override
  void dispose() {
    _carouselController.dispose();
    _featureNavigationController.dispose();
    _videoController.dispose();
    _imageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96;
    return Scaffold(
      backgroundColor: const Color(0xFF090A0C),
      // Both embedded (Home → Profile) and pushed (Actors → Profile) routes
      // render the same approved Cine Connect masthead exactly once.
      appBar: widget.isEmbedded
          ? null
          : CineConnectAppHeader(
              onBack: canPop ? () => Navigator.of(context).pop() : null,
              onNotifications: widget.onOpenFeature == null
                  ? null
                  : () => widget.onOpenFeature!('Notifications'),
              onSignOut: () async {
                if (widget.onSignOut != null) {
                  widget.onSignOut!();
                } else {
                  await cineRepo.signOut();
                }
              },
              onReportContent: _isOwnProfile ? null : _reportProfile,
              onBlockUser: _isOwnProfile ? null : _blockProfile,
            ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.person_off_outlined,
                              color: gold, size: 42),
                          const SizedBox(height: 12),
                          Text(_loadError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70)),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _loadProfile,
                            icon: const Icon(Icons.refresh),
                            label: Text(_tx('common.retry', 'Retry')),
                          ),
                        ],
                      ),
                    ),
                  )
                : _cinematicProfilePage(bottomPadding),
      ),
    );
  }

  // V4.0 is intentionally a presentation shell.  It keeps the existing
  // repository data, media viewers, player, follow state, edit route and
  // privacy rules in this State object instead of introducing another profile
  // implementation.
  Widget _cinematicProfilePage(double bottomPadding) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.7),
            radius: 1.45,
            colors: [Color(0xFF2B1734), Color(0xFF141018), Color(0xFF09070D)],
            stops: [0, .43, 1],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              // The embedded and standalone routes now calculate geometry from
              // the SAME available body height after the shared AppBar/SafeArea.
              builder: (context, viewport) => ListView(
                padding: EdgeInsets.fromLTRB(12, 12, 12, bottomPadding),
                children: [
                  _cinematicHero(viewportHeight: viewport.maxHeight),
                  if (_isOwnProfile) ...[
                    const SizedBox(height: 14),
                    _profileMembershipEntry(),
                  ],
                  const SizedBox(height: 14),
                  _cinematicFeatureNavigation(),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onHorizontalDragEnd: _changeFeatureFromSwipe,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: KeyedSubtree(
                        key: ValueKey<int>(_effectiveFeatureIndex),
                        child: _cinematicFeaturePanel(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _cinematicBottomActions(),
                  if (_isOwnProfile) ...[
                    const SizedBox(height: 10),
                    _editProfileButton(),
                  ],
                ],
              ),
            ),
          ),
        ),
      );

  // Only the profile hero geometry changes here. The source profile fields,
  // actions and navigation feature selection are deliberately left intact.
  Widget _cinematicHero({required double viewportHeight}) {
    final heroPhotoUrls = _heroPhotoUrls;
    if (heroPhotoUrls.isEmpty) {
      debugPrint(
          'CineConnect hero photo: no usable photo URL in loaded profile');
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const photoTopInset = 6.0;
        const photoSideInset = 6.0;
        const photoUnderPanelOverlap = 26.0;

        // Image 1 is the master layout. Reserve room for the first four feature
        // icons, pagination dots and the next section's upward curve, using the
        // ACTUAL body viewport rather than assumptions about route chrome.
        // More details expand upward; their bottom edge remains fixed.
        const topPagePadding = 12.0;
        const belowHeroGap = 14.0;
        const featureNavigationAndDots = 122.0;
        const nextPanelGapAndCurvePeek = 42.0;
        const viewportHeroMax = 700.0;
        final viewportHeroBudget = viewportHeight -
            topPagePadding -
            belowHeroGap -
            featureNavigationAndDots -
            nextPanelGapAndCurvePeek;

        // The photo yields height before the details can ever be cropped.
        // Exceptionally long content may require scrolling the OUTER page;
        // the details themselves never have an inner scroll view.
        final minHeroForDetails = _measuredHeroDetailsHeight + 12.0;
        final heroHeight = (viewportHeroBudget.clamp(280.0, viewportHeroMax) >
                    minHeroForDetails
                ? viewportHeroBudget.clamp(280.0, viewportHeroMax).toDouble()
                : minHeroForDetails) +
            40;
        final photoHeight = (heroHeight - _measuredHeroDetailsHeight)
            .clamp(photoTopInset + 1.0, heroHeight)
            .toDouble();

        // The Positioned panel below has an intrinsic height. Measure it after
        // Flutter lays it out; changes in language, length, width or font scale
        // update only the hero's photo-to-panel allocation.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final panelContext = _heroDetailsPanelKey.currentContext;
          final panelHeight = panelContext?.size?.height;
          if (panelHeight != null &&
              (panelHeight - _measuredHeroDetailsHeight).abs() > 1.0) {
            setState(() => _measuredHeroDetailsHeight = panelHeight);
          }
        });

        return SizedBox(
          height: heroHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    border:
                        Border.all(color: const Color(0xFF74338B), width: 1.2),
                    gradient: const RadialGradient(
                      center: Alignment(-.55, -.6),
                      radius: 1.2,
                      colors: [
                        Color(0xFF4A244F),
                        Color(0xFF1B1022),
                        Color(0xFF09070D)
                      ],
                    ),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x553E1552),
                          blurRadius: 28,
                          spreadRadius: 2),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: photoTopInset,
                left: photoSideInset,
                right: photoSideInset,
                height: photoHeight - photoTopInset + photoUnderPanelOverlap,
                child: ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(26)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (heroPhotoUrls.isNotEmpty)
                        _heroNetworkImage(heroPhotoUrls, 0)
                      else
                        _heroPhotoFallback(),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xAA09070D)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Bottom-anchored, CONTENT-SIZED curve: extra fields push its
              // upper arc over the photograph; the bottom border never moves.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  key: _heroDetailsPanelKey,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.elliptical(310, 88),
                      bottom: Radius.circular(32),
                    ),
                    border: Border.all(
                        color: const Color(0xFFC76BFF).withOpacity(.78)),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xF52B1734), Color(0xFA120D18)],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isVerified)
                        _verifiedPill()
                      else if (_isDemo)
                        _demoPill()
                      else
                        _unverifiedPill(),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              _name,
                              softWrap: true,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                letterSpacing: .35,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            _isVerified
                                ? Icons.verified
                                : _isDemo
                                    ? Icons.movie_filter
                                    : Icons.help,
                            color: _isVerified
                                ? const Color(0xFF00D878)
                                : _isDemo
                                    ? const Color(0xFF8B20F5)
                                    : const Color(0xFFD6AE63),
                            size: 21,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _craft,
                        softWrap: true,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFC8BDCD),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_industryAgeRange.isNotEmpty) ...[
                        _heroMetadata(Icons.groups_outlined,
                            'Industry Age in Years: $_industryAgeRange'),
                        const SizedBox(height: 5),
                      ],
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 3,
                        children: [
                          if (_location.isNotEmpty)
                            _heroMetadata(
                                Icons.location_on_outlined, _location),
                          if (_languagesList.isNotEmpty)
                            _heroMetadata(Icons.language_outlined,
                                _languagesList.join(' · ')),
                          if (_formattedDob.isNotEmpty)
                            _heroMetadata(Icons.calendar_month_outlined,
                                'DOB: $_formattedDob'),
                        ],
                      ),
                      const SizedBox(height: 5),
                      _heroMetadata(
                        Icons.badge_outlined,
                        'Union Card No: ${_unionCard.isEmpty ? 'Not available' : _unionCard}',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _heroPhotoFallback() => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF3D2448), Color(0xFF130F1A)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
            child: Icon(Icons.person_outline, size: 94, color: Colors.white38)),
      );

  Widget _verifiedPill() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xE6100C14),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF74338B), width: 1.0),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: Color(0xFF00D878), size: 15),
            SizedBox(width: 4),
            Text(
              'Verified',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      );

  Widget _demoPill() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xE6100C14),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF8B20F5), width: 1.0),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.movie_filter, color: Color(0xFF8B20F5), size: 15),
            SizedBox(width: 4),
            Text(
              'Demo User',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      );

  Widget _unverifiedPill() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xE6100C14),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFD6AE63), width: 1.0),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.help, color: Color(0xFFD6AE63), size: 15),
            SizedBox(width: 4),
            Text(
              'Unverified',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      );

  Widget _heroMetadata(IconData icon, String value) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFFC76BFF)),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 270),
            child: Text(
              value,
              softWrap: true,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFC8BDCD),
                fontSize: 12,
                height: 1.1,
              ),
            ),
          ),
        ],
      );

  Widget _cinematicFeatureNavigation() => Column(
        children: [
          SizedBox(
            height: 90,
            child: ListView.separated(
              controller: _featureNavigationController,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              itemCount: _visibleFeatureIndices.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) =>
                  _featureNavigationItem(_visibleFeatureIndices[index]),
            ),
          ),
          const SizedBox(height: 7),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_visibleFeatureIndices.length, (index) {
              final active =
                  _visibleFeatureIndices[index] == _effectiveFeatureIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: active ? 18 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: active
                      ? const Color(0xFFC76BFF)
                      : const Color(0xFF8A7891),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: active
                      ? const [
                          BoxShadow(color: Color(0x88C76BFF), blurRadius: 7)
                        ]
                      : null,
                ),
              );
            }),
          ),
        ],
      );

  Widget _featureNavigationItem(int index) {
    final feature = _cinematicFeatures[index];
    final active = index == _effectiveFeatureIndex;
    return SizedBox(
      width: 76,
      child: InkWell(
        onTap: () => _selectFeature(index),
        borderRadius: BorderRadius.circular(42),
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 59,
              height: 59,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF211128),
                border: Border.all(
                    color: active
                        ? const Color(0xFFC76BFF)
                        : const Color(0xFF74338B),
                    width: active ? 2 : 1.2),
                boxShadow: active
                    ? const [
                        BoxShadow(
                            color: Color(0x99A020F0),
                            blurRadius: 16,
                            spreadRadius: 1)
                      ]
                    : null,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Icon(feature.icon,
                      color: active ? Colors.white : const Color(0xFFD9D1DE),
                      size: 28),
                  if (_featureCount(index) != null)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 20),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2B1734),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFC76BFF)),
                        ),
                        child: Text('${_featureCount(index)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              index == 6 && !_hasActorCraft
                  ? 'Skills / Talents'
                  : feature.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: active
                      ? const Color(0xFFC76BFF)
                      : const Color(0xFFC8BDCD),
                  fontSize: 11,
                  height: 1.05,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  void _selectFeature(int index) {
    final visible = _visibleFeatureIndices;
    if (!visible.contains(index)) return;
    setState(() => _selectedFeature = index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_featureNavigationController.hasClients) return;
      final visiblePosition = _visibleFeatureIndices.indexOf(index);
      if (visiblePosition < 0) return;
      final target = (visiblePosition * 86.0 - 110)
          .clamp(0.0, _featureNavigationController.position.maxScrollExtent);
      _featureNavigationController.animateTo(target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic);
    });
  }

  void _changeFeatureFromSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 170) return;
    final visible = _visibleFeatureIndices;
    final current = visible.indexOf(_effectiveFeatureIndex);
    if (current < 0) return;
    final target = (current + (velocity < 0 ? 1 : -1))
        .clamp(0, visible.length - 1)
        .toInt();
    _selectFeature(visible[target]);
  }

  Widget _cinematicFeaturePanel() {
    final feature = _cinematicFeatures[_effectiveFeatureIndex];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 19, 16, 17),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(
            top: Radius.elliptical(300, 38), bottom: Radius.circular(30)),
        border: Border.all(color: const Color(0xFF74338B), width: 1.2),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xF72B1734), Color(0xF2120D18)],
        ),
        boxShadow: const [BoxShadow(color: Color(0x443E1552), blurRadius: 18)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(feature.icon, color: const Color(0xFFC76BFF), size: 27),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(_featureHeading,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900))),
              if (_effectiveFeatureIndex == 0 && !_hasActorCraft) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF281530),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF78418F)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Gender',
                            style: TextStyle(
                                color: Color(0xFFC8BDCD), fontSize: 10)),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                                _genderIcon(
                                    _readProfileValue('gender_identity')),
                                size: 18,
                                color: const Color(0xFFC76BFF)),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(_readProfileValue('gender_identity'),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          _selectedFeatureContent(),
        ],
      ),
    );
  }

  String get _featureHeading => switch (_effectiveFeatureIndex) {
        0 => 'About Me',
        1 => 'Awards & Recognitions (${_awards.length})',
        2 => 'Gallery (${_images.length})',
        3 => 'Showreel',
        4 => 'Projects (${_films.length})',
        5 => 'Screen Persona',
        6 => _hasActorCraft ? 'Skills, Accents & Talents' : 'Skills & Talents',
        7 => 'Contact',
        _ => 'Social Media & Online Presence',
      };

  Widget _selectedFeatureContent() => switch (_effectiveFeatureIndex) {
        0 => _cinematicAboutMe(),
        1 => _cinematicAwards(),
        2 => _cinematicGallery(),
        3 => Column(children: [
            _showreel(),
            const SizedBox(height: 8),
            _showreelReactionToolbar(),
          ]),
        4 => _cinematicProjects(),
        5 => _cinematicPhysicalAttributes(),
        6 => _cinematicSkillsAndTalents(),
        7 => _cinematicCombinedContact(),
        _ => _cinematicSocialMedia(),
      };

  // professional_profiles.biography is already populated by the profile loader.
  Widget _cinematicAboutMe() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(17),
        decoration: _innerCardDecoration(),
        child: Text(
          _bio.isEmpty
              ? _tx(
                  'professional_profile.about_empty', 'No biography added yet.')
              : _bio,
          style: const TextStyle(
            color: Color(0xFFE9DFEF),
            fontSize: 14,
            height: 1.55,
          ),
        ),
      );

  Widget _cinematicAwards() {
    if (_awards.isEmpty)
      return _emptyFeature('No awards or recognitions have been added.');
    return Column(
      children: _awards.map((award) {
        final organization = (award['production_or_organization'] ??
                award['role_or_description'] ??
                '')
            .toString()
            .trim();
        final year = (award['release_year'] ?? '').toString().trim();
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: _innerCardDecoration(),
          child: Row(
            children: [
              const Icon(Icons.workspace_premium_outlined,
                  color: Color(0xFFFFCC4D), size: 35),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((award['_award_display'] ?? 'Award').toString(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                    if (organization.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(organization,
                          style: const TextStyle(
                              color: Color(0xFFC8BDCD), fontSize: 12.5)),
                    ],
                  ],
                ),
              ),
              if (year.isNotEmpty) _valueChip(year),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _cinematicGallery() {
    if (_images.isEmpty)
      return _emptyFeature('No gallery images have been added.');
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _images.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: .82,
      ),
      itemBuilder: (context, index) =>
          _cinematicGalleryTile(_images[index], index),
    );
  }

  Widget _cinematicGalleryTile(Map<String, dynamic> media, int index) {
    final storageKey =
        media['media_storage_key'] ?? media['storage_key'] ?? media['asset_id'];
    final url = _assetUrl(storageKey);
    return InkWell(
      onTap: url.isEmpty
          ? null
          : () => _openMedia(items: _images, index: index, isVideo: false),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFC76BFF).withOpacity(.7)),
          color: const Color(0xFF211128),
        ),
        clipBehavior: Clip.antiAlias,
        child: url.isEmpty
            ? const Center(
                child: Icon(Icons.image_not_supported_outlined,
                    color: Color(0xFFC8BDCD)))
            : LayoutBuilder(
                builder: (context, constraints) => ccImageNetwork(
                  url,
                  // Do not crop real portfolio photographs merely to fill a
                  // uniform card. The dark card remains as the letterbox.
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  cacheWidth: ((constraints.maxWidth *
                              MediaQuery.devicePixelRatioOf(context))
                          .round())
                      .clamp(1, 768)
                      .toInt(),
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(Icons.broken_image_outlined,
                        color: Color(0xFFC8BDCD)),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _cinematicSocialMedia() {
    final links = <({String label, IconData icon, String value})>[
      (
        label: 'Wikipedia',
        icon: Icons.menu_book_rounded,
        value:
            _wikipediaUrl == 'https://www.wikipedia.org' ? '' : _wikipediaUrl,
      ),
      (
        label: 'IMDb',
        icon: Icons.star_rounded,
        value: _imdbUrl == 'https://www.imdb.com' ? '' : _imdbUrl,
      ),
      (label: 'Instagram', icon: Icons.photo_camera_rounded, value: _instagram),
      (label: 'YouTube', icon: Icons.play_circle_fill_rounded, value: _youtube),
      (label: 'X', icon: Icons.close_rounded, value: _website),
    ];
    return Column(
      children: links
          .map((link) => Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _cinematicLinkCard(link.label, link.icon, link.value),
              ))
          .toList(),
    );
  }

  Widget _brandLogoWidget(String label, IconData fallbackIcon) {
    switch (label) {
      case 'Wikipedia':
        return Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF2A2038),
            border: Border.all(color: Colors.white30, width: 1),
          ),
          child: const Text(
            'W',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 18,
              fontFamily: 'serif',
            ),
          ),
        );
      case 'IMDb':
        return Container(
          width: 34,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFF5C518),
            borderRadius: BorderRadius.circular(5),
          ),
          child: const Text(
            'IMDb',
            style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w900,
              fontSize: 10.5,
              letterSpacing: -0.5,
            ),
          ),
        );
      case 'Instagram':
        return Container(
          width: 32,
          height: 32,
          padding: const EdgeInsets.all(4.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8.5),
            gradient: const LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [
                Color(0xFFFFDC80),
                Color(0xFFF77737),
                Color(0xFFF15BB5),
                Color(0xFF833AB4),
                Color(0xFF405DE6),
              ],
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6.5),
              border: Border.all(color: Colors.white, width: 2.0),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 8.5,
                  height: 8.5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.8),
                  ),
                ),
                Positioned(
                  top: 2.0,
                  right: 2.0,
                  child: Container(
                    width: 2.5,
                    height: 2.5,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      case 'YouTube':
        return Container(
          width: 34,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFFF0000),
            borderRadius: BorderRadius.circular(7),
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            color: Colors.white,
            size: 20,
          ),
        );
      case 'X':
        return Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(7.5),
            border: Border.all(color: Colors.white30, width: 1),
          ),
          child: const Text(
            '𝕏',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
        );
      default:
        return Icon(
          fallbackIcon,
          color: const Color(0xFFC76BFF),
          size: 20,
        );
    }
  }

  Widget _cinematicLinkCard(String label, IconData icon, String url) {
    final configured = url.trim().isNotEmpty;
    return InkWell(
      onTap: configured ? () => _openSocialUrl(url) : null,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: _innerCardDecoration(),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                  color: Color(0xFF211128), shape: BoxShape.circle),
              child: Opacity(
                opacity: configured ? 1.0 : 0.45,
                child: _brandLogoWidget(label, icon),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(configured ? url : 'Not provided',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: configured
                              ? const Color(0xFFC8BDCD)
                              : const Color(0xFFD9D1DE),
                          fontSize: 12)),
                ],
              ),
            ),
            Icon(configured ? Icons.open_in_new : Icons.remove_circle_outline,
                color: configured ? Colors.white : const Color(0xFFD9D1DE),
                size: 20),
          ],
        ),
      ),
    );
  }

  Widget _cinematicProjects() {
    if (_films.isEmpty)
      return _emptyFeature(
          'No project or filmography entries have been added.');
    return Column(
        children: _films
            .map((film) => _filmRow(film, awardOverride: false))
            .toList());
  }

  Widget _cinematicPhysicalAttributes() {
    final heightValue = _actor['height_cm'];
    final height = heightValue == null || '$heightValue'.trim().isEmpty
        ? 'Not specified'
        : '${double.tryParse('$heightValue')?.toStringAsFixed(1) ?? heightValue} cm';
    final values = <({String label, String value, IconData icon})>[
      (
        label: 'Gender',
        value: _readProfileValue('gender_identity'),
        icon: _genderIcon(_readProfileValue('gender_identity'))
      ),
      (label: 'Height', value: height, icon: Icons.height_outlined),
      (
        label: 'Eye Colour',
        value: _readProfileValue('eye_color'),
        icon: Icons.remove_red_eye_outlined
      ),
      (
        label: 'Hair Colour',
        value: _readProfileValue('hair_color'),
        icon: Icons.face_outlined
      ),
      (
        label: 'Body Type',
        value: _readProfileValue('body_type'),
        icon: Icons.fitness_center_outlined
      ),
      // (
      // label: 'Industry Age',
      // value: _readProfileValue('acting_age_range'),
      // icon: Icons.groups_outlined
      // ),
    ];
    return Column(
      children: [
        GridView.count(
          shrinkWrap: true,
          crossAxisCount: 2,
          crossAxisSpacing: 9,
          mainAxisSpacing: 9,
          childAspectRatio: 2.65,
          physics: const NeverScrollableScrollPhysics(),
          children: values
              .map((item) =>
                  _cinematicAttributeTile(item.label, item.value, item.icon))
              .toList(),
        ),
        const SizedBox(height: 12),
        _ccLookPresenceCard(),
      ],
    );
  }

  // CC_SCREEN_PERSONA_HORIZONTAL_COMPACT_V1: compact left-icon tiles, no data changes.
  Widget _cinematicAttributeTile(String label, String value, IconData icon) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: _innerCardDecoration(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFFC76BFF), size: 20),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Color(0xFFC8BDCD), fontSize: 10.5)),
                  const SizedBox(height: 3),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      );

  // CC_SCREEN_PERSONA_COMPACT_LOOKS_V1: use saved professional_profiles JSONB fields.
  // The original card was a hardcoded 'Not specified' placeholder.
  List<String> _ccLookValues(dynamic raw) {
    dynamic value = raw;
    if (value is String) {
      final text = value.trim();
      if (text.startsWith('[')) {
        try {
          value = jsonDecode(text);
        } catch (_) {
          value = text;
        }
      }
    }
    final values = value is List
        ? value.map((v) => v.toString()).toList()
        : value == null
            ? <String>[]
            : value.toString().split(',');
    return values
        .map((v) => v.trim().replaceAll(RegExp(r'^"+|"+$'), ''))
        .where((v) => v.isNotEmpty && v.toLowerCase() != 'null')
        .map((v) => v
            .replaceAll('_', ' ')
            .split(' ')
            .map((word) => word.isEmpty
                ? word
                : '${word[0].toUpperCase()}${word.substring(1)}')
            .join(' '))
        .toList();
  }

  Widget _ccLookPresenceValueChips(List<String> values) {
    final displayed = values.isEmpty ? <String>['Not specified'] : values;
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final value in displayed)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF341C47),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF9148B5)),
                ),
                child: Text(
                  value,
                  softWrap: true,
                  style: const TextStyle(
                    color: Color(0xFFF4E6FC),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // CC_LOOK_PRESENCE_CHIPS_V2: same compact tile language as Screen Persona,
  // but render multi-select JSONB values as wrapped chips instead of one long line.
  Widget _ccLookPresenceCard() {
    final items = <({String label, String field, IconData icon})>[
      (
        label: 'Overall Look',
        field: 'overall_look',
        icon: Icons.style_outlined
      ),
      (
        label: 'Screen Persona',
        field: 'screen_looks',
        icon: Icons.theater_comedy_outlined
      ),
      (
        label: 'Screen Energy',
        field: 'screen_energy',
        icon: Icons.bolt_outlined
      ),
      (
        label: 'Facial Appearance',
        field: 'facial_aapearance',
        icon: Icons.face_outlined
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(children: [
          Icon(Icons.visibility_outlined, color: Color(0xFFC76BFF), size: 21),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'Look & Screen Presence',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, constraints) {
          const gap = 9.0;
          // One full-width category per row; chips wrap left-to-right.
          final tileWidth = constraints.maxWidth;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final item in items)
                SizedBox(
                  width: tileWidth,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 74),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                    decoration: _innerCardDecoration(),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Icon(item.icon,
                              color: const Color(0xFFC76BFF), size: 19),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.label,
                                maxLines: 2,
                                style: const TextStyle(
                                  color: Color(0xFFC8BDCD),
                                  fontSize: 10.5,
                                ),
                              ),
                              const SizedBox(height: 7),
                              _ccLookPresenceValueChips(
                                _ccLookValues(_actor[item.field]),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }

  String _readProfileValue(String key) {
    final value = _actor[key]?.toString().trim() ?? '';
    return value.isEmpty ? 'Not specified' : value;
  }

  // CC_SKILLS_TALENTS_NON_ACTOR_V1: read-only craft-aware presentation.
  // Hide Accents (including its separator) for non-Actors; no data is changed.
  Widget _cinematicSkillsAndTalents() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_hasActorCraft) ...[
          _cinematicChipGroup('Accent', Icons.record_voice_over_outlined,
              _stringList(_actor['accents']), const Color(0xFFC76BFF)),
          const SizedBox(height: 15),
          _ccSkillsFilmstripDivider(),
        ],
        _cinematicChipGroup('Skills', Icons.theater_comedy_outlined,
            _stringList(_actor['skills']), const Color(0xFFB787FF)),
        const SizedBox(height: 15),
        _ccSkillsFilmstripDivider(),
        _cinematicChipGroup('Talents', Icons.auto_awesome_outlined,
            _stringList(_actor['talents']), const Color(0xFFB787FF)),
      ],
    );
  }

  // CC_SKILLS_FILMSTRIP_DIVIDER_V1: decorative film-strip seam between groups.
  Widget _ccSkillsFilmstripDivider() {
    Widget perforations() => Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(
            4,
            (_) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.5),
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF9859B7)),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          perforations(),
          const SizedBox(width: 7),
          const Expanded(
              child:
                  Divider(height: 1, thickness: 1, color: Color(0xFF74418C))),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Icon(Icons.movie_creation_outlined,
                size: 14, color: Color(0xFFB97ADB)),
          ),
          const Expanded(
              child:
                  Divider(height: 1, thickness: 1, color: Color(0xFF74418C))),
          const SizedBox(width: 7),
          perforations(),
        ],
      ),
    );
  }

  Widget _cinematicChipGroup(
          String title, IconData icon, List<String> values, Color accent) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 21, color: accent),
            const SizedBox(width: 7),
            Text(title,
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900))
          ]),
          const SizedBox(height: 9),
          if (values.isEmpty)
            _unconfiguredChip()
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: values
                  .map((value) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                            color: const Color(0xFF211128),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: accent.withOpacity(.86))),
                        child: Text(value,
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                      ))
                  .toList(),
            ),
        ],
      );

  // CC_CONTACT_MERGED_WORK_AVAIL_V1
  // Display composition only: retains the existing work, availability and
  // private-contact readers, including their owner/visitor visibility policy.
  Widget _cinematicCombinedContact() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cinematicWork(),
          const SizedBox(height: 17),
          _ccContactFilmSeparator(),
          const SizedBox(height: 17),
          const Row(children: [
            Icon(Icons.event_available_outlined,
                color: Color(0xFFC76BFF), size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text('Availability & Collaboration',
                  style: TextStyle(
                      color: Color(0xFFE9C4FF),
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 10),
          _cinematicAvailabilityCollaboration(),
          const SizedBox(height: 17),
          _ccContactFilmSeparator(),
          const SizedBox(height: 17),
          const Row(children: [
            Icon(Icons.contact_phone_outlined,
                color: Color(0xFFC76BFF), size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text('Professional Contact',
                  style: TextStyle(
                      color: Color(0xFFE9C4FF),
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 10),
          _cinematicRepresentation(),
        ],
      );

  // Restrained film-strip separator between sections of the Contact ribbon.
  Widget _ccContactFilmSeparator() => Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF9859B7)),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Container(height: 1, color: const Color(0xFF74418C)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.movie_filter_outlined,
                color: Color(0xFFB97ADB), size: 16),
          ),
          Expanded(
            child: Container(height: 1, color: const Color(0xFF74418C)),
          ),
          for (var i = 0; i < 3; i++) ...[
            const SizedBox(width: 4),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF9859B7)),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ],
      );

  Widget _cinematicWork() {
    final work = _openTo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Areas of Work',
            style: TextStyle(
                color: Color(0xFFC76BFF),
                fontSize: 17,
                fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        if (work.isEmpty)
          _emptyFeature('Not specified')
        else
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children:
                work.map((item) => _valueChip(item, expanded: true)).toList(),
          ),
      ],
    );
  }

  Widget _cinematicRepresentation() {
    // professional_private_contact is deliberately present only for the owner;
    // visitors receive the same privacy-safe unconfigured state as before.
    final name =
        (_privateContact?['representation_name'] ?? '').toString().trim();
    final email =
        (_privateContact?['representation_email'] ?? '').toString().trim();
    final phone =
        (_privateContact?['representation_phone'] ?? '').toString().trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: _innerCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _representationLine(Icons.badge_outlined, 'Representative', name),
          const SizedBox(height: 12),
          _representationLine(
              Icons.email_outlined, 'Professional contact', email),
          const SizedBox(height: 12),
          _representationLine(Icons.phone_outlined, 'Phone', phone),
        ],
      ),
    );
  }

  Widget _representationLine(IconData icon, String label, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFFC76BFF), size: 21),
          const SizedBox(width: 9),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(label,
                    style: const TextStyle(
                        color: Color(0xFFC8BDCD), fontSize: 12)),
                const SizedBox(height: 2),
                Text(value.isEmpty ? 'Not configured' : value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
              ])),
        ],
      );

  // Combined navigation symbol: availability calendar + collaboration handshake.
  // Uses stock Material icons; no new image assets or font files are required.
  Widget _availabilityCollaborationIcon({
    required double size,
    required Color color,
  }) =>
      SizedBox(
        width: size + 3,
        height: size + 3,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: Icon(Icons.event_available_outlined,
                  color: color, size: size * .79),
            ),
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(
                  color: Color(0xFF211128),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.handshake_outlined,
                    color: color, size: size * .54),
              ),
            ),
          ],
        ),
      );

  Widget _cinematicAvailabilityCollaboration() {
    final availability =
        _availability.isEmpty ? 'Not specified' : _availability;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _innerCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _availabilityCollaborationDetail(
            Icons.event_available_outlined,
            'Availability',
            availability,
          ),
          const SizedBox(height: 14),
          Divider(color: const Color(0xFF74338B).withOpacity(.45), height: 1),
          const SizedBox(height: 14),
          _availabilityCollaborationDetail(
            Icons.handshake_outlined,
            'Open for Collaboration',
            _openToCollaborate ? 'Yes' : 'No',
          ),
        ],
      ),
    );
  }

  // Compact status row: icon + label + value on a single line.
  // The value can wrap below the label on narrow screens instead of overflowing.
  Widget _availabilityCollaborationDetail(
          IconData icon, String label, String value) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: const Color(0xFFC76BFF), size: 21),
          const SizedBox(width: 9),
          Flexible(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: Color(0xFFC8BDCD),
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
                _valueChip(value),
              ],
            ),
          ),
        ],
      );

  Widget _cinematicStatusCard(
          {required IconData icon, required String value}) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: _innerCardDecoration(),
        child: Row(
          children: [
            Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: Color(0xFF211128)),
                child: Icon(icon, color: const Color(0xFFC76BFF), size: 27)),
            const SizedBox(width: 13),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  // The parent feature panel already displays the heading.
                  _valueChip(value),
                ])),
          ],
        ),
      );

  Widget _emptyFeature(String message) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 26),
        decoration: _innerCardDecoration(),
        child: Text(message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFC8BDCD), fontSize: 13)),
      );

  BoxDecoration _innerCardDecoration() => BoxDecoration(
        color: const Color(0xCC211128),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF74338B).withOpacity(.85)),
      );

  Widget _unconfiguredChip() => _valueChip('Not specified');

  Widget _valueChip(String value, {bool expanded = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF211128),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFC76BFF).withOpacity(.8)),
        ),
        child: Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12.5)),
      );

  void _showFollowersSegregatedDialog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF100B17),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SegregatedFollowersSheet(
          ownerId: _profileOwnerId,
          onOpenProfile: (profile) {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ProfessionalProfileDetailsScreen(
                  profile: profile,
                  languageCode: widget.languageCode,
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openDirectMessagingDialog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF100B17),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DirectMessagingSheet(
          targetUserId: _profileOwnerId,
          targetUserName: _name,
          targetCraft: _craft,
          targetLocation: _location,
          targetPhotoUrl: _photoUrl,
        );
      },
    );
  }

  void _openMessages() {
    if (_isOwnProfile) {
      if (widget.onOpenFeature != null) widget.onOpenFeature!('Messages');
    } else {
      _openDirectMessagingDialog();
    }
  }

  Widget _cinematicBottomActions() => Row(
        children: [
          if (!_isOwnProfile) ...[
            Expanded(
              child: _bottomAction(
                  'Message', Icons.chat_bubble_outline, _openMessages),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
              child: _bottomAction(
                  _isOwnProfile
                      ? 'Followers'
                      : (_isFollowing ? 'Following' : 'Follow'),
                  _isOwnProfile
                      ? Icons.people_outline
                      : (_isFollowing ? Icons.check : Icons.person_add_alt_1),
                  _isOwnProfile ? _showFollowersSegregatedDialog : _toggleFollow,
                  subtitle: _isOwnProfile ? '$_followersCount' : null)),
          const SizedBox(width: 8),
          Expanded(
              child:
                  _bottomAction('Share', Icons.share_outlined, _shareProfile)),
        ],
      );

  Widget _bottomAction(String label, IconData icon, VoidCallback onTap, {String? subtitle}) =>
      Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(25),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(25),
          child: Container(
            height: subtitle != null ? 52 : 49,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xCC211128),
              borderRadius: BorderRadius.circular(25),
              border:
                  Border.all(color: const Color(0xFFC76BFF).withOpacity(.9)),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 5),
              Flexible(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFD6AE63),
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ]),
          ),
        ),
      );

  Future<void> _toggleFollow() async {
    final targetId = (_profile['user_id'] ??
            widget.profile?['id'] ??
            widget.profile?['user_id'] ??
            '')
        .toString();
    if (targetId.isEmpty) return;
    try {
      final newStatus = await cineRepo.toggleFollowUser(targetId);
      if (!mounted) return;
      setState(() {
        _isFollowing = newStatus;
        _followersCount = newStatus
            ? _followersCount + 1
            : (_followersCount > 0 ? _followersCount - 1 : 0);
      });
    } catch (error) {
      if (mounted)
        CineConnectMessageBox.show(context, message: 'Unable to update follow status. Please try again.', type: CineConnectMessageType.error);
    }
  }

  Future<void> _shareProfile() async {
    final profileId = _profileOwnerId;
    if (profileId.isEmpty) {
      if (mounted) {
        CineConnectMessageBox.show(
          context,
          message: 'This profile cannot be shared right now.',
          type: CineConnectMessageType.error,
        );
      }
      return;
    }

    await CcProfileShareSheet.show(
      context,
      profileId: profileId,
      name: _name,
      craft: _craft,
      location: _location,
      verified: _isVerified,
      photoUrls: _heroPhotoUrls,
    );
  }

  // ---------------- Hero ----------------
  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF252018), Color(0xFF111317)],
        ),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final photoW = c.maxWidth * 0.34;
        return Stack(
          children: [
            Positioned(
              right: 4,
              top: 0,
              child: Icon(Icons.videocam,
                  size: 78, color: Colors.white.withOpacity(0.07)),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(_name,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            height: 1.15)),
                    if (_isVerified)
                      const Icon(Icons.verified,
                          color: Color(0xFF3FBF6B), size: 22)
                    else if (_isDemo)
                      const Icon(Icons.movie_filter,
                          color: Color(0xFF8B20F5), size: 22)
                    else
                      const Icon(Icons.help,
                          color: Color(0xFFD6AE63), size: 20),
                  ],
                ),
                if (_userEmail.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    _userEmail,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: photoW,
                        child: _photo(),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: _heroInfo()),
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      }),
    );
  }

  Widget _photo() {
    final photoUrl = _photoUrl;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5A4A6A), Color(0xFF2A1F36)],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          photoUrl != null && photoUrl.startsWith('http')
              ? Builder(
                  builder: (context) {
                    final posY = (_profile['profile_photo_position_y'] as num?)
                            ?.toDouble() ??
                        50.0;
                    final posX = (_profile['profile_photo_position_x'] as num?)
                            ?.toDouble() ??
                        50.0;
                    final alignY = ((posY - 50.0) / 50.0).clamp(-1.0, 1.0);
                    final alignX = ((posX - 50.0) / 50.0).clamp(-1.0, 1.0);
                    return ccImageNetwork(
                      photoUrl,
                      fit: BoxFit.cover,
                      alignment: Alignment(alignX, alignY),
                      errorBuilder: (_, __, ___) => const Center(
                        child:
                            Icon(Icons.person, size: 80, color: Colors.white38),
                      ),
                      cacheWidth: 1024,
                    );
                  },
                )
              : const Center(
                  child: Icon(Icons.person, size: 80, color: Colors.white38),
                ),
          Positioned(
            left: 4,
            right: 4,
            bottom: 6,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _isVerified
                        ? const Color(0xFF3FBF6B)
                        : _isDemo
                            ? const Color(0xFF8B20F5)
                            : const Color(0xFFD6AE63),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isVerified
                          ? Icons.verified
                          : _isDemo
                              ? Icons.movie_filter
                              : Icons.help,
                      color: _isVerified
                          ? const Color(0xFF3FBF6B)
                          : _isDemo
                              ? const Color(0xFF8B20F5)
                              : const Color(0xFFD6AE63),
                      size: 13,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        _isVerified
                            ? 'Verified'
                            : _isDemo
                                ? 'Demo User'
                                : 'Unverified',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _formattedDob {
    final rawDob = (_profile['date_of_birth'] ?? '').toString().trim();
    if (rawDob.isEmpty) return '';
    try {
      final datePart = rawDob.split('T')[0];
      final parts = datePart.split('-');
      if (parts.length == 3) {
        final year = parts[0];
        final month = parts[1].padLeft(2, '0');
        final day = parts[2].padLeft(2, '0');
        return '$day - $month - $year';
      }
    } catch (_) {}
    return rawDob;
  }

  Widget _heroInfo() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoRow(Icons.movie_creation, lavender, _craft, bold: true),
          const SizedBox(height: 6),
          _infoRow(Icons.location_on_outlined, Colors.white70, _location),
          const SizedBox(height: 6),
          _infoRow(Icons.language, Colors.white70,
              _languagesList.isEmpty ? '—' : _languagesList.join(' · ')),
          if (_formattedDob.isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoRow(
                Icons.cake_outlined, Colors.white70, 'DOB : $_formattedDob'),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                  _isOwnProfile
                      ? 'Messages ($_unreadMessagesCount)'
                      : 'Message',
                  Icons.chat_bubble_outline,
                  () {
                    if (widget.onOpenFeature != null) {
                      widget.onOpenFeature!('Messages');
                    }
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _isOwnProfile
                    ? _actionBtn(
                        'Followers ($_followersCount)',
                        Icons.people_outline,
                        () {},
                        filled: false,
                      )
                    : _actionBtn(
                        _isFollowing ? 'Following' : 'Follow',
                        _isFollowing ? Icons.check : Icons.person_add_alt_1,
                        () async {
                          final targetId = (_profile['user_id'] ??
                                  widget.profile?['id'] ??
                                  widget.profile?['user_id'] ??
                                  '')
                              .toString();
                          if (targetId.isNotEmpty) {
                            try {
                              final newStatus =
                                  await cineRepo.toggleFollowUser(targetId);
                              if (mounted) {
                                setState(() {
                                  _isFollowing = newStatus;
                                  if (newStatus) {
                                    _followersCount++;
                                  } else {
                                    if (_followersCount > 0) _followersCount--;
                                  }
                                });
                              }
                            } catch (e) {
                              if (mounted) {
                                CineConnectMessageBox.show(context, message: 'Unable to update follow status. Please try again.', type: CineConnectMessageType.error);
                              }
                            }
                          }
                        },
                        filled: true,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                  'IMDb',
                  Icons.local_movies_outlined,
                  () => _openExternalUrl(_imdbUrl),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _actionBtn(
                  'Wikipedia',
                  Icons.public_outlined,
                  () => _openExternalUrl(_wikipediaUrl),
                ),
              ),
            ],
          ),
          if (_unionCard.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1528),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF3B2A58)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.badge_outlined,
                      color: Color(0xFF8B20F5), size: 14),
                  const SizedBox(width: 6),
                  Text(
                    'Union Card: $_unionCard',
                    style: const TextStyle(
                        color: Color(0xFFD6C7FB),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ],
      );

  Widget _infoRow(IconData icon, Color iconColor, String text,
          {bool bold = false}) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: iconColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: bold ? lavender : Colors.white,
                    fontSize: bold ? 14 : 13,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
          ),
        ],
      );

  Widget _actionBtn(String label, IconData icon, VoidCallback onTap,
      {bool filled = false}) {
    final fg = filled ? Colors.black : Colors.white;
    return Material(
      color: filled ? gold : chip,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: filled ? gold : border, width: 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 5),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- Showreel banner & Reactions ----------------
  Widget _showreelReactionToolbar() => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          InkWell(
            onTap: () async {
              final targetId = (_profile['user_id'] ??
                      widget.profile?['id'] ??
                      widget.profile?['user_id'] ??
                      '')
                  .toString();
              setState(() {
                if (_liked == true) {
                  _liked = null;
                  _likesCount--;
                } else {
                  if (_disliked == true) {
                    _disliked = false;
                    _dislikesCount--;
                  }
                  _liked = true;
                  _likesCount++;
                }
              });
              if (targetId.isNotEmpty) {
                try {
                  await cineRepo.reactToShowreel(targetId,
                      isLike: _liked == true ? true : null,
                      emojiValue: _selectedEmoji);
                } catch (_) {}
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                children: [
                  Icon(
                    _liked == true ? Icons.thumb_up : Icons.thumb_up_outlined,
                    color: _liked == true ? gold : Colors.white70,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text('$_likesCount',
                      style: TextStyle(
                        color: _liked == true ? gold : Colors.white70,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      )),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(width: 1, height: 14, color: border),
          const SizedBox(width: 6),
          InkWell(
            onTap: () async {
              final targetId = (_profile['user_id'] ??
                      widget.profile?['id'] ??
                      widget.profile?['user_id'] ??
                      '')
                  .toString();
              setState(() {
                if (_disliked == true) {
                  _disliked = null;
                  _dislikesCount--;
                } else {
                  if (_liked == true) {
                    _liked = false;
                    _likesCount--;
                  }
                  _disliked = true;
                  _dislikesCount++;
                }
              });
              if (targetId.isNotEmpty) {
                try {
                  await cineRepo.reactToShowreel(targetId,
                      isLike: _disliked == true ? false : null,
                      emojiValue: _selectedEmoji);
                } catch (_) {}
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                children: [
                  Icon(
                    _disliked == true
                        ? Icons.thumb_down
                        : Icons.thumb_down_outlined,
                    color:
                        _disliked == true ? Colors.redAccent : Colors.white70,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text('$_dislikesCount',
                      style: TextStyle(
                        color: _disliked == true
                            ? Colors.redAccent
                            : Colors.white70,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      )),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(width: 1, height: 14, color: border),
          const SizedBox(width: 6),
          PopupMenuButton<String>(
            onSelected: (emoji) async {
              final targetId = (_profile['user_id'] ??
                      widget.profile?['id'] ??
                      widget.profile?['user_id'] ??
                      '')
                  .toString();
              final previousEmoji = _selectedEmoji;
              final newEmoji = previousEmoji == emoji ? null : emoji;

              setState(() {
                _selectedEmoji = newEmoji;
                if (previousEmoji != null &&
                    (_emojiCounts[previousEmoji] ?? 0) > 0) {
                  _emojiCounts[previousEmoji] =
                      (_emojiCounts[previousEmoji]! - 1);
                }
                if (newEmoji != null) {
                  _emojiCounts[newEmoji] = (_emojiCounts[newEmoji] ?? 0) + 1;
                }
              });

              if (targetId.isNotEmpty) {
                try {
                  final isLikeState = _liked == true
                      ? true
                      : (_disliked == true ? false : null);
                  await cineRepo.reactToShowreel(targetId,
                      isLike: isLikeState, emojiValue: _selectedEmoji);
                } catch (_) {}
              }
            },
            color: panel,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: border),
            ),
            itemBuilder: (context) => _emojis.map((emoji) {
              final count = _emojiCounts[emoji] ?? 0;
              return PopupMenuItem<String>(
                value: emoji,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 10),
                    Text(
                      '$count',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                children: [
                  Text(_selectedEmoji ?? '😀',
                      style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_drop_down,
                      color: Colors.white70, size: 18),
                ],
              ),
            ),
          ),
        ],
      );

  // ---------------- Inline, autoplaying showreel player ----------------
  Widget _showreel() {
    final showreels = _portfolio.where((media) {
      final type = '${media['media_type'] ?? media['media_category'] ?? ''}'
          .toLowerCase();
      final vis = '${media['visibility'] ?? 'private'}'.toLowerCase();
      final key = media['media_storage_key'] ??
          media['storage_key'] ??
          media['asset_id'];
      return (type == 'showreel') &&
          (_isOwnProfile || vis == 'public') &&
          key != null;
    }).toList();

    // Prefer the featured showreel; otherwise play the first public showreel.
    showreels.sort((a, b) {
      final aFeatured = a['is_featured'] == true ? 1 : 0;
      final bFeatured = b['is_featured'] == true ? 1 : 0;
      return bFeatured.compareTo(aFeatured);
    });

    final storageKey = showreels.isEmpty
        ? ''
        : (showreels.first['media_storage_key'] ??
                showreels.first['storage_key'] ??
                showreels.first['asset_id'])
            .toString()
            .trim();
    final url = storageKey.isEmpty ? '' : _assetUrl(storageKey);
    final showreelRecord = showreels.isEmpty ? null : showreels.first;
    final showreelTitle = (showreelRecord?['title'] ?? 'Showreel').toString();
    final external = CcExternalShowreel.parse(
      storageKey,
      showreelTitle,
      thumbnailUrl: (showreelRecord?['thumbnail_url'] ??
              showreelRecord?['poster_url'])
          ?.toString(),
      previewUrl: showreelRecord?['preview_url']?.toString(),
    );
    final showreelOwner =
        (showreelRecord?['user_id'] ?? _profile['user_id'] ?? '').toString();
    final showreelId = (showreelRecord?['id'] ?? '').toString();

    if (external != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: external.source.ratio,
          child: Material(
            color: Colors.black,
            child: InkWell(
              onTap: () => ccOpenExternalFullscreen(
                context,
                external,
                ownerAccess: _isOwnProfile,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CcExternalShowreelThumbnail(
                    key: ValueKey(storageKey),
                    item: external,
                    ownerAccess: _isOwnProfile,
                  ),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 42,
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

    if (url.isEmpty) {
      return Container(
        height: 220,
        decoration: BoxDecoration(
          color: const Color(0xFF151014),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_outlined,
                  color: Colors.white54, size: 36),
              const SizedBox(height: 8),
              Text(
                _tx('professional_profile.showreel_unavailable',
                    'No public showreel available'),
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: InlineShowreelPlayer(
            key: ValueKey("$showreelOwner:$showreelId:$storageKey"),
            url: url,
            ownerId: showreelOwner,
            recordId: showreelId),
      ),
    );
  }

  Widget _seatRow(double opacity) => Row(
        children: List.generate(
          9,
          (i) => Expanded(
            child: Container(
              height: 24,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFC1121F).withOpacity(opacity),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(10)),
              ),
            ),
          ),
        ),
      );

  // ---------------- About + Filmography ----------------
  Widget _aboutAndFilmography() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header('About', Colors.white),
            const SizedBox(height: 4),
            if (_bio.isNotEmpty)
              Text(_bio,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5))
            else
              Text(
                  _tx('professional_profile.about_empty',
                      'No biography added yet.'),
                  style:
                      const TextStyle(color: Colors.white60, fontSize: 13.5)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: _tab(
                      _tx('professional_profile.known_for', 'Known For'),
                      0,
                      Icons.movie_creation)),
              Expanded(child: _tab('Awards', 1, Icons.emoji_events_outlined)),
            ]),
            const Divider(color: border, height: 1),
            const SizedBox(height: 8),
            if (_selectedTab == 0)
              if (_films.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Center(
                      child: Text(
                          _tx('professional_profile.filmography_empty',
                              'No filmography entries added yet.'),
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 12))),
                )
              else
                ..._films.map(_filmRow)
            else if (_awards.isEmpty)
              Padding(
                padding: const EdgeInsets.all(18),
                child: Center(
                    child: Text(
                        _tx('professional_profile.awards_empty',
                            'No awards or recognitions added yet.'),
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 12))),
              )
            else
              ..._awards.map(_filmRow),
          ],
        ),
      );

  Widget _tab(String title, int index, IconData icon) {
    final sel = _selectedTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        height: 40,
        margin: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: sel ? chip : Colors.transparent,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          border: sel
              ? const Border(bottom: BorderSide(color: gold, width: 2.5))
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: sel ? gold : Colors.white70),
            const SizedBox(width: 8),
            Text(title,
                style: TextStyle(
                    color: sel ? gold : Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Future<void> _openFilmVideo(Map<String, dynamic> film) async {
    final title = (film['title'] ?? '').toString().trim();
    final rawKey =
        (film['media_storage_key'] ?? film['storage_key'])?.toString().trim() ??
            '';

    final external = CcExternalShowreel.parse(
      rawKey,
      title.isNotEmpty ? title : 'Project Video',
      thumbnailUrl: (film['thumbnail_url'] ?? film['poster_url'])?.toString(),
      previewUrl: film['preview_url']?.toString(),
    );
    if (external != null) {
      if (mounted) {
        await ccOpenExternalFullscreen(
          context,
          external,
          ownerAccess: _isOwnProfile,
        );
      }
      return;
    }

    // Verify storageKey is a valid path containing '/' or video file extension
    final isValidPath = rawKey.isNotEmpty &&
        (rawKey.contains('/') ||
            rawKey.endsWith('.mp4') ||
            rawKey.endsWith('.mov') ||
            rawKey.endsWith('.webm'));

    if (isValidPath) {
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MoviePlayerScreen(
              title: title.isNotEmpty ? title : 'Project Video',
              movieKey: rawKey,
              experienceId: (film['id'] ?? '').toString(),
            ),
          ),
        );
      }
      return;
    }

    CineConnectMessageBox.show(context, message: _tx('professional_profile.film_video_unavailable', 'No video is linked to this project yet.'), type: CineConnectMessageType.information);
  }

  Widget _filmFallbackTile(bool hasVideo) {
    return Container(
      color: const Color(0xFF26262C),
      child: Center(
        child: Icon(
          hasVideo ? Icons.movie_creation : Icons.movie_creation_outlined,
          color: gold,
          size: 22,
        ),
      ),
    );
  }

  // Resolve candidate stills from the actual project, not an arbitrary
  // portfolio photo. The server must provide a generated thumbnail for
  // project videos when no still/poster is available.
  List<String> _projectThumbnailCandidates(Map<String, dynamic> film) {
    final candidates = <String>[];
    final title = (film['title'] ?? '').toString().trim().toLowerCase();

    void add(String? value) {
      final url = value?.trim() ?? '';
      final uri = Uri.tryParse(url);
      if (uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty &&
          !candidates.contains(url)) {
        candidates.add(url);
      }
    }

    void addAsset(dynamic value) {
      final key = value?.toString().trim() ?? '';
      if (key.isNotEmpty) add(_assetUrl(key));
    }

    // Prefer the project's own explicitly referenced poster/thumbnail.
    for (final key in [
      'thumbnail_asset_id',
      'poster_asset_id',
      'image_asset_id',
      'image_key',
      'poster_key',
      'thumbnail_key',
    ]) {
      addAsset(film[key]);
    }
    for (final key in ['thumbnail_url', 'poster_url', 'image_url']) {
      add(film[key]?.toString());
    }

    // Find linked portfolio records by exact project title, or by an explicit
    // matching project/experience ID. Never match an empty title to every photo.
    final projectId = (film['id'] ?? '').toString().trim();
    final related = _portfolio.where((media) {
      final mediaTitle = (media['title'] ?? media['project_title'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final relatedId = (media['experience_id'] ?? media['project_id'] ?? '')
          .toString()
          .trim();
      return (projectId.isNotEmpty && relatedId == projectId) ||
          (title.isNotEmpty && mediaTitle.isNotEmpty && mediaTitle == title);
    }).toList();

    for (final media in related) {
      final type = (media['media_type'] ?? media['media_category'] ?? '')
          .toString()
          .toLowerCase();
      if (['video', 'showreel', 'acting_video', 'project_video'].contains(type))
        continue;
      addAsset(media['asset_id'] ?? media['media_asset_id']);
      addAsset(media['media_storage_key'] ?? media['storage_key']);
    }
    for (final media in related) {
      final type = (media['media_type'] ?? media['media_category'] ?? '')
          .toString()
          .toLowerCase();
      if (!['video', 'showreel', 'acting_video', 'project_video']
          .contains(type)) continue;
      // Video keys are not image URLs. Only explicit poster/thumbnail fields
      // are valid candidates here.
      for (final posterKey in [
        'thumbnail_asset_id',
        'poster_asset_id',
        'image_asset_id',
      ]) {
        addAsset(media[posterKey]);
      }
      for (final posterUrl in ['thumbnail_url', 'poster_url', 'image_url']) {
        add(media[posterUrl]?.toString());
      }
    }
    return candidates;
  }

  Widget _projectThumbnailImage(
    List<String> urls,
    int index,
    bool hasVideo, {
    Widget? fallback,
  }) {
    if (index >= urls.length) return fallback ?? _filmFallbackTile(hasVideo);
    return ccImageNetwork(
      urls[index],
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        // Exclude URLs and tokens from logs. This helps distinguish a missing
        // server thumbnail from an image-loading/authorization failure.
        debugPrint('CineConnect project thumbnail failed '
            'candidate ${index + 1}/${urls.length}: ${error.runtimeType}');
        return _projectThumbnailImage(
          urls,
          index + 1,
          hasVideo,
          fallback: fallback,
        );
      },
      cacheWidth: 768,
    );
  }

  Widget _filmRow(Map<String, dynamic> f, {bool? awardOverride}) {
    final isAward = awardOverride ?? _selectedTab == 1;
    final videoKey =
        (f['media_storage_key'] ?? f['storage_key'] ?? '').toString().trim();
    final hasVideo = videoKey.isNotEmpty;
    final external = CcExternalShowreel.parse(
      videoKey,
      (f['title'] ?? 'Project Video').toString(),
      thumbnailUrl: (f['thumbnail_url'] ?? f['poster_url'])?.toString(),
      previewUrl: f['preview_url']?.toString(),
    );
    final thumbnailCandidates = _projectThumbnailCandidates(f);
    final posterOwner = (f['user_id'] ??
            _profile['user_id'] ??
            widget.profile?['user_id'] ??
            '')
        .toString()
        .trim();
    final experienceId = (f['id'] ?? '').toString().trim();
    final uuidPattern = RegExp(
      r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$',
    );
    final canLoadV4Poster = external == null &&
        hasVideo &&
        uuidPattern.hasMatch(posterOwner) &&
        uuidPattern.hasMatch(experienceId);

    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 54,
            decoration: BoxDecoration(
              color: chip,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: (external != null || thumbnailCandidates.isNotEmpty || canLoadV4Poster)
                      ? gold
                      : Colors.white24,
                  width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (external != null)
                  CcExternalShowreelThumbnail(
                    item: external,
                    ownerAccess: _isOwnProfile,
                  )
                else if (thumbnailCandidates.isNotEmpty)
                  _projectThumbnailImage(
                    thumbnailCandidates,
                    0,
                    hasVideo,
                    fallback: canLoadV4Poster
                        ? CcV4VideoPoster(
                            ownerId: posterOwner,
                            kind: 'experience',
                            recordId: experienceId,
                          )
                        : null,
                  )
                else if (canLoadV4Poster)
                  CcV4VideoPoster(
                    ownerId: posterOwner,
                    kind: 'experience',
                    recordId: experienceId,
                  )
                else
                  _filmFallbackTile(hasVideo),
                if (hasVideo)
                  Positioned(
                    bottom: 2,
                    right: 2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.black87,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.play_arrow_rounded,
                          color: gold, size: 12),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (f['title'] ?? '').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isAward) ...[
                  const SizedBox(height: 5),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E7A33),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        (f['_award_display'] ?? 'AWARD')
                            .toString()
                            .toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 1),
                  Text(
                    [
                      f['release_year'],
                      f['role_or_description'],
                    ]
                        .where(
                            (v) => v != null && v.toString().trim().isNotEmpty)
                        .map((v) => v.toString().trim())
                        .join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E7A33),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          (f['entry_type'] ?? 'experience')
                              .toString()
                              .toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          (f['production_or_organization'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (!isAward) ...[
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () => _openFilmVideo(f),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: gold, width: 1.4),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 0,
                ),
                minimumSize: const Size(0, 32),
              ),
              child: Text(
                _tx('common.play', 'Play'),
                style: const TextStyle(
                  color: gold,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------- Video / Image carousels ----------------
  Widget _mediaSection(String title, List<Map<String, dynamic>> items,
      bool isVideo, ScrollController controller) {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _header(title, Colors.white, size: 18)),
              _arrow(Icons.chevron_left, () => _scroll(controller, -1)),
              const SizedBox(width: 8),
              _arrow(Icons.chevron_right, () => _scroll(controller, 1)),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth - 12) / 2;
            return SizedBox(
              height: isVideo ? 126 : 172,
              child: ListView.separated(
                controller: controller,
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) =>
                    SizedBox(width: w, child: _mediaTile(items[i], isVideo, i)),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _scroll(ScrollController c, int dir) {
    if (!c.hasClients) return;
    final step = c.position.viewportDimension / 2 + 6;
    c.animateTo(
      (c.offset + dir * step).clamp(0.0, c.position.maxScrollExtent),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Widget _arrow(IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: chip,
            shape: BoxShape.circle,
            border: Border.all(color: border),
          ),
          child: Icon(icon, color: gold, size: 20),
        ),
      );

  Widget _mediaTile(Map<String, dynamic> media, bool isVideo, int i) {
    final title = (media['title'] ?? media['media_type'] ?? '').toString();
    final storageKey =
        media['media_storage_key'] ?? media['storage_key'] ?? media['asset_id'];
    final url = _assetUrl(storageKey);
    final external = isVideo
        ? CcExternalShowreel.parse(
            url,
            title,
            thumbnailUrl:
                (media['thumbnail_url'] ?? media['poster_url'])?.toString(),
            previewUrl: media['preview_url']?.toString(),
          )
        : null;
    final explicitThumbnail =
        media['thumbnail_url'] ?? media['poster_url'] ?? media['image_url'];
    final explicitThumbnailAsset = media['thumbnail_asset_id'] ??
        media['poster_asset_id'] ?? media['image_asset_id'];
    final thumbnailUrl = !isVideo
        ? url
        : (explicitThumbnail?.toString().trim().isNotEmpty == true
            ? explicitThumbnail.toString().trim()
            : explicitThumbnailAsset?.toString().trim().isNotEmpty == true
                ? _assetUrl(explicitThumbnailAsset)
                : '');
    const videoColors = [
      [Color(0xFF3A2A1E), Color(0xFF120D0A)],
      [Color(0xFF1C2A3C), Color(0xFF0A0F18)],
      [Color(0xFF3A1E2E), Color(0xFF12080E)],
      [Color(0xFF1E3A34), Color(0xFF08120F)],
      [Color(0xFF2E2A4A), Color(0xFF0C0A18)],
    ];
    final colors = isVideo
        ? videoColors[i % videoColors.length]
        : const [Color(0xFF55555C), Color(0xFF26262C)];
    return InkWell(
      onTap: url.isEmpty
          ? null
          : () => _openMedia(
              items: isVideo ? _videos : _images, index: i, isVideo: isVideo),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (external != null)
              CcExternalShowreelThumbnail(
                item: external,
                ownerAccess: _isOwnProfile,
              )
            else if (thumbnailUrl.isNotEmpty)
              ccImageNetwork(
                thumbnailUrl,
                // Keep videos cropped for a cinematic tile; show the complete
                // image in image tiles without cutting off its edges.
                fit: isVideo ? BoxFit.cover : BoxFit.contain,
                errorBuilder: (_, __, ___) => Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: colors,
                    ),
                  ),
                ),
                cacheWidth: 1024,
              )
            else
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: colors,
                  ),
                ),
              ),
            if (isVideo)
              const Center(
                child: Icon(
                  Icons.movie_creation_outlined,
                  size: 46,
                  color: Colors.white24,
                ),
              ),
            if (isVideo)
              const Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(Icons.play_arrow_rounded,
                        color: Color(0xFFD6AE63), size: 28),
                  ),
                ),
              ),
            // Keep video titles, but don't overlay filenames on image tiles.
            if (isVideo)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  color: const Color(0xDD111317),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMedia({
    required List<Map<String, dynamic>> items,
    required int index,
    required bool isVideo,
  }) async {
    if (index < 0 || index >= items.length || !mounted) return;
    final item = items[index];
    final storageKey =
        item['media_storage_key'] ?? item['storage_key'] ?? item['asset_id'];
    final url = _assetUrl(storageKey);
    if (url.isEmpty) {
      CineConnectMessageBox.show(context, message: 'This media is currently unavailable.', type: CineConnectMessageType.warning);
      return;
    }
    final title = (item['title'] ?? (isVideo ? 'Video' : 'Image')).toString();
    final external = isVideo
        ? CcExternalShowreel.parse(
            url,
            title,
            thumbnailUrl:
                (item['thumbnail_url'] ?? item['poster_url'])?.toString(),
            previewUrl: item['preview_url']?.toString(),
          )
        : null;
    if (external != null) {
      await ccOpenExternalFullscreen(
        context,
        external,
        ownerAccess: _isOwnProfile,
      );
      return;
    }
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      useSafeArea: false,
      builder: (_) => isVideo
          ? _PublicPortfolioVideoPlayer(
              url: url,
              title: title,
              ownerId:
                  (item['user_id'] ?? _profile['user_id'] ?? '').toString(),
              recordId: (item['id'] ?? '').toString(),
              kind: (item['media_category'] ?? item['media_type'] ?? '')
                          .toString()
                          .toLowerCase() ==
                      'showreel'
                  ? 'showreel'
                  : 'unsupported',
            )
          : _PublicPortfolioImageViewer(
              items: items,
              initialIndex: index,
              assetUrl: (row) => _assetUrl(row['media_storage_key'] ??
                  row['storage_key'] ??
                  row['asset_id'] ??
                  row['media_asset_id']),
            ),
    );
  }

  // ---------------- Mindblowing Swipeable Profile Attributes Carousel ----------------
  Widget _mindblowingProfileCarousel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 235,
          child: PageView(
            controller: _carouselController,
            onPageChanged: (page) {
              setState(() => _currentCarouselPage = page);
            },
            children: [
              _physicalAttributesCard(),
              _languagesAndSkillsCard(),
              _representationCard(),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (index) {
            final isSelected = _currentCarouselPage == index;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: isSelected ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF8B20F5)
                    : const Color(0xFF382A4A),
                borderRadius: BorderRadius.circular(4),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: const Color(0xFF8B20F5).withOpacity(0.6),
                          blurRadius: 6,
                          spreadRadius: 1,
                        )
                      ]
                    : [],
              ),
            );
          }),
        ),
      ],
    );
  }

  IconData _genderIcon(String gender) {
    final g = gender.toLowerCase().trim();
    if (g.contains('woman') || g.contains('female')) return Icons.female;
    if (g.contains('man') || g.contains('male')) return Icons.male;
    if (g.contains('trans') ||
        g.contains('non-binary') ||
        g.contains('nonbinary')) return Icons.transgender;
    return Icons.wc_outlined;
  }

  Widget _physicalAttributesCard() {
    final gender = (_actor['gender_identity'] ?? 'Man').toString();
    final ageRange = (_actor['acting_age_range'] ?? '45 - 65 years').toString();
    final heightVal = _actor['height_cm'];
    final height = (heightVal != null)
        ? '${double.tryParse('$heightVal')?.toStringAsFixed(1) ?? heightVal} cm'
        : '173.0 cm';
    final eyeColor = (_actor['eye_color'] ?? 'Black').toString();
    final hairColor = (_actor['hair_color'] ?? 'Black').toString();
    final bodyType = (_actor['body_type'] ?? 'Athletic').toString();

    return _carouselCardContainer(
      icon: Icons.face_outlined,
      title: 'Screen Persona',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                  child: _attributeTile('Gender', gender, _genderIcon(gender))),
              const SizedBox(width: 8),
              Expanded(
                  child:
                      _attributeTile('Height', height, Icons.height_outlined)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                  child: _attributeTile(
                      'Eye Colour', eyeColor, Icons.remove_red_eye_outlined)),
              const SizedBox(width: 6),
              Expanded(
                  child: _attributeTile(
                      'Hair Colour', hairColor, Icons.face_outlined)),
              const SizedBox(width: 6),
              Expanded(
                  child: _attributeTile(
                      'Body Type', bodyType, Icons.fitness_center_outlined)),
            ],
          ),
          // const SizedBox(height: 6),
          // SizedBox(
          //   width: double.infinity,
          //   child: _attributeTile('Industry Age', ageRange, Icons.cake_outlined),
          // ),
        ],
      ),
    );
  }

  Widget _attributeTile(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1728),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF2E223D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: const Color(0xFF8B20F5)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                      fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _languagesAndSkillsCard() {
    final accentsRaw = _actor['accents'];
    List<String> accentsList = [];
    if (accentsRaw != null) {
      if (accentsRaw is List) {
        accentsList = accentsRaw
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList();
      } else {
        accentsList = accentsRaw
            .toString()
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
    }
    if (accentsList.isEmpty) accentsList = ['Rayalaseema', 'Andhra'];

    final skills = _stringList(_actor['skills']);
    final skillsList = skills.isEmpty
        ? ['Method Acting', 'Emotional Drama', 'Dialogues Delivery']
        : skills;

    final talents = _stringList(_actor['talents']);
    final talentsList =
        talents.isEmpty ? ['Dance', 'Singing', 'Fighting'] : talents;

    return _carouselCardContainer(
      icon: Icons.translate,
      title: 'Skills, Accent & Talents',
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Accent Section
            Row(
              children: const [
                Icon(Icons.record_voice_over_outlined,
                    size: 14, color: Color(0xFF8B20F5)),
                SizedBox(width: 5),
                Text('Accent',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: accentsList.map((a) {
                  return Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1728),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: const Color(0xFF8B20F5).withOpacity(0.6)),
                    ),
                    child: Text(a,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600)),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),

            // Skills Section
            Row(
              children: const [
                Icon(Icons.theater_comedy, size: 14, color: Color(0xFF8B20F5)),
                SizedBox(width: 5),
                Text('Skills',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: skillsList.map((s) {
                  return Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF261D36),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF3F2F59)),
                    ),
                    child: Text(s,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 11.5)),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),

            // Talents Section
            Row(
              children: const [
                Icon(Icons.auto_awesome, size: 14, color: Color(0xFF8B20F5)),
                SizedBox(width: 5),
                Text('Talents',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: talentsList.map((t) {
                  return Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B2A18),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: const Color(0xFFD6AE63).withOpacity(0.6)),
                    ),
                    child: Text(t,
                        style: const TextStyle(
                            color: Color(0xFFD6AE63),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700)),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _representationCard() {
    final openTo = _openTo;
    final openToList =
        openTo.isEmpty ? ['Ads', 'TV', 'Web Series', 'Films'] : openTo;
    final avail = _availability.isEmpty ? 'Yes (Available)' : _availability;
    final repName =
        (_privateContact?['representation_name'] ?? '').toString().trim();
    final repEmail =
        (_privateContact?['representation_email'] ?? '').toString().trim();
    final repPhone =
        (_privateContact?['representation_phone'] ?? '').toString().trim();

    return _carouselCardContainer(
      icon: Icons.business_center_outlined,
      title: 'Work',
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: openToList.map((ot) {
                  return Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B20F5).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF8B20F5)),
                    ),
                    child: Text(ot,
                        style: const TextStyle(
                            color: Color(0xFFC9A5E8),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700)),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: const [
                Icon(Icons.contact_phone_outlined,
                    size: 14, color: Color(0xFF8B20F5)),
                SizedBox(width: 5),
                Text('Contact',
                    style: TextStyle(
                        color: Color(0xFF8B20F5),
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1728),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF2E223D)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.person_pin_outlined,
                          size: 13, color: Color(0xFF8B20F5)),
                      const SizedBox(width: 5),
                      const Text('Representative: ',
                          style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                      Expanded(
                        child: Text(
                          repName.isEmpty ? 'Cine Connect' : repName,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.email_outlined,
                          size: 13, color: Color(0xFF8B20F5)),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          repEmail.isEmpty
                              ? 'Contact via Cine Connect'
                              : repEmail,
                          style: const TextStyle(
                              color: Color(0xFFC9A5E8),
                              fontSize: 11,
                              fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (repPhone.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.phone_outlined,
                            size: 13, color: Color(0xFF8B20F5)),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            repPhone,
                            style: const TextStyle(
                                color: Color(0xFFC9A5E8),
                                fontSize: 11,
                                fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.event_available_outlined,
                              size: 14, color: Color(0xFF8B20F5)),
                          SizedBox(width: 5),
                          Text('Availability',
                              style: TextStyle(
                                  color: Color(0xFF8B20F5),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF8B20F5).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF8B20F5)),
                        ),
                        child: Text(
                          avail,
                          style: const TextStyle(
                              color: Color(0xFFC9A5E8),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.handshake_outlined,
                              size: 14, color: Color(0xFF8B20F5)),
                          SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              'Open for Collaboration',
                              style: TextStyle(
                                  color: Color(0xFF8B20F5),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF8B20F5).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF8B20F5)),
                        ),
                        child: Text(
                          _openToCollaborate ? 'Yes' : 'No',
                          style: const TextStyle(
                              color: Color(0xFFC9A5E8),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _carouselCardContainer(
      {required IconData icon, required String title, required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B1425), Color(0xFF110D18)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2E223D), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 8,
            offset: Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: const Color(0xFF8B20F5)),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                    color: Color(0xFF8B20F5),
                    fontSize: 15,
                    fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _statusCol(String label, Widget value, CrossAxisAlignment align) =>
      Column(
        crossAxisAlignment: align,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          const SizedBox(height: 6),
          value,
        ],
      );

  Widget _vDivider() => Container(
        width: 1,
        margin: const EdgeInsets.symmetric(horizontal: 10),
        color: border,
      );

  Widget _followMe() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            _header('Follow Me', gold, size: 14),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  if (_instagram.isNotEmpty)
                    _social(const Icon(Icons.camera_alt, color: gold, size: 18),
                        _instagram),
                  if (_youtube.isNotEmpty)
                    _social(
                        const Icon(Icons.smart_display, color: gold, size: 18),
                        _youtube),
                  if (_website.isNotEmpty)
                    _social(const Icon(Icons.public, color: gold, size: 18),
                        _website),
                  if (_instagram.isEmpty &&
                      _youtube.isEmpty &&
                      _website.isEmpty)
                    Text(
                        _tx('professional_profile.socials_empty',
                            'No social links added.'),
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      );

  Future<void> _openSocialUrl(String value) async {
    final raw = value.trim();
    if (raw.isEmpty) return;
    final candidate = Uri.tryParse(
      raw.startsWith('http://') || raw.startsWith('https://')
          ? raw
          : 'https://$raw',
    );
    if (candidate == null || !candidate.hasAuthority) return;
    await launchUrl(candidate, mode: LaunchMode.externalApplication);
  }

  Widget _social(Widget child, String url) => InkWell(
        onTap: () => _openSocialUrl(url),
        customBorder: const CircleBorder(),
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: chip,
            shape: BoxShape.circle,
            border: Border.all(color: border, width: 1.2),
          ),
          child: child,
        ),
      );

  // ---------------- Shared helpers ----------------
  Widget _panel({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: child,
      );

  Widget _header(String title, Color color, {double size = 18}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 3,
            height: size,
            decoration: BoxDecoration(
                color: gold, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(title,
                style: TextStyle(
                    color: color, fontSize: size, fontWeight: FontWeight.w800)),
          ),
        ],
      );

  Widget _profileMembershipEntry() => Material(
        color: const Color(0xFF21162D),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ProfileMembershipScreen(),
            ),
          ),
          child: Container(
              // padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              // decoration: BoxDecoration(
              //   borderRadius: BorderRadius.circular(16),
              //   border: Border.all(color: const Color(0xFF7245A2)),
              // ),
              // child: const Row(children: [
              //   Icon(Icons.workspace_premium, color: Color(0xFFD3A5FF), size: 28),
              //   SizedBox(width: 12),
              //   Expanded(child: Column(
              //     crossAxisAlignment: CrossAxisAlignment.start,
              //     children: [
              //       Text('Profile Membership', style: TextStyle(
              //         color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
              //       SizedBox(height: 3),
              //       Text('View your Free & Premium membership', style: TextStyle(
              //         color: Color(0xFFC8B1D8), fontSize: 12)),
              //     ],
              //   )),
              //   Icon(Icons.chevron_right, color: Color(0xFFD3A5FF)),
              // ]),
              ),
        ),
      );

  Widget _editProfileButton() => _isOwnProfile
      ? Container(
          width: double.infinity,
          height: 48,
          margin: const EdgeInsets.only(top: 4),
          child: FilledButton.icon(
            onPressed: () async {
              final canPop = Navigator.of(context).canPop();
              if (canPop) {
                Navigator.of(context).pop();
              }
              if (widget.onOpenFeature != null) {
                widget.onOpenFeature!('Edit Profile');
              } else {
                final updated = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => ProfessionalProfileFormPage(
                      craftTitle: _craft,
                      languageCode: widget.languageCode,
                    ),
                  ),
                );
                if (updated == true && mounted) {
                  await _loadProfile();
                }
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.edit, size: 18),
            label: Text(
              _tx('feature.edit_profile', 'Edit Profile'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        )
      : const SizedBox.shrink();
}

/// Autoplays the selected public showreel directly inside the profile page.
/// Controls remain visible so users can pause, seek, or resume playback.
class FilmCreditVideoPage extends StatelessWidget {
  const FilmCreditVideoPage({
    super.key,
    required this.title,
    required this.year,
    required this.role,
    required this.production,
    required this.experienceType,
    this.url = '',
    this.videoUrls = const [],
  });

  final String title;
  final String year;
  final String role;
  final String production;
  final String experienceType;
  final String url;
  final List<String> videoUrls;

  @override
  Widget build(BuildContext context) {
    const panel = Color(0xFF15121E);
    const border = Color(0xFF2B223B);
    final bottomInset = MediaQuery.paddingOf(context).bottom + 28;
    final details = [
      if (year.trim().isNotEmpty) year.trim(),
      if (role.trim().isNotEmpty) role.trim(),
      if (production.trim().isNotEmpty) production.trim(),
    ];

    final urlsToPlay = videoUrls.where((u) => u.trim().isNotEmpty).toList();
    if (urlsToPlay.isEmpty && url.trim().isNotEmpty) {
      urlsToPlay.add(url.trim());
    }

    return Scaffold(
      backgroundColor: const Color(0xFF09080E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF09080E),
        foregroundColor: Colors.white,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: EdgeInsets.fromLTRB(12, 12, 12, bottomInset),
          children: [
            // Stacked Videos (up to 3)
            if (urlsToPlay.isNotEmpty)
              for (final u in urlsToPlay) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InlineShowreelPlayer(url: u),
                ),
              ]
            else
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: const Center(
                  child: Text('No video stream linked for this project.',
                      style: TextStyle(color: Colors.white60)),
                ),
              ),

            const SizedBox(height: 10),
            // Single Summary Header at the Bottom (Under the Last Video Only)
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (experienceType.trim().isNotEmpty || details.isNotEmpty) ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (experienceType.trim().isNotEmpty)
                      Container(
                        height: 24,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E7A33),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          experienceType.trim().toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    for (final value in details) ...[
                      const SizedBox(width: 6),
                      Container(
                        height: 24,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: panel,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: border),
                        ),
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class InlineShowreelPlayer extends StatefulWidget {
  const InlineShowreelPlayer(
      {super.key, required this.url, this.ownerId = '', this.recordId = ''});

  final String url;
  final String ownerId;
  final String recordId;

  @override
  State<InlineShowreelPlayer> createState() => _InlineShowreelPlayerState();
}

class _InlineShowreelPlayerState extends State<InlineShowreelPlayer>
    with AutomaticKeepAliveClientMixin {
  VideoPlayerController? _controller;
  String? _error;
  bool _seeking = false;
  double _seekValue = 0;
  int _hlsGeneration = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  @override
  void didUpdateWidget(covariant InlineShowreelPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.ownerId != widget.ownerId ||
        oldWidget.recordId != widget.recordId) {
      ++_hlsGeneration;
      final previous = _controller;
      _controller = null;
      previous?.removeListener(_onVideoTick);
      previous?.dispose();
      _error = null;
      _initializePlayer();
    }
  }

  Future<void> _initializePlayer() async {
    final generation = ++_hlsGeneration;
    VideoPlayerController? candidate;
    try {
      final uri = widget.recordId.isNotEmpty
          ? await _ccV4ProfileHlsTicket(
              ownerId: widget.ownerId,
              recordId: widget.recordId,
              kind: 'showreel')
          : Uri.tryParse(widget.url);
      if (!mounted || generation != _hlsGeneration) return;
      if (uri == null ||
          !uri.hasAuthority ||
          !['http', 'https'].contains(uri.scheme)) {
        throw const FormatException('The showreel URL is invalid.');
      }

      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      final headers = <String, String>{};
      if (token != null && token.trim().isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final controller = VideoPlayerController.networkUrl(
        uri,
        formatHint: widget.recordId.isNotEmpty ? VideoFormat.hls : null,
        httpHeaders:
            widget.recordId.isNotEmpty ? const <String, String>{} : headers,
      );
      candidate = controller;
      await controller.initialize().timeout(const Duration(seconds: 30));
      if (!mounted || generation != _hlsGeneration) {
        await controller.dispose();
        return;
      }
      _controller = controller;

      await controller.setLooping(false);
      await controller.setVolume(1.0);
      controller.addListener(_onVideoTick);
      if (!mounted || generation != _hlsGeneration) {
        controller.removeListener(_onVideoTick);
        await controller.dispose();
        return;
      }
      setState(() {});
      await controller.play();
    } catch (error) {
      if (candidate != null && !identical(_controller, candidate)) {
        await candidate.dispose();
      }
      if (!mounted || generation != _hlsGeneration) return;
      setState(() {
        _error = 'Authorized HLS showreel unavailable. Please retry.';
      });
      debugPrint('Showreel HLS initialization failed: ${error.runtimeType}');
    }
  }

  Future<void> _retry() async {
    ++_hlsGeneration;
    final previous = _controller;
    _controller = null;
    await previous?.dispose();
    if (!mounted) return;
    setState(() {
      _error = null;
      _seeking = false;
      _seekValue = 0;
    });
    await _initializePlayer();
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString();
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    final hours = totalSeconds ~/ 3600;
    if (hours > 0) {
      return '$hours:${(totalSeconds ~/ 60 % 60).toString().padLeft(2, '0')}:$seconds';
    }
    return '$minutes:$seconds';
  }

  void _onVideoTick() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    ++_hlsGeneration;
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final controller = _controller;
    // Keep the inline player height fixed so playback never changes page layout.
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: ColoredBox(
        color: Colors.black,
        child: controller == null || !controller.value.isInitialized
            ? Center(
                child: _error != null
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline,
                              color: Colors.white70, size: 32),
                          const SizedBox(height: 8),
                          Text(_error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70)),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ],
                      )
                    : const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Color(0xFFD6AE63)),
                          SizedBox(height: 10),
                          Text('Loading Video…',
                              style: TextStyle(color: Colors.white70)),
                        ],
                      ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: AspectRatio(
                      aspectRatio: controller.value.aspectRatio > 0
                          ? controller.value.aspectRatio
                          : 16 / 9,
                      child: VideoPlayer(controller),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black87],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 22, 8, 5),
                        child: ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: controller,
                          builder: (context, value, child) {
                            final hasValidDuration =
                                value.duration.inSeconds > 0;
                            final durationMs = hasValidDuration
                                ? value.duration.inMilliseconds.toDouble()
                                : 1.0;
                            final rawPositionMs =
                                value.position.inMilliseconds.toDouble();
                            final positionMs =
                                (_seeking ? _seekValue : rawPositionMs)
                                    .clamp(0.0, durationMs);
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    IconButton(
                                      tooltip:
                                          value.isPlaying ? 'Pause' : 'Play',
                                      visualDensity: VisualDensity.compact,
                                      color: Colors.white,
                                      icon: Icon(value.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded),
                                      onPressed: () {
                                        if (value.isPlaying) {
                                          controller.pause();
                                        } else {
                                          controller.play();
                                        }
                                      },
                                    ),
                                    Text(
                                      hasValidDuration
                                          ? '${_formatDuration(value.position)} / ${_formatDuration(value.duration)}'
                                          : _formatDuration(value.position),
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 11),
                                    ),
                                    Expanded(
                                      child: Slider(
                                        min: 0,
                                        max: hasValidDuration ? durationMs : 1,
                                        value: positionMs
                                            .clamp(
                                                0,
                                                hasValidDuration
                                                    ? durationMs
                                                    : 1)
                                            .toDouble(),
                                        activeColor: const Color(0xFFD6AE63),
                                        inactiveColor: Colors.white38,
                                        onChangeStart: !hasValidDuration
                                            ? null
                                            : (v) => setState(() {
                                                  _seeking = true;
                                                  _seekValue = v;
                                                }),
                                        onChanged: !hasValidDuration
                                            ? null
                                            : (v) => setState(() {
                                                  _seeking = true;
                                                  _seekValue = v;
                                                }),
                                        onChangeEnd: !hasValidDuration
                                            ? null
                                            : (v) async {
                                                await controller.seekTo(
                                                  Duration(
                                                      milliseconds: v.round()),
                                                );
                                                if (mounted) {
                                                  setState(
                                                      () => _seeking = false);
                                                }
                                              },
                                      ),
                                    ),
                                    if (hasValidDuration)
                                      Text(
                                        _formatDuration(value.duration),
                                        style: const TextStyle(
                                            color: Colors.white, fontSize: 11),
                                      ),
                                    IconButton(
                                      tooltip:
                                          value.volume > 0 ? 'Mute' : 'Unmute',
                                      visualDensity: VisualDensity.compact,
                                      color: Colors.white,
                                      icon: Icon(value.volume > 0
                                          ? Icons.volume_up_rounded
                                          : Icons.volume_off_rounded),
                                      onPressed: () => controller.setVolume(
                                        value.volume > 0 ? 0 : 1,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Full screen',
                                      visualDensity: VisualDensity.compact,
                                      color: Colors.white,
                                      icon:
                                          const Icon(Icons.fullscreen_rounded),
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                FullscreenShowreelPage(
                                              controller: controller,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Fullscreen playback view. It shares the inline player's controller so the
/// video continues from its current position and is not downloaded again.
class FullscreenShowreelPage extends StatefulWidget {
  const FullscreenShowreelPage({
    super.key,
    required this.controller,
  });

  final VideoPlayerController controller;

  @override
  State<FullscreenShowreelPage> createState() => _FullscreenShowreelPageState();
}

class _FullscreenShowreelPageState extends State<FullscreenShowreelPage> {
  VideoPlayerController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _enterFullscreen();
  }

  Future<void> _enterFullscreen() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> _restoreSystemUi() async {
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    _restoreSystemUi();
    // Do not dispose the controller here; it belongs to InlineShowreelPlayer.
    super.dispose();
  }

  String _durationText(Duration duration) {
    final total = duration.inSeconds;
    final hours = total ~/ 3600;
    final minutes = (total ~/ 60) % 60;
    final seconds = total % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${total ~/ 60}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: _controller,
          builder: (context, value, _) {
            final effectiveDuration = value.duration > Duration.zero
                ? value.duration
                : const Duration(minutes: 5);
            final durationMs = effectiveDuration.inMilliseconds;
            final positionMs =
                value.position.inMilliseconds.clamp(0, durationMs);
            final aspect = value.aspectRatio > 0 ? value.aspectRatio : 16 / 9;
            return Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: AspectRatio(
                    aspectRatio: aspect,
                    child: VideoPlayer(_controller),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton(
                    tooltip: 'Exit full screen',
                    color: Colors.white,
                    icon: const Icon(Icons.fullscreen_exit_rounded, size: 30),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.62),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: value.isPlaying ? 'Pause' : 'Play',
                            color: Colors.white,
                            icon: Icon(value.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded),
                            onPressed: () {
                              if (value.isPlaying) {
                                _controller.pause();
                              } else {
                                _controller.play();
                              }
                            },
                          ),
                          Text(
                            _durationText(value.position),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              min: 0,
                              max: durationMs > 0 ? durationMs.toDouble() : 1,
                              value: positionMs.toDouble().clamp(
                                    0,
                                    durationMs > 0 ? durationMs.toDouble() : 1,
                                  ),
                              activeColor: const Color(0xFFD6AE63),
                              inactiveColor: Colors.white38,
                              onChanged: value.duration <= Duration.zero
                                  ? null
                                  : (v) => _controller.seekTo(
                                        Duration(milliseconds: v.round()),
                                      ),
                            ),
                          ),
                          Text(
                            _durationText(effectiveDuration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          IconButton(
                            tooltip: value.volume > 0 ? 'Mute' : 'Unmute',
                            color: Colors.white,
                            icon: Icon(value.volume > 0
                                ? Icons.volume_up_rounded
                                : Icons.volume_off_rounded),
                            onPressed: () => _controller.setVolume(
                              value.volume > 0 ? 0 : 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Cinematic full-screen portfolio gallery. The image data and URLs still
/// come from the existing public-profile repository. The curved thumbnail
/// selector is presentation only and never changes media permissions.
class _PublicPortfolioImageViewer extends StatefulWidget {
  const _PublicPortfolioImageViewer({
    required this.items,
    required this.initialIndex,
    required this.assetUrl,
  });

  final List<Map<String, dynamic>> items;
  final int initialIndex;
  final String Function(Map<String, dynamic>) assetUrl;

  @override
  State<_PublicPortfolioImageViewer> createState() =>
      _PublicPortfolioImageViewerState();
}

class _PublicPortfolioImageViewerState
    extends State<_PublicPortfolioImageViewer> {
  static const _accent = Color(0xFFC76BFF);
  late final PageController _pageController;
  late int _index;
  // Track distance, not just release velocity, so deliberate slow swipes work.
  double _thumbnailDragDistance = 0;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pageController = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPhoto(int index) {
    if (index < 0 || index >= widget.items.length) return;
    if (index == _index) return;
    if (!_pageController.hasClients) {
      setState(() => _index = index);
      return;
    }
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
    );
  }

  void _onThumbnailSwipeEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    // Accept a normal drag of >= 24 logical px, even if released slowly.
    // Also accept a short intentional flick.
    final delta = _thumbnailDragDistance;
    _thumbnailDragDistance = 0;
    if (delta.abs() < 24 && velocity.abs() < 100) return;
    final direction = delta.abs() >= 24 ? delta : velocity;
    _goToPhoto(_index + (direction < 0 ? 1 : -1));
  }

  String _urlAt(int index) => widget.assetUrl(widget.items[index]);

  Widget _photo(int index) {
    final url = _urlAt(index);
    if (url.isEmpty) {
      return const Center(
        child:
            Icon(Icons.broken_image_outlined, color: Colors.white70, size: 56),
      );
    }
    return ccImageNetwork(
      url,
      fit: BoxFit.contain,
      alignment: Alignment.center,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const Center(child: CircularProgressIndicator(color: _accent)),
      errorBuilder: (_, __, ___) => const Center(
        child:
            Icon(Icons.broken_image_outlined, color: Colors.white70, size: 56),
      ),
      cacheWidth: 2048,
    );
  }

  Widget _thumbnail(int index, {required bool active}) {
    final url = _urlAt(index);
    final diameter = active ? 57.0 : 49.0;
    return Semantics(
      label: 'Open gallery photo ${index + 1} of ${widget.items.length}',
      selected: active,
      button: true,
      child: GestureDetector(
        onTap: () => _goToPhoto(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 230),
          width: diameter,
          height: diameter,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: active ? const Color(0xFF42E6C3) : Colors.white54,
              width: active ? 2.4 : 1.1,
            ),
            boxShadow: active
                ? const [BoxShadow(color: Color(0x7742E6C3), blurRadius: 12)]
                : null,
            color: const Color(0xFF24152F),
          ),
          child: ClipOval(
            child: url.isEmpty
                ? const Icon(Icons.person_outline, color: Colors.white70)
                : SizedBox.expand(
                    child: Transform.scale(
                      // Only the small round preview is face-focused. The main
                      // image stays uncropped with BoxFit.contain.
                      scale: 1.4,
                      alignment: Alignment.topCenter,
                      child: ccImageNetwork(
                        url,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        cacheWidth: 200,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _curvedThumbnailNavigation() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // Five thumbnails follow the curved arc. On narrow displays the
        // spacing contracts rather than placing a thumbnail off-screen.
        final step = ((width - 60) / 4).clamp(48.0, 75.0).toDouble();
        final visible = <Widget>[];
        for (var distance = -2; distance <= 2; distance++) {
          final index = _index + distance;
          if (index < 0 || index >= widget.items.length) continue;
          final active = distance == 0;
          final diameter = active ? 57.0 : 49.0;
          final verticalOffset = distance.abs() == 0
              ? 9.0
              : distance.abs() == 1
                  ? 28.0
                  : 50.0;
          visible.add(Positioned(
            left: (width - diameter) / 2 + distance * step,
            top: verticalOffset,
            child: _thumbnail(index, active: active),
          ));
        }
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          // Detect both slow and fast swipes in the thumbnail strip.
          // The thumbnails' tap recognizers remain usable; the drag
          // recognizer wins when the finger actually moves horizontally.
          onHorizontalDragStart: (_) => _thumbnailDragDistance = 0,
          onHorizontalDragUpdate: (details) =>
              _thumbnailDragDistance += details.delta.dx,
          onHorizontalDragEnd: _onThumbnailSwipeEnd,
          onHorizontalDragCancel: () => _thumbnailDragDistance = 0,
          child: SizedBox(
            height: 162,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Two stacked curved overlays, as in the approved gallery
                // reference. Paint these BEFORE the thumbnails so the photo
                // previews stay vivid and remain fully interactive.
                // Outer charcoal arc: the background photo remains visible.
                Positioned.fill(
                  top: 12,
                  child: IgnorePointer(
                    child: ClipPath(
                      clipper: _CinematicGalleryDomeClipper(),
                      child: const ColoredBox(color: Color(0x77000000)),
                    ),
                  ),
                ),
                // Inner near-black curved panel: 90% opacity, not 90%
                // transparency, for a rich cinematic label backdrop.
                Positioned.fill(
                  top: 70,
                  child: IgnorePointer(
                    child: ClipPath(
                      clipper: _CinematicGalleryDomeClipper(),
                      child: const ColoredBox(color: Color(0xE6000000)),
                    ),
                  ),
                ),
                ...visible,
                const Positioned(
                  bottom: 22,
                  left: 0,
                  right: 0,
                  child: Text(
                    'Gallery',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      letterSpacing: 0.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 3,
                  child: Text(
                    '${_index + 1} / ${widget.items.length}',
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Dialog.fullscreen(
      backgroundColor: const Color(0xFF100E16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // PageView owns horizontal photo navigation; the photo is letterboxed
          // where needed to preserve its full original composition.
          PageView.builder(
            controller: _pageController,
            itemCount: widget.items.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) => Container(
              color: const Color(0xFF100E16),
              alignment: Alignment.center,
              child: _photo(index),
            ),
          ),
          Positioned(
            top: safeTop + 12,
            left: 16,
            child: Material(
              color: const Color(0xAA100E16),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Back to profile gallery',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_ios_new,
                    color: Colors.white, size: 20),
              ),
            ),
          ),
          Positioned(
            top: safeTop + 12,
            right: 16,
            child: Material(
              color: const Color(0xAA100E16),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Close gallery',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, color: Colors.white, size: 23),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: safeBottom,
            child: _curvedThumbnailNavigation(),
          ),
        ],
      ),
    );
  }
}

class _CinematicGalleryDomeClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, size.height * 0.55)
      ..quadraticBezierTo(
          size.width / 2, -size.height * 0.35, size.width, size.height * 0.55)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant _CinematicGalleryDomeClipper oldClipper) => false;
}

/// Full-screen player for a public portfolio video. Unlike the profile editor,
/// this deliberately does not attach private-media authorization headers.
class _PublicPortfolioVideoPlayer extends StatefulWidget {
  const _PublicPortfolioVideoPlayer({
    required this.url,
    required this.title,
    required this.ownerId,
    required this.recordId,
    required this.kind,
  });

  final String url;
  final String title;
  final String ownerId;
  final String recordId;
  final String kind;

  @override
  State<_PublicPortfolioVideoPlayer> createState() =>
      _PublicPortfolioVideoPlayerState();
}

class _PublicPortfolioVideoPlayerState
    extends State<_PublicPortfolioVideoPlayer> {
  VideoPlayerController? _controller;
  String? _error;
  bool _showControls = true;
  bool _seeking = false;
  double _seekValue = 0;
  int _hlsGeneration = 0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final generation = ++_hlsGeneration;
    VideoPlayerController? candidate;
    try {
      // Showreel is HLS-only. Other legacy portfolio media keeps its
      // previous preview behavior until a matching HLS record exists.
      final uri = widget.kind == 'showreel'
          ? await _ccV4ProfileHlsTicket(
              ownerId: widget.ownerId,
              recordId: widget.recordId,
              kind: 'showreel')
          : Uri.tryParse(widget.url);
      if (!mounted || generation != _hlsGeneration) return;
      if (uri == null ||
          !uri.hasAuthority ||
          !['http', 'https'].contains(uri.scheme)) {
        throw const FormatException('Invalid public media URL.');
      }
      final controller = VideoPlayerController.networkUrl(uri,
          formatHint: widget.kind == 'showreel' ? VideoFormat.hls : null);
      candidate = controller;
      await controller.initialize().timeout(const Duration(seconds: 30));
      if (!mounted || generation != _hlsGeneration) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      await controller.setLooping(false);
      if (!mounted || generation != _hlsGeneration) return;
      setState(() {});
      await controller.play();
    } catch (error) {
      if (candidate != null && !identical(_controller, candidate)) {
        await candidate.dispose();
      }
      debugPrint('Public HLS video failed: ${error.runtimeType}');
      if (mounted && generation == _hlsGeneration) {
        setState(() => _error = 'Authorized HLS video unavailable.');
      }
    }
  }

  String _duration(Duration duration) {
    final seconds = duration.inSeconds;
    final h = seconds ~/ 3600;
    final m = (seconds ~/ 60) % 60;
    final s = seconds % 60;
    return h > 0
        ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '${seconds ~/ 60}:${s.toString().padLeft(2, '0')}';
  }

  void _onVideoTick() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    ++_hlsGeneration;
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Close video',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: _error != null
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70)),
                        )
                      : controller == null || !controller.value.isInitialized
                          ? const CircularProgressIndicator(
                              color: Color(0xFFD6AE63))
                          : AspectRatio(
                              aspectRatio: controller.value.aspectRatio > 0
                                  ? controller.value.aspectRatio
                                  : 16 / 9,
                              child: GestureDetector(
                                onTap: () => setState(
                                    () => _showControls = !_showControls),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    VideoPlayer(controller),
                                    if (_showControls)
                                      IconButton(
                                        iconSize: 64,
                                        onPressed: () async {
                                          if (controller.value.isPlaying) {
                                            await controller.pause();
                                          } else {
                                            await controller.play();
                                          }
                                          if (mounted) setState(() {});
                                        },
                                        icon: Icon(
                                          controller.value.isPlaying
                                              ? Icons.pause_circle_filled
                                              : Icons.play_circle_fill,
                                          color: Colors.white,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                ),
              ),
              if (_error == null &&
                  controller != null &&
                  controller.value.isInitialized)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Column(
                    children: [
                      Slider(
                        value: _seeking
                            ? _seekValue
                            : controller.value.position.inMilliseconds
                                .toDouble()
                                .clamp(
                                  0.0,
                                  controller.value.duration.inMilliseconds
                                      .toDouble()
                                      .clamp(1.0, double.infinity),
                                )
                                .toDouble(),
                        min: 0,
                        max: controller.value.duration.inMilliseconds > 0
                            ? controller.value.duration.inMilliseconds
                                .toDouble()
                            : 1,
                        onChangeStart: (value) => setState(() {
                          _seeking = true;
                          _seekValue = value;
                        }),
                        onChanged: (value) => setState(() {
                          _seeking = true;
                          _seekValue = value;
                        }),
                        onChangeEnd: (value) async {
                          await controller
                              .seekTo(Duration(milliseconds: value.round()));
                          if (mounted) setState(() => _seeking = false);
                        },
                        activeColor: const Color(0xFFD6AE63),
                        inactiveColor: Colors.white24,
                      ),
                      Row(
                        children: [
                          Text(
                            _duration(_seeking
                                ? Duration(milliseconds: _seekValue.round())
                                : controller.value.position),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                          ),
                          const Spacer(),
                          Text(
                            _duration(controller.value.duration),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                          ),
                          IconButton(
                            tooltip:
                                controller.value.volume > 0 ? 'Mute' : 'Unmute',
                            onPressed: () => controller
                                .setVolume(controller.value.volume > 0 ? 0 : 1),
                            icon: Icon(
                              controller.value.volume > 0
                                  ? Icons.volume_up_rounded
                                  : Icons.volume_off_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class SegregatedFollowersSheet extends StatefulWidget {
  final String ownerId;
  final ValueChanged<Map<String, dynamic>> onOpenProfile;

  const SegregatedFollowersSheet({
    super.key,
    required this.ownerId,
    required this.onOpenProfile,
  });

  @override
  State<SegregatedFollowersSheet> createState() => _SegregatedFollowersSheetState();
}

class _SegregatedFollowersSheetState extends State<SegregatedFollowersSheet> {
  late Future<Map<String, List<Map<String, dynamic>>>> _future;

  @override
  void initState() {
    super.initState();
    _future = cineRepo.fetchSegregatedFollowers(widget.ownerId);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 14,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white30,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.people_outline, color: Color(0xFFD6AE63), size: 22),
              const SizedBox(width: 8),
              const Text(
                'Followers by Craft',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white70),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FutureBuilder<Map<String, List<Map<String, dynamic>>>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  height: 160,
                  child: Center(
                    child: CircularProgressIndicator(color: Color(0xFF8B20F5)),
                  ),
                );
              }
              final data = snapshot.data ?? {};
              if (data.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  alignment: Alignment.center,
                  child: const Text(
                    'No followers found for this profile yet.',
                    style: TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                );
              }

              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.55,
                ),
                child: ListView(
                  shrinkWrap: true,
                  children: data.entries.map((entry) {
                    final craftName = entry.key;
                    final members = entry.value;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF15101E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2B223B)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.theater_comedy, color: Color(0xFF8B20F5), size: 18),
                              const SizedBox(width: 8),
                              Text(
                                craftName,
                                style: const TextStyle(
                                  color: Color(0xFFD6AE63),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF231634),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${members.length}',
                                  style: const TextStyle(
                                    color: Color(0xFFCA9BF5),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...members.map((person) {
                            final name = (person['display_name'] ??
                                    person['full_name'] ??
                                    'Professional')
                                .toString()
                                .trim();
                            final craftDisplay =
                                (person['craft_display'] ?? craftName).toString().trim();
                            final location = (person['city_name'] ??
                                    [person['city'], person['state'], person['country']]
                                        .where((part) => part != null && part.toString().trim().isNotEmpty)
                                        .join(', '))
                                .toString()
                                .trim();
                            final photoUrl =
                                (person['profile_photo_url'] ?? '').toString().trim();
                            final initials = name.isNotEmpty ? name[0].toUpperCase() : 'P';

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 27,
                                    backgroundColor: const Color(0xFF282033),
                                    child: ClipOval(
                                      child: photoUrl.isEmpty
                                          ? Center(
                                              child: Text(
                                                initials,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 22,
                                                ),
                                              ),
                                            )
                                          : ccImageNetwork(
                                              photoUrl,
                                              width: 54,
                                              height: 54,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => Center(
                                                child: Text(
                                                  initials,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 22,
                                                  ),
                                                ),
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (craftDisplay.isNotEmpty)
                                          Text(
                                            craftDisplay,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFFCA9BF5),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        if (location.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            location,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => widget.onOpenProfile(person),
                                    child: const Text(
                                      'View Profile',
                                      style: TextStyle(
                                        color: Color(0xFFCA9BF5),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class DirectMessagingSheet extends StatefulWidget {
  final String targetUserId;
  final String targetUserName;
  final String targetCraft;
  final String targetLocation;
  final String? targetPhotoUrl;

  const DirectMessagingSheet({
    super.key,
    required this.targetUserId,
    required this.targetUserName,
    required this.targetCraft,
    this.targetLocation = '',
    this.targetPhotoUrl,
  });

  @override
  State<DirectMessagingSheet> createState() => _DirectMessagingSheetState();
}

class _DirectMessagingSheetState extends State<DirectMessagingSheet> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;
  List<Map<String, dynamic>> _messages = [];
  bool _loadingThread = true;
  RealtimeChannel? _messageChannel;
  RealtimeChannel? _notificationChannel;

  final List<String> _quickTemplates = const [
    'Hi, I saw your profile on Cine Connect!',
    'Interested in collaborating on a project.',
    'Checking your availability for an upcoming shoot.',
    'Love your work on Cine Connect!',
  ];

  @override
  void initState() {
    super.initState();
    FcmPushService.instance.setActiveConversation(widget.targetUserId);
    _loadMessages();
    _subscribeToConversation();
  }

  void _subscribeToConversation() {
    final client = Supabase.instance.client;
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null || widget.targetUserId.isEmpty) return;

    _messageChannel = client
        .channel('direct-messages-$currentUserId-${widget.targetUserId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'user_messages',
          callback: (payload) {
            final row = Map<String, dynamic>.from(payload.newRecord);
            final senderId = (row['sender_id'] ?? '').toString();
            final receiverId = (row['receiver_id'] ?? '').toString();
            final belongsToConversation =
                (senderId == currentUserId && receiverId == widget.targetUserId) ||
                (senderId == widget.targetUserId && receiverId == currentUserId);
            if (!belongsToConversation || !mounted) return;

            final messageId = (row['id'] ?? '').toString();
            setState(() {
              final existingIndex = _messages.indexWhere(
                (m) => messageId.isNotEmpty &&
                    (m['id'] ?? '').toString() == messageId,
              );
              if (existingIndex >= 0) return;

              // Replace a matching optimistic sender bubble instead of duplicating it.
              final optimisticIndex = _messages.indexWhere((m) {
                final noDatabaseId = (m['id'] ?? '').toString().isEmpty;
                final sameSender = (m['sender_id'] ?? '').toString() == senderId;
                final sameText = (m['message_text'] ?? '').toString() ==
                    (row['message_text'] ?? '').toString();
                final createdAt =
                    DateTime.tryParse((m['created_at'] ?? '').toString());
                final recent = createdAt != null &&
                    DateTime.now().toUtc()
                        .difference(createdAt.toUtc())
                        .inSeconds
                        .abs() < 30;
                return noDatabaseId && sameSender && sameText && recent;
              });

              if (optimisticIndex >= 0) {
                _messages[optimisticIndex] = row;
              } else {
                _messages.add(row);
              }
              _messages.sort((a, b) {
                final aTime = DateTime.tryParse((a['created_at'] ?? '').toString()) ??
                    DateTime(2000);
                final bTime = DateTime.tryParse((b['created_at'] ?? '').toString()) ??
                    DateTime(2000);
                return aTime.compareTo(bTime);
              });
            });
            _scrollToBottom();
            if (senderId == widget.targetUserId && receiverId == currentUserId) {
              unawaited(
                cineRepo.markDirectMessagesRead(targetUserId: widget.targetUserId),
              );
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'user_messages',
          callback: (payload) {
            final row = Map<String, dynamic>.from(payload.newRecord);
            final senderId = (row['sender_id'] ?? '').toString();
            final receiverId = (row['receiver_id'] ?? '').toString();
            if (!mounted ||
                senderId != currentUserId ||
                receiverId != widget.targetUserId) {
              return;
            }

            final messageId = (row['id'] ?? '').toString();
            if (messageId.isEmpty) return;

            final isRead = row['is_read'] == true;
            setState(() {
              final messageIndex = _messages.indexWhere(
                (message) => (message['id'] ?? '').toString() == messageId,
              );
              if (messageIndex < 0) return;
              _messages[messageIndex] = {
                ..._messages[messageIndex],
                'is_read': isRead,
              };
            });
          },
        )
        .subscribe();

    // Push delivery creates cc_notifications asynchronously.
    // Listen for late notification inserts while this conversation is open,
    // then mark only the notification linked to an incoming message from this
    // conversation's peer as read.
    _notificationChannel = client
        .channel('direct-message-notifications-$currentUserId-${widget.targetUserId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'cc_notifications',
          callback: (payload) async {
            final notification = Map<String, dynamic>.from(payload.newRecord);
            if (!mounted ||
                (notification['recipient_id'] ?? '').toString() != currentUserId ||
                (notification['notification_type'] ?? '').toString() != 'message') {
              return;
            }
            final messageId = (notification['message_id'] ?? '').toString();
            if (messageId.isEmpty) return;
            try {
              final message = await client
                  .from('user_messages')
                  .select('sender_id,receiver_id')
                  .eq('id', messageId)
                  .maybeSingle();
              if (!mounted || message == null) return;
              final senderId = (message['sender_id'] ?? '').toString();
              final receiverId = (message['receiver_id'] ?? '').toString();
              if (senderId == widget.targetUserId && receiverId == currentUserId) {
                await cineRepo.markDirectMessageNotificationRead(messageId: messageId);
              }
            } catch (e) {
              debugPrint('Open-chat notification sync failed: ${e.runtimeType}');
            }
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    FcmPushService.instance.clearActiveConversation(widget.targetUserId);
    final channel = _messageChannel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    final notificationChannel = _notificationChannel;
    if (notificationChannel != null) {
      unawaited(Supabase.instance.client.removeChannel(notificationChannel));
    }
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    final msgs = await cineRepo.fetchDirectMessages(targetUserId: widget.targetUserId);
    await cineRepo.markDirectMessagesRead(targetUserId: widget.targetUserId);
    final currentUserId = Supabase.instance.client.auth.currentUser?.id ?? '';
    for (final message in msgs) {
      if ((message['receiver_id'] ?? '').toString() == currentUserId) {
        message['is_read'] = true;
      }
    }
    msgs.sort((a, b) {
      final tA = DateTime.tryParse((a['created_at'] ?? '').toString()) ?? DateTime(2000);
      final tB = DateTime.tryParse((b['created_at'] ?? '').toString()) ?? DateTime(2000);
      return tA.compareTo(tB);
    });

    if (mounted) {
      setState(() {
        final knownIds = msgs
            .map((m) => (m['id'] ?? '').toString())
            .where((id) => id.isNotEmpty)
            .toSet();
        for (final liveMessage in _messages) {
          final liveId = (liveMessage['id'] ?? '').toString();
          if (liveId.isNotEmpty && !knownIds.contains(liveId)) {
            msgs.add(liveMessage);
            knownIds.add(liveId);
          }
        }
        msgs.sort((a, b) {
          final aTime = DateTime.tryParse((a['created_at'] ?? '').toString()) ??
              DateTime(2000);
          final bTime = DateTime.tryParse((b['created_at'] ?? '').toString()) ??
              DateTime(2000);
          return aTime.compareTo(bTime);
        });
        _messages = msgs;
        _loadingThread = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage([String? overrideText]) async {
    final text = (overrideText ?? _msgController.text).trim();
    if (text.isEmpty || _sending) return;

    final currentUserId = Supabase.instance.client.auth.currentUser?.id ?? '';

    setState(() {
      _sending = true;
      _messages.add({
        'sender_id': currentUserId,
        'receiver_id': widget.targetUserId,
        'message_text': text,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
    _msgController.clear();
    _scrollToBottom();

    try {
      final success = await cineRepo.sendDirectMessage(
        receiverId: widget.targetUserId,
        messageText: text,
      );

      if (!mounted) return;
      if (!success) {
        CineConnectMessageBox.show(context, message: 'Could not send message. Please check your network connection.', type: CineConnectMessageType.error);
      }
    } catch (e) {
      if (mounted) {
        CineConnectMessageBox.show(context, message: 'Unable to send your message. Please try again.', type: CineConnectMessageType.error);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape || media.size.height < 450;

    return DraggableScrollableSheet(
      initialChildSize: isLandscape ? 0.98 : 0.85,
      minChildSize: isLandscape ? 0.60 : 0.45,
      maxChildSize: 0.98,
      expand: false,
      builder: (context, sheetScrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF100B17),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            left: 14,
            right: 14,
            top: isLandscape ? 6 : 10,
            bottom: media.viewInsets.bottom + media.padding.bottom + (isLandscape ? 6 : 12),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white38,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              SizedBox(height: isLandscape ? 4 : 8),
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: const Color(0xFF282033),
                    radius: isLandscape ? 16 : 22,
                    child: ClipOval(
                      child: (widget.targetPhotoUrl ?? '').trim().isEmpty
                          ? Center(
                              child: Text(
                                widget.targetUserName.isNotEmpty
                                    ? widget.targetUserName[0].toUpperCase()
                                    : 'P',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                          : ccImageNetwork(
                              widget.targetPhotoUrl!,
                              width: isLandscape ? 32 : 44,
                              height: isLandscape ? 32 : 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Center(
                                child: Text(
                                  widget.targetUserName.isNotEmpty
                                      ? widget.targetUserName[0].toUpperCase()
                                      : 'P',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.targetUserName,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isLandscape ? 13.5 : 15,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          [widget.targetCraft, widget.targetLocation]
                              .where((value) => value.trim().isNotEmpty)
                              .join(' · '),
                          style: TextStyle(
                            color: const Color(0xFFCA9BF5),
                            fontSize: isLandscape ? 10.5 : 11.5,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              SizedBox(height: isLandscape ? 4 : 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF15101E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF2B223B)),
                  ),
                  child: _loadingThread
                      ? const Center(
                          child: CircularProgressIndicator(color: Color(0xFF8B20F5)),
                        )
                      : _messages.isEmpty
                          ? const Center(
                              child: Text(
                                'No messages yet. Send a message to start the conversation!',
                                style: TextStyle(color: Colors.white54, fontSize: 12),
                                textAlign: TextAlign.center,
                              ),
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final msg = _messages[index];
                                final currentUserId =
                                    Supabase.instance.client.auth.currentUser?.id ?? '';
                                final isMe =
                                    (msg['sender_id'] ?? '').toString() == currentUserId;
                                final hasPersistedId =
                                    (msg['id'] ?? '').toString().isNotEmpty;
                                final body = (msg['message_text'] ?? '').toString();

                                return Align(
                                  alignment:
                                      isMe ? Alignment.centerRight : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(vertical: 3),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    constraints: BoxConstraints(
                                      maxWidth: MediaQuery.of(context).size.width * 0.78,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isMe
                                          ? const Color(0xFF8B20F5)
                                          : const Color(0xFF282033),
                                      borderRadius: BorderRadius.only(
                                        topLeft: const Radius.circular(12),
                                        topRight: const Radius.circular(12),
                                        bottomLeft: Radius.circular(isMe ? 12 : 2),
                                        bottomRight: Radius.circular(isMe ? 2 : 12),
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: isMe
                                          ? CrossAxisAlignment.end
                                          : CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          body,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        if (isMe && hasPersistedId)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                              right: 1,
                                            ),
                                            child: Icon(
                                              Icons.done_all_rounded,
                                              size: 14,
                                              color: msg['is_read'] == true
                                                  ? const Color(0xFFD6AE63)
                                                  : const Color(0xFFB8B2C2),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                ),
              ),
              if (!isLandscape) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 30,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _quickTemplates.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final template = _quickTemplates[index];
                      return ActionChip(
                        label: Text(
                          template,
                          style: const TextStyle(color: Colors.white, fontSize: 10.5),
                        ),
                        backgroundColor: const Color(0xFF231634),
                        side: const BorderSide(color: Color(0xFF8B20F5)),
                        onPressed: () => _sendMessage(template),
                      );
                    },
                  ),
                ),
              ],
              SizedBox(height: isLandscape ? 4 : 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (value) => _sendMessage(value),
                      autofocus: false,
                      maxLines: isLandscape ? 1 : 2,
                      minLines: 1,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Type your message…',
                        hintStyle:
                            const TextStyle(color: Colors.white38, fontSize: 12.5),
                        filled: true,
                        fillColor: const Color(0xFF1B1126),
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: isLandscape ? 6 : 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF3B2B4B)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF3B2B4B)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF8B20F5)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFF8B20F5),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      padding: EdgeInsets.all(isLandscape ? 6 : 8),
                      constraints: const BoxConstraints(),
                      icon: _sending
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded,
                              color: Colors.white, size: 18),
                      onPressed: _sending ? null : () => _sendMessage(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
