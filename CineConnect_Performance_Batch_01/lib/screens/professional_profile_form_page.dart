import 'package:cine_connect/widgets/cc_signed_image.dart';
import 'dart:convert';
import 'package:cine_connect/features/media/cc_external_showreel.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:uuid/uuid.dart';
import 'package:cine_connect/data/cc_image_optimizer.dart';

import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import '../theme/runtime_theme.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cine_connect/data/cine_repository.dart';
import 'package:cine_connect/widgets/cc_v4_video_poster.dart';
import 'package:cine_connect/data/actor_profile_rules.dart';
import 'package:cine_connect/l10n/app_localizations.dart';
import 'package:cine_connect/l10n/localization_lookup.dart';

/// Formats keyboard DOB entry as DD/MM/YYYY without relying on the platform's
/// locale-dependent Material date-picker text-entry mode.
/// Typing 01122010 (or pasting 01/12/2010) produces 01/12/2010.
class _DobDdMmYyyyFormatter extends TextInputFormatter {
  const _DobDdMmYyyyFormatter();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final limited = digits.length > 8 ? digits.substring(0, 8) : digits;
    final formatted = _format(limited);
    final rawSelection = newValue.selection.baseOffset;
    if (rawSelection < 0) {
      return TextEditingValue(text: formatted,
          selection: TextSelection.collapsed(offset: formatted.length));
    }
    final beforeCaret = newValue.text
        .substring(0, rawSelection.clamp(0, newValue.text.length).toInt())
        .replaceAll(RegExp(r'[^0-9]'), '');
    final digitsBeforeCaret = beforeCaret.length.clamp(0, limited.length).toInt();
    var caret = digitsBeforeCaret;
    if (digitsBeforeCaret > 2 && limited.length > 2) caret++;
    if (digitsBeforeCaret > 4 && limited.length > 4) caret++;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: caret.clamp(0, formatted.length).toInt()),
    );
  }

  static String _format(String d) {
    if (d.length <= 2) return d;
    if (d.length <= 4) return '${d.substring(0, 2)}/${d.substring(2)}';
    return '${d.substring(0, 2)}/${d.substring(2, 4)}/${d.substring(4)}';
  }
}

/// Five-step profile editor; constructor is kept compatible with feature_page.dart.
class ProfessionalProfileFormPage extends StatefulWidget {
  final String craftTitle;
  final String languageCode;
  final bool isEmbedded;
  final VoidCallback? onSaved;

  const ProfessionalProfileFormPage({
    super.key,
    this.craftTitle = 'Actor',
    this.languageCode = 'en',
    this.isEmbedded = false,
    this.onSaved,
  });

  @override
  State<ProfessionalProfileFormPage> createState() =>
      _ProfessionalProfileFormPageState();
}

class _ProfessionalProfileFormPageState
    extends State<ProfessionalProfileFormPage> {
  static const int _maxVideosPerProject = 1;
  static const gold = Color(0xFF8B20F5);
  static const panel = Color(0xFF15121E);
  static const borderColor = Color(0xFF2B223B);
  static const chip = Color(0xFF221A30);
  static const lavender = Color(0xFFC9A5E8);

  final ScrollController _videoScrollController = ScrollController();
  final ScrollController _imageScrollController = ScrollController();
  final List<GlobalKey> _profileSectionKeys =
      List<GlobalKey>.generate(5, (_) => GlobalKey());

  final _repo = cineRepo,
      _picker = ImagePicker(),
      _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> c = {};
  final List<Map<String, dynamic>> credits = [], media = [];
  final Set<String> removedMediaAssetIds = {};
  final Set<String> retiredMediaStorageKeys = {};
  final Map<String, Uint8List> _stagedImagePreviews = {};
  final Map<String, CcOptimizedImage> _ccPendingImages = {};
  final Set<String> _ccUploadedDuringSave = {};
  bool _ccImageChanges = false;
  bool _ccDiscardDialogOpen = false;
  bool _ccSaveConfirmed = false;

  Future<void> _ccStageImage(XFile file, String type) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) throw StateError('Please sign in before selecting images.');
    if (await file.length() > ccMaxInputBytes) {
      throw StateError('Select an original image smaller than 32 MB.');
    }
    final optimized = await compute(ccOptimizeImage, await file.readAsBytes());
    if (!mounted) return;
    if (Supabase.instance.client.auth.currentUser?.id != uid) {
      throw StateError('Account changed. Please reopen the editor.');
    }
    final folder = type == 'photo' ? 'portfolio_photo' : type;
    if (!const {'profile_photo', 'cover_photo', 'portfolio_photo'}.contains(folder)) {
      throw StateError('Unsupported image category.');
    }
    final key = 'user_profile/portfolio/$uid/$folder/${const Uuid().v4()}.${optimized.extension}';
    setState(() {
      if (type == 'profile_photo' || type == 'cover_photo') {
        for (final item in media.where((m) => m['media_type'] == type).toList()) {
          _markMediaForRetirement(item);
        }
        media.removeWhere((m) => m['media_type'] == type);
      }
      _ccPendingImages[key] = optimized;
      _stagedImagePreviews[key] = optimized.bytes;
      _ccImageChanges = true;
      media.add({
        'media_type': folder == 'portfolio_photo' ? 'photo' : folder,
        'asset_id': key, 'storage_key': key,
        'title': folder == 'profile_photo' ? 'Profile photo' : folder == 'cover_photo' ? 'Cover photo' : 'Portfolio photo',
        'sort_order': media.length, 'is_featured': false,
        'visibility': 'private', 'is_staged': true, 'processing_status': 'ready',
      });
    });
  }

  Future<void> _ccUploadPendingImages() async {
    for (final entry in _ccPendingImages.entries.toList()) {
      if (_ccUploadedDuringSave.contains(entry.key)) continue;
      if (Supabase.instance.client.auth.currentUser?.id != _loadedProfileOwnerId) {
        throw StateError('Account changed. Reopen the editor.');
      }
      await _repo.uploadPreparedProfileImage(entry.key, entry.value);
      _ccUploadedDuringSave.add(entry.key);
      stagedMediaKeys.add(entry.key);
    }
  }

  Future<void> _ccConfirmDiscard() async {
    if (saving || uploadingMedia || _ccDiscardDialogOpen || !mounted) return;
    _ccDiscardDialogOpen = true;
    try {
      final discard = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Unsaved Changes'),
        content: Text(_ccUploadedDuringSave.isEmpty
          ? 'Leave without saving? Newly selected images will be discarded.'
          : 'A save was attempted but may not have completed. Leaving discards local edits; cloud objects are retained for safe reconciliation.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Continue Editing')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Discard Changes')),
        ],
      ));
      if (discard == true && mounted) {
        _ccPendingImages.clear();
        _stagedImagePreviews.clear();
        setState(() => _ccImageChanges = false);
        Navigator.of(context).pop();
      }
    } finally { _ccDiscardDialogOpen = false; }
  }
  // Local device-only path. Never send it to Supabase or the media backend.
  // Preview remains available before V4 commit / HLS generation.

  String? _profileMediaOperationId;
  List<Map<String, dynamic>> crafts = [];
  List<Map<String, dynamic>> genderOptions = [];
  List<Map<String, dynamic>> eyeColorOptions = [];
  List<Map<String, dynamic>> hairColorOptions = [];
  List<Map<String, dynamic>> bodyTypeOptions = [];
  List<Map<String, dynamic>> languageOptions = [];
  List<Map<String, dynamic>> experienceTypeOptions = [];
  List<Map<String, dynamic>> contactViaOptions = [];
  List<Map<String, dynamic>> locationMasters = [];
  List<Map<String, dynamic>> baseIndustryOptions = [];
  // Admin-configured, optional multi-select casting attributes.
  // Deliberately use the existing DB spellings (screen_enery,
  // facial_aapearance) to preserve the live schema contract.
  final Map<String, List<Map<String, dynamic>>> _lookPresenceOptions = {};
  final Map<String, Set<String>> _lookPresenceSelected = {
    'overall_look': <String>{},
    'screen_looks': <String>{},
    'screen_energy': <String>{},
    'facial_aapearance': <String>{},
  };

  // Actor-specific fields apply when Actor is the primary OR an additional craft.
  // Resolve by the authoritative craft key/name, not its dropdown position.
  bool get _hasActorCraft {
    final keys = <String>{...selectedCrafts};
    if (primaryCraft != null) keys.add(primaryCraft!);
    return crafts.any((row) {
      final key = '${row['craft_key'] ?? ''}';
      if (!keys.contains(key)) return false;
      final normalizedKey = norm(key);
      final normalizedName = norm('${row['craft_name'] ?? ''}');
      return normalizedKey == 'actor' || normalizedKey == 'actors' ||
          normalizedName == 'actor' || normalizedName == 'actors';
    });
  }

  final Set<String> selectedCrafts = {};
  final Set<String> stagedMediaKeys = {};
  // An explicitly deleted/replaced staged upload must never be committed.
  // Keep it separate from existing published-media retirement.
  final Set<String> discardedStagedKeys = {};
  final Map<String, int> _nextMediaFileSequence = {};
  final Set<String> _reservedMediaFileSequences = {};
  final Set<String> _mandatoryFieldErrors = {};
  final Set<int> _invalidReleaseYearCreditIndexes = {};
  final Map<String, GlobalKey> _mandatoryFieldKeys = {
    'primary_craft': GlobalKey(),
    'date_of_birth': GlobalKey(),
    'city': GlobalKey(),
    'state': GlobalKey(),
    'country': GlobalKey(),
    'gender_identity': GlobalKey(),
    'industry_age_years': GlobalKey(),
    'languages_spoken': GlobalKey(),
    'open_to': GlobalKey(),
    'availability': GlobalKey(),
    'open_to_collaborate': GlobalKey(),
  };
  String? primaryCraft, error;
  String status = 'draft';
  String? _ccMediaServerDate;
  bool _ccMediaLocked(Map<String, dynamic> row) {
    // CC_MEDIA_R5: portfolio images have no update-date restriction.
    if (row['media_type'] == 'photo' || row['media_category'] == 'portfolio_photo') return false;
    final date = row['media_unlock_date']?.toString() ?? '';
    if (date.isEmpty) return false;
    final server = _ccMediaServerDate;
    return server == null || server.length != 10 || date.compareTo(server) > 0;
  }
  Widget _ccMediaUnlockLabel(Map<String, dynamic> row) {
    if (row['media_type'] == 'photo' || row['media_category'] == 'portfolio_photo') return const SizedBox.shrink();
    final date = row['media_unlock_date']?.toString() ?? '';
    if (date.isEmpty) return const SizedBox.shrink();
    return Text('${_ccMediaLocked(row) ? 'Update locked until' : 'Update unlocked since'} $date',
      maxLines: 1, overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: Colors.white70, fontSize: 10));
  }
  // R7/R9: Video status belongs to the media card, not the section header.
  Widget _ccVideoUnlockStatusLabel(Map<String, dynamic> row) {
    final date = row['media_unlock_date']?.toString() ?? '';
    if (date.isEmpty) return const SizedBox.shrink();
    final locked = _ccMediaLocked(row);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '${locked ? 'Update locked until' : 'Update unlocked since'} $date',
        softWrap: true,
        style: TextStyle(
          color: locked ? Colors.redAccent : Colors.greenAccent,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
  int? _loadedEditRevision; // null only when editor loaded a nonexistent profile
  String? _loadedProfileOwnerId;
  bool _publicationEdited = false;
  int step = 0;
  bool _profileAccordionCollapsed = true;
  bool loading = true, saving = false, uploadingMedia = false;
  bool _ccPhotoOrderDirty = false;
  final titles = const [
    'Basic Profile',
    'About You',
    'Portfolio',
    'Filmography',
    'Connect With Me'
  ];

  String tx(String key, String fallback) =>
      AppLocalizations.of(context).text(key, fallback);
  TextEditingController ctrl(String key, [String initial = '']) =>
      c.putIfAbsent(key, () => TextEditingController(text: initial));
  @override
  void initState() {
    super.initState();
    for (final k in [
      'full_name',
      'display_name',
      'headline',
      'biography',
      'city',
      'state',
      'country',
      'union_card',
      'base_film_industry',
      'date_of_birth',
      'open_to_collaborate',
      'gender_identity',
      'height_cm',
      'industry_age_years',
      'eye_color',
      'hair_color',
      'body_type',
      'languages_spoken',
      'accents',
      'skills',
      'talents',
      'training_summary',
      'representation_name',
      'representation_email',
      'representation_phone',
      'contact_preference',
      'social_instagram',
      'social_youtube',
      'social_website',
      'social_imdb',
      'social_wikipedia'
    ]) ctrl(k, '');
    addCredit();
    load();
  }

  @override
  void dispose() {
    _ccPendingImages.clear();
    _stagedImagePreviews.clear();
    for (final v in c.values) {
      v.dispose();
    }
    for (final row in credits) {
      for (final v in row.values) {
        if (v is TextEditingController) v.dispose();
      }
    }
    _videoScrollController.dispose();
    _imageScrollController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? asMap(dynamic v) {
    if (v is Map) return Map<String, dynamic>.from(v);
    if (v is List && v.isNotEmpty && v.first is Map)
      return Map<String, dynamic>.from(v.first as Map);
    return null;
  }

  List<Map<String, dynamic>> asMaps(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];
  List<String> split(String v) => v
      .split(RegExp(r'[,\n]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();
  String norm(String s) => s
      .toLowerCase()
      .replaceAll('&', 'and')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  DateTime? _parseDateOfBirth(String raw) {
    final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(raw.trim());
    if (match == null) return null;
    final day = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final year = int.tryParse(match.group(3)!);
    if (day == null || month == null || year == null) return null;

    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    if (date.isAfter(DateTime.now()) || year < 1930) return null;
    return date;
  }

  String _dateOfBirthDisplayValue(String raw) {
    final current = raw.trim();
    if (_parseDateOfBirth(current) != null) return current;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(current);
    if (match == null) return current;
    return '${match.group(3)}/${match.group(2)}/${match.group(1)}';
  }

  String? _dateOfBirthForStorage() {
    final value = _parseDateOfBirth(ctrl('date_of_birth').text);
    if (value == null) return null;
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }

  List<String> _missingRequiredProfileFields() {
    final missing = <String>[];
    if (primaryCraft == null || primaryCraft!.trim().isEmpty) {
      missing.add('primary_craft');
    }
    final dob = ctrl('date_of_birth').text.trim();
    if (dob.isEmpty) {
      missing.add('date_of_birth');
    } else if (_parseDateOfBirth(dob) == null) {
      missing.add('date_of_birth');
    }
    if (ctrl('city').text.trim().isEmpty) missing.add('city');
    if (ctrl('state').text.trim().isEmpty) missing.add('state');
    if (ctrl('country').text.trim().isEmpty) missing.add('country');
    if (ctrl('gender_identity').text.trim().isEmpty) {
      missing.add('gender_identity');
    }
    if (ctrl('industry_age_years').text.trim().isEmpty) {
      missing.add('industry_age_years');
    }
    if (split(ctrl('languages_spoken').text).isEmpty) {
      missing.add('languages_spoken');
    }
    if (split(ctrl('open_to').text).isEmpty) missing.add('open_to');
    if (ctrl('availability').text.trim().isEmpty) {
      missing.add('availability');
    }
    final collaboration = ctrl('open_to_collaborate').text.trim();
    if (collaboration != 'true' && collaboration != 'false') {
      missing.add('open_to_collaborate');
    }
    return missing;
  }

  String _requiredFieldLabel(String key) {
    switch (key) {
      case 'primary_craft':
        return 'Primary craft';
      case 'date_of_birth':
        return 'Date of birth (DD/MM/YYYY)';
      case 'city':
        return 'City';
      case 'state':
        return 'State';
      case 'country':
        return 'Country';
      case 'gender_identity':
        return 'Gender';
      case 'industry_age_years':
        return 'Industry Age (Years)';
      case 'languages_spoken':
        return 'Language';
      case 'open_to':
        return 'Open to';
      case 'availability':
        return 'Availability';
      case 'open_to_collaborate':
        return 'Open for collaboration';
      default:
        return key;
    }
  }

  int _requiredFieldStep(String key) {
    if (key == 'primary_craft' ||
        key == 'date_of_birth' ||
        key == 'city' ||
        key == 'state' ||
        key == 'country') {
      return 0;
    }
    if (key == 'gender_identity' ||
        key == 'industry_age_years' ||
        key == 'languages_spoken') {
      return 1;
    }
    return 4;
  }

  void _scrollToProfileSection(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index < 0 || index >= _profileSectionKeys.length) return;
      final sectionContext = _profileSectionKeys[index].currentContext;
      if (sectionContext == null) return;
      Scrollable.ensureVisible(
        sectionContext,
        alignment: 0.0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _scrollToRequiredField(String key) {
    final fieldContext = _mandatoryFieldKeys[key]?.currentContext;
    if (fieldContext != null) {
      Scrollable.ensureVisible(
        fieldContext,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        alignment: 0.18,
      );
    }
  }

  Future<void> _showRequiredFieldsDialog(List<String> missing) async {
    final first = missing.first;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        // Allow the title and required-field list to scroll on compact phones,
        // landscape orientation and larger Android text/display settings.
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Colors.redAccent, width: 1.2),
        ),
        title: const Row(children: [
          Icon(Icons.error_outline, color: Colors.redAccent),
          SizedBox(width: 10),
          // A plain Text in this Row overflowed horizontally on narrow devices.
          Expanded(
            child: Text('Complete required details',
                softWrap: true,
                style: TextStyle(color: Colors.white, fontSize: 18)),
          ),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Fill the highlighted fields before saving.',
                style: TextStyle(color: Colors.white70)),
          ),
          const SizedBox(height: 12),
          ...missing.map((key) => Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(children: [
              const Icon(Icons.circle, color: Colors.redAccent, size: 8),
              const SizedBox(width: 9),
              Expanded(
                child: Text(_requiredFieldLabel(key),
                    style: const TextStyle(color: Colors.white)),
              ),
            ]),
          )),
        ]),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (mounted) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _scrollToRequiredField(first));
    }
  }

  Future<bool> _validateRequiredFieldsForStep(int requiredStep) async {
    final missing = _missingRequiredProfileFields()
        .where((key) => _requiredFieldStep(key) == requiredStep)
        .toList();
    if (missing.isNotEmpty) {
      setState(() {
        _mandatoryFieldErrors
          ..clear()
          ..addAll(missing);
        error =
        'Complete the highlighted ${titles[requiredStep]} fields before continuing.';
      });
      await _showRequiredFieldsDialog(missing);
      return false;
    }
    return _formKey.currentState?.validate() ?? false;
  }

  List<int> _invalidReleaseYearCredits() {
    final minimum = 1960;
    final maximum = DateTime.now().year + 3;
    final invalid = <int>[];
    for (var index = 0; index < credits.length; index++) {
      final credit = credits[index];
      final hasTitle =
          (credit['title'] as TextEditingController).text.trim().isNotEmpty;
      final raw = (credit['year'] as TextEditingController).text.trim();
      if (!hasTitle || raw.isEmpty) continue;
      final year = int.tryParse(raw);
      if (!RegExp(r'^\d{4}$').hasMatch(raw) ||
          year == null ||
          year < minimum ||
          year > maximum) {
        invalid.add(index);
      }
    }
    return invalid;
  }

  Future<void> _showReleaseYearDialog() => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: panel,
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Colors.redAccent, width: 1.2),
      ),
      title: const Row(children: [
        Icon(Icons.event_busy_outlined, color: Colors.redAccent),
        SizedBox(width: 10),
        Expanded(
          child: Text('Check release year',
              softWrap: true,
              style: TextStyle(color: Colors.white, fontSize: 18)),
        ),
      ]),
      content: Text(
        'Enter a four-digit release year from 1960 to ${DateTime.now().year + 3}.',
        style: const TextStyle(color: Colors.white70),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: gold,
            foregroundColor: Colors.black,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  /// Returns a short, readable filename that is unique within this user's
  /// category folder. We retain a sequence number because replacing or adding
  /// media must not overwrite an existing file before its database link and
  /// physical-file cleanup have completed.
  String _nextMediaFileName(String category, String extension) {
    int next;
    final storedNext = _nextMediaFileSequence[category];
    if (storedNext == null) {
      var highestExisting = 0;
      final expression =
      RegExp('^${RegExp.escape(category)}_(\\d+)(?:\\..+)?' + r'$');
      for (final item in media) {
        final storageKey = (item['media_storage_key'] ??
            item['storage_key'] ??
            item['asset_id'] ??
            '')
            .toString()
            .trim();
        final filename = storageKey.split('/').last;
        final match = expression.firstMatch(filename);
        final sequence = match == null ? null : int.tryParse(match.group(1)!);
        if (sequence != null && sequence > highestExisting) {
          highestExisting = sequence;
        }
      }
      next = highestExisting + 1;
    } else {
      next = storedNext;
    }

    while (_reservedMediaFileSequences.contains('$category:$next')) {
      next++;
    }
    _reservedMediaFileSequences.add('$category:$next');
    _nextMediaFileSequence[category] = next + 1;
    return '${category}_${next}.$extension';
  }

  String _mediaFilenameLabel(String filename) {
    final stem = filename.contains('.')
        ? filename.substring(0, filename.lastIndexOf('.'))
        : filename;
    return stem.replaceAll('_', ' ').trim();
  }

  Future<String> _ensureProfileMediaOperation() async {
    final current = _profileMediaOperationId;
    if (current != null && current.isNotEmpty) return current;
    final created = await _repo.startProfileMediaOperation();
    _profileMediaOperationId = created;
    return created;
  }

  void _markMediaForRetirement(Map<String, dynamic> item) {
    if (CcExternalShowreel.parse(_mediaStorageKey(item), '') != null) return;
    final key = (item['media_storage_key'] ?? item['storage_key'] ?? '')
        .toString()
        .trim();
    if (_ccPendingImages.remove(key) != null) {
      _stagedImagePreviews.remove(key);
      _ccImageChanges = true;
      if (_ccUploadedDuringSave.contains(key)) discardedStagedKeys.add(key);
      return; // No deletion before confirmed save; uncertain objects retained.
    }
    if (const {'profile_photo', 'cover_photo', 'photo', 'portfolio_photo'}.contains(item['media_type'])) {
      _ccImageChanges = true;
    }
    if (item['is_staged'] == true) {
      if (key.isNotEmpty && stagedMediaKeys.contains(key)) {
        discardedStagedKeys.add(key);
      }
      return; // Never retire a not-yet-published file.
    }
    if (key.contains('/')) retiredMediaStorageKeys.add(key);
    final assetId =
    '${item['asset_id'] ?? item['media_asset_id'] ?? ''}'.trim();
    if (ActorProfileRules.isValidAssetId(assetId))
      removedMediaAssetIds.add(assetId);
  }

  String _optionLabel(Map<String, dynamic> row) => (row['option_label'] ??
      row['display_name'] ??
      row['name'] ??
      row['language_name'] ??
      row['native_name'] ??
      row['label'] ??
      row['option_key'] ??
      row['code'] ??
      '')
      .toString();

  String _optionValue(Map<String, dynamic> row) => (row['option_key'] ??
      row['code'] ??
      row['option_label'] ??
      row['display_name'] ??
      row['name'] ??
      '')
      .toString();

  void _normaliseMasterOptionValue(
      String controllerKey, List<Map<String, dynamic>> options) {
    final savedValue = ctrl(controllerKey).text.trim();
    if (savedValue.isEmpty) return;
    for (final option in options) {
      if (_optionValue(option).toLowerCase() == savedValue.toLowerCase() ||
          _optionLabel(option).toLowerCase() == savedValue.toLowerCase()) {
        ctrl(controllerKey).text = _optionLabel(option);
        return;
      }
    }
  }

  Future<List<Map<String, dynamic>>> _readProfileOptions(String group) async {
    final rows = await Supabase.instance.client
        .from('actor_profile_master_options')
        .select('option_key, option_label, sort_order, is_active')
        .eq('group_key', group)
        .eq('is_active', true)
        .order('sort_order');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _loadDropdownMasters() async {
    final db = Supabase.instance.client;

    Future<List<Map<String, dynamic>>> safeOptions(
        String group,
        ) async {
      try {
        return await _readProfileOptions(group);
      } catch (e, st) {
        debugPrint('Actor profile master options [$group] failed: $e');
        debugPrintStack(stackTrace: st);
        return <Map<String, dynamic>>[];
      }
    }

    Future<List<Map<String, dynamic>>> safeLanguages() async {
      try {
        final rows = await db.from('languages').select('*');
        return List<Map<String, dynamic>>.from(rows);
      } catch (e, st) {
        debugPrint('Actor profile master options [languages] failed: $e');
        debugPrintStack(stackTrace: st);
        return <Map<String, dynamic>>[];
      }
    }

    final results = await Future.wait<List<Map<String, dynamic>>>([
      safeOptions('gender'),
      safeOptions('eye_color'),
      safeOptions('hair_color'),
      safeOptions('body_type'),
      safeOptions('experience_type'),
      safeOptions('overall_look'),
      safeOptions('screen_look'),
      safeOptions('screen_enery'),
      safeOptions('facial_appearance'),
      safeOptions('contact_via'),
      safeLanguages(),
      _repo.loadMasterLocations(),
      _repo.loadBaseIndustries(),
    ]);

    genderOptions = results[0];
    eyeColorOptions = results[1];
    hairColorOptions = results[2];
    bodyTypeOptions = results[3];
    _normaliseMasterOptionValue('gender_identity', genderOptions);
    _normaliseMasterOptionValue('eye_color', eyeColorOptions);
    _normaliseMasterOptionValue('hair_color', hairColorOptions);
    _normaliseMasterOptionValue('body_type', bodyTypeOptions);
    experienceTypeOptions = results[4];
    _lookPresenceOptions['overall_look'] = results[5];
    _lookPresenceOptions['screen_looks'] = results[6];
    _lookPresenceOptions['screen_energy'] = results[7];
    _lookPresenceOptions['facial_aapearance'] = results[8];
    contactViaOptions = results[9];
    languageOptions = results[10];
    locationMasters = results[11];
    baseIndustryOptions = results[12];

    languageOptions.sort(
          (a, b) => _optionLabel(a).toLowerCase().compareTo(
        _optionLabel(b).toLowerCase(),
      ),
    );
  }

  // JSONB values are stored as arrays of the user-facing master labels.
  // Also accept legacy option keys when reloading older profile rows.
  Set<String> _readLookPresenceValues(dynamic raw) {
    dynamic value = raw;
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return <String>{};
      if (trimmed.startsWith('[')) {
        try {
          value = jsonDecode(trimmed);
        } catch (_) {
          value = <String>[trimmed];
        }
      } else {
        value = <String>[trimmed];
      }
    }
    if (value is! List) return <String>{};
    return value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet();
  }

  void _restoreLookPresence(Map<String, dynamic> profile) {
    for (final column in _lookPresenceSelected.keys) {
      final raw = _readLookPresenceValues(profile[column]);
      final options = _lookPresenceOptions[column] ?? const <Map<String, dynamic>>[];
      // Do not discard saved values when an option is disabled/removed in Admin.
      _lookPresenceSelected[column] = raw.map((value) {
        for (final option in options) {
          if (value.toLowerCase() == _optionValue(option).toLowerCase() ||
              value.toLowerCase() == _optionLabel(option).toLowerCase()) {
            return _optionLabel(option);
          }
        }
        return value;
      }).toSet();
    }
  }

  List<String> _lookPresenceJson(String column) =>
      (_lookPresenceSelected[column] ?? <String>{}).toList();

  Future<void> _openLookPresenceDropdown(String column, String label) async {
    final options = _lookPresenceOptions[column] ?? const <Map<String, dynamic>>[];
    if (options.isEmpty || saving) return;
    final chosen = Set<String>.from(_lookPresenceSelected[column] ?? <String>{});
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => AlertDialog(
          backgroundColor: panel,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
            side: const BorderSide(color: borderColor),
          ),
          title: Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 18,
                  fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: double.maxFinite,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.57,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final option = options[index];
                  final value = _optionLabel(option).trim();
                  return CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: gold,
                    checkColor: Colors.black,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(value,
                        softWrap: true,
                        style: const TextStyle(color: Colors.white, fontSize: 14)),
                    value: chosen.contains(value),
                    onChanged: (checked) => updateDialog(() {
                      if (checked == true) {
                        chosen.add(value);
                      } else {
                        chosen.remove(value);
                      }
                    }),
                  );
                },
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
            ),
            TextButton(
              onPressed: () => updateDialog(chosen.clear),
              child: const Text('Clear', style: TextStyle(color: Colors.white70)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: gold, foregroundColor: Colors.black),
              onPressed: () => Navigator.of(dialogContext).pop(chosen),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() => _lookPresenceSelected[column] = result);
  }

  Widget _lookPresenceDropdown(String column, String label) {
    final values = _lookPresenceSelected[column] ?? <String>{};
    final options = _lookPresenceOptions[column] ?? const <Map<String, dynamic>>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: saving || options.isEmpty
            ? null
            : () => _openLookPresenceDropdown(column, label),
        child: InputDecorator(
          decoration: dec(label).copyWith(
            enabled: options.isNotEmpty,
            suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded,
                color: lavender),
          ),
          // Always float the label above the selected-value / placeholder text.
          isEmpty: false,
          child: Text(
            values.isEmpty
                ? (options.isEmpty ? 'Options unavailable' : 'Select $label')
                : values.join(', '),
            softWrap: true,
            style: TextStyle(
              color: values.isEmpty ? Colors.white54 : Colors.white,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _masterDropdown(
      String key, String label, List<Map<String, dynamic>> options,
      {bool allowBlank = true, bool useOptionLabelAsValue = false}) {
    final current = c[key]!.text;
    String optionValue(Map<String, dynamic> row) =>
        useOptionLabelAsValue ? _optionLabel(row) : _optionValue(row);
    final values = options.map(optionValue).where((v) => v.isNotEmpty).toSet();
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: DropdownButtonFormField<String>(
        value: values.contains(current) ? current : null,
        isExpanded: true,
        dropdownColor: RuntimeTheme.dropdownSurface(context,panel),
        iconEnabledColor: RuntimeTheme.dropdownArrow(context),
        style: RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white,fontSize:14)),
        decoration:
        dec(label, hasMandatoryError: _mandatoryFieldErrors.contains(key)),
        items: [
          if (allowBlank)
            const DropdownMenuItem<String>(
              value: '',
              child: Text('Prefer not to say'),
            ),
          ...options.map((row) {
            final value = optionValue(row);
            return DropdownMenuItem<String>(
              value: value,
              child: Text(_optionLabel(row)),
            );
          }),
        ],
        hint: options.isEmpty
            ? const Text(
          'Options unavailable',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        )
            : null,
        onChanged: saving || options.isEmpty
            ? null
            : (value) => setState(() {
          c[key]!.text = value ?? '';
          _mandatoryFieldErrors.remove(key);
        }),
      ),
    );
  }

  Widget _languageSelector() {
    final selected = split(c['languages_spoken']!.text).toSet();
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 7),
          child: Text('Languages spoken *',
              style: TextStyle(color: Colors.white70, fontSize: 13)),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: _mandatoryFieldErrors.contains('languages_spoken')
                  ? Colors.redAccent
                  : borderColor,
              width:
              _mandatoryFieldErrors.contains('languages_spoken') ? 1.6 : 1,
            ),
          ),
          child: Wrap(spacing: 6, runSpacing: 4, children: [
            ...languageOptions
                .where((row) => selected.contains(_optionValue(row)))
                .map((row) => InputChip(
              label: Text(_optionLabel(row)),
              onDeleted: saving
                  ? null
                  : () => setState(() {
                selected.remove(_optionValue(row));
                c['languages_spoken']!.text =
                    selected.join(', ');
              }),
              backgroundColor: gold,
              labelStyle: const TextStyle(
                  color: Colors.black,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
              deleteIconColor: Colors.black,
            )),
            ActionChip(
              avatar: const Icon(Icons.add, size: 16, color: gold),
              label: const Text('Add language'),
              backgroundColor: chip,
              labelStyle: const TextStyle(
                  color: gold, fontSize: 12, fontWeight: FontWeight.w700),
              side: const BorderSide(color: borderColor),
              onPressed: saving
                  ? null
                  : () async {
                final available = languageOptions
                    .where((row) => !selected.contains(_optionValue(row)))
                    .toList();
                final picked = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    backgroundColor: panel,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: borderColor),
                    ),
                    title: const Text('Choose a language',
                        style: TextStyle(color: Colors.white)),
                    content: SizedBox(
                      width: double.maxFinite,
                      child: ListView(
                          shrinkWrap: true,
                          children: available
                              .map((row) => Material(
                            color: Colors.transparent,
                            child: ListTile(
                              title: Text(_optionLabel(row),
                                  style: const TextStyle(
                                      color: Colors.white)),
                              onTap: () =>
                                  Navigator.of(dialogContext)
                                      .pop(row),
                            ),
                          ))
                              .toList()),
                    ),
                  ),
                );
                if (picked != null && mounted) {
                  setState(() {
                    selected.add(_optionValue(picked));
                    c['languages_spoken']!.text = selected.join(', ');
                    _mandatoryFieldErrors.remove('languages_spoken');
                  });
                }
              },
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _craftIconWidget(Map<String, dynamic> row, {double size = 20}) {
    final iconType = row['icon_type']?.toString() ?? 'material';
    final mediaKey = row['media_storage_key']?.toString();
    if (iconType == 'image' && mediaKey != null && mediaKey.isNotEmpty) {
      final url = _repo.mediaUriByKey(mediaKey) ?? '';
      if (url.isNotEmpty) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(size / 2),
          child: ccImageNetwork(

            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                Icon(Icons.movie_filter, size: size, color: gold),
            cacheWidth: 1024,
          ),
        );
      }
    }
    return Icon(Icons.movie_filter_outlined, size: size, color: gold);
  }

  Widget _craftSelector() {
    final otherCrafts =
    crafts.where((r) => '${r['craft_key']}' != primaryCraft).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 7),
          child: Text('Other crafts (optional)',
              style: TextStyle(color: Colors.white70, fontSize: 13)),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: borderColor),
          ),
          child: Wrap(spacing: 6, runSpacing: 4, children: [
            ...otherCrafts
                .where((row) => selectedCrafts.contains('${row['craft_key']}'))
                .map((row) => InputChip(
              avatar: _craftIconWidget(row, size: 18),
              label: Text('${row['craft_name'] ?? row['craft_key']}'),
              onDeleted: saving
                  ? null
                  : () => setState(() {
                selectedCrafts.remove('${row['craft_key']}');
              }),
              backgroundColor: gold,
              labelStyle: const TextStyle(
                  color: Colors.black,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
              deleteIconColor: Colors.black,
            )),
            ActionChip(
              avatar: const Icon(Icons.add, size: 16, color: gold),
              label: const Text('Add craft'),
              backgroundColor: chip,
              labelStyle: const TextStyle(
                  color: gold, fontSize: 12, fontWeight: FontWeight.w700),
              side: const BorderSide(color: borderColor),
              onPressed: saving
                  ? null
                  : () async {
                final available = otherCrafts
                    .where((row) =>
                !selectedCrafts.contains('${row['craft_key']}'))
                    .toList();
                if (available.isEmpty) return;
                final picked = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    backgroundColor: panel,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: borderColor),
                    ),
                    title: const Text('Choose a craft',
                        style: TextStyle(color: Colors.white)),
                    content: SizedBox(
                      width: double.maxFinite,
                      child: ListView(
                        shrinkWrap: true,
                        children: available
                            .map((row) => Material(
                          color: Colors.transparent,
                          child: ListTile(
                            leading:
                            _craftIconWidget(row, size: 28),
                            title: Text(
                                '${row['craft_name'] ?? row['craft_key']}',
                                style: const TextStyle(
                                    color: Colors.white)),
                            onTap: () =>
                                Navigator.pop(dialogContext, row),
                          ),
                        ))
                            .toList(),
                      ),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel')),
                    ],
                  ),
                );
                await Future.delayed(const Duration(milliseconds: 50));
                if (!mounted || picked == null) return;
                setState(() {
                  selectedCrafts.add('${picked['craft_key']}');
                });
              },
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _openToSelector() {
    final options = experienceTypeOptions.isNotEmpty
        ? experienceTypeOptions
        .map((r) => (r['option_label'] ?? r['option_key'] ?? '').toString())
        .where((label) => label.isNotEmpty)
        .toList()
        : ['Films', 'TV', 'WEB', 'Ads'];
    final selected = split(c['open_to']?.text ?? '').toSet();
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 7),
          child: Text('Open to *',
              style: TextStyle(color: Colors.white70, fontSize: 13)),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: _mandatoryFieldErrors.contains('open_to')
                  ? Colors.redAccent
                  : borderColor,
              width: _mandatoryFieldErrors.contains('open_to') ? 1.6 : 1,
            ),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: options.map((opt) {
              final isSelected = selected.contains(opt);
              return FilterChip(
                label: Text(opt),
                selected: isSelected,
                onSelected: saving
                    ? null
                    : (v) => setState(() {
                  if (v) {
                    selected.add(opt);
                  } else {
                    selected.remove(opt);
                  }
                  c
                      .putIfAbsent(
                      'open_to', () => TextEditingController())
                      .text = selected.join(', ');
                  _mandatoryFieldErrors.remove('open_to');
                }),
                backgroundColor: chip,
                selectedColor: gold,
                checkmarkColor: Colors.black,
                side: BorderSide(color: isSelected ? gold : borderColor),
                labelStyle: TextStyle(
                    color: isSelected ? Colors.black : Colors.white,
                    fontSize: 12,
                    fontWeight:
                    isSelected ? FontWeight.w700 : FontWeight.normal),
              );
            }).toList(),
          ),
        ),
      ]),
    );
  }

  Widget _availabilitySelector() {
    final value = c['availability']?.text.trim();
    final current = (value == 'Yes' || value == 'Occupied') ? value : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        selectedItemBuilder: (context) => const [
          Text('Select', maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('Available', maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('Occupied', maxLines: 1, overflow: TextOverflow.ellipsis),
        ],

        value: current,
        dropdownColor: RuntimeTheme.dropdownSurface(context,panel),
        iconEnabledColor: RuntimeTheme.dropdownArrow(context),
        style: RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white,fontSize:14)),
        decoration: dec('Availability *',
            hasMandatoryError: _mandatoryFieldErrors.contains('availability'),
            prefixIcon:
            const Icon(Icons.event_available_outlined, color: gold)),
        items: const [
          DropdownMenuItem(value: '', child: Text('Select availability')),
          DropdownMenuItem(value: 'Yes', child: Text('Yes (Available)')),
          DropdownMenuItem(value: 'Occupied', child: Text('Occupied')),
        ],
        onChanged: saving
            ? null
            : (v) => setState(() {
          c
              .putIfAbsent(
              'availability', () => TextEditingController())
              .text = v ?? '';
          _mandatoryFieldErrors.remove('availability');
        }),
      ),
    );
  }

  // CC v41: use the shared contact_via master; never coerce an unknown
  // saved key to representative/in_app (including legacy or inactive keys).
  Widget _contactPreferenceSelector() {
    final savedRaw = ctrl('contact_preference').text.trim();
    final saved = savedRaw.toLowerCase() == 'agent'
        ? 'representative'
        : savedRaw;
    final options = <String, String>{};
    for (final row in contactViaOptions) {
      final key = (row['option_key'] ?? '').toString().trim();
      final label = (row['option_label'] ?? '').toString().trim();
      if (RegExp(r'^[a-z][a-z0-9_]{0,63}$').hasMatch(key) &&
          label.isNotEmpty) {
        options.putIfAbsent(key, () => label);
      }
    }
    // An inactive/retired key is shown so an unrelated edit never overwrites it.
    if (saved.isNotEmpty && !options.containsKey(saved)) {
      options[saved] = 'Saved preference ($saved)';
    }
    final selected = options.containsKey(saved) ? saved : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      DropdownButtonFormField<String>(
        isExpanded: true,
        value: selected,
        dropdownColor: RuntimeTheme.dropdownSurface(context,panel),
        iconEnabledColor: RuntimeTheme.dropdownArrow(context),
        style: RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white,fontSize:14)),
        decoration: dec('How should industry professionals contact you?'),
        hint: const Text('Select contact method'),
        items: options.entries
            .map((entry) => DropdownMenuItem<String>(
                value: entry.key, child: Text(entry.value,
                  overflow: TextOverflow.ellipsis)))
            .toList(),
        onChanged: saving || options.isEmpty
            ? null
            : (value) => setState(() {
                if (value != null) ctrl('contact_preference').text = value;
              }),
      ),
      if (contactViaOptions.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Contact methods are unavailable. Reopen the profile to retry.',
              style: TextStyle(color: Colors.amber, fontSize: 12)),
        ),
    ]);
  }


  Future<void> load() async {
    try {
      _loadedProfileOwnerId = null;
      final ownerId = Supabase.instance.client.auth.currentUser?.id;
      if (ownerId == null) {
        throw StateError('Please sign in before creating a professional profile.');
      }
      await _loadDropdownMasters();
      final result = await Future.wait<dynamic>(
          [_repo.activeCrafts(), _repo.loadActorProfile()]);
      crafts = List<Map<String, dynamic>>.from(result[0] as List);
      final p = result[1] as Map<String, dynamic>?;
      if (Supabase.instance.client.auth.currentUser?.id != ownerId) {
        throw StateError('Account changed. Reopen your profile.');
      }
      _ccMediaServerDate = p?['media_server_date']?.toString();
      _loadedEditRevision = p == null ? null : (p['edit_revision'] as num).toInt();
      _publicationEdited = false;
      status = 'draft';
      if (p != null) {
        _restoreLookPresence(p);
        for (final k in [
          'full_name',
          'display_name',
          'headline',
          'biography',
          'city',
          'state',
          'country',
          'union_card',
          'date_of_birth'
        ]) {
          final value = (p[k] ?? '').toString();
          ctrl(k).text =
          k == 'date_of_birth' ? _dateOfBirthDisplayValue(value) : value;
        }
        ctrl('base_film_industry').text =
            (p['base_industry'] ?? p['base_film_industry'] ?? '').toString();
        ctrl('open_to_collaborate').text = p['open_to_collaborate'] is bool
            ? (p['open_to_collaborate'] == true ? 'true' : 'false')
            : '';
        status = (p['profile_status'] ?? 'draft').toString();
        for (final r in asMaps(p['professional_profile_crafts'])) {
          final k = r['craft_key']?.toString();
          if (k != null) selectedCrafts.add(k);
        }
        final primaryRow = asMaps(p['professional_profile_crafts'])
            .where((r) => r['is_primary'] == true)
            .toList();
        primaryCraft = primaryRow.isNotEmpty
            ? '${primaryRow.first['craft_key']}'
            : (selectedCrafts.isEmpty ? null : selectedCrafts.first);
        final a =
            p; // All detail columns (gender_identity, height_cm, eye_color, hair_color, body_type, languages_spoken, etc.) are stored directly in professional_profiles
        for (final k in [
          'gender_identity',
          'height_cm',
          'industry_age_years',
          'eye_color',
          'hair_color',
          'body_type',
          'training_summary',
          'languages_spoken',
          'accents',
          'skills',
          'talents',
          'social_instagram',
          'social_youtube',
          'social_website',
          'social_imdb',
          'social_wikipedia',
          'open_to',
          'availability'
        ]) {
          final v = k == 'industry_age_years'
              ? (a['acting_age_range'] ?? a['industry_age_years'])
              : a[k];
          ctrl(k).text = v is List ? v.join(', ') : (v ?? '').toString();
        }
        _normaliseMasterOptionValue('gender_identity', genderOptions);
        _normaliseMasterOptionValue('eye_color', eyeColorOptions);
        _normaliseMasterOptionValue('hair_color', hairColorOptions);
        _normaliseMasterOptionValue('body_type', bodyTypeOptions);
        final pc = asMap(p['professional_private_contact']);
        if (pc != null)
          for (final k in [
            'representation_name',
            'representation_email',
            'representation_phone',
            'contact_preference'
          ]) ctrl(k).text = (pc[k] ?? '').toString();
        // Profile and cover photos belong to columns on professional_profiles,
        // not to professional_portfolio_media. Older versions accidentally
        // saved them in both places, which makes a later save submit the same
        // (user_id, media_storage_key) twice. Ignore those legacy link rows;
        // saveActorProfile will remove them from the portfolio table.
        final profileImageKeys = <String>{
          p['profile_photo_asset_id']?.toString().trim() ?? '',
          p['cover_photo_asset_id']?.toString().trim() ?? '',
        }..remove('');
        final loadedPortfolioKeys = <String>{};
        media.addAll(asMaps(p['professional_portfolio_media']).where((item) {
          final storageKey = (item['media_storage_key'] ??
              item['storage_key'] ??
              item['asset_id'] ??
              '')
              .toString()
              .trim();
          return !profileImageKeys.contains(storageKey) &&
              (storageKey.isEmpty || loadedPortfolioKeys.add(storageKey));
        }));
        if (p['profile_photo_asset_id'] != null &&
            p['profile_photo_asset_id'].toString().isNotEmpty) {
          media.removeWhere((item) => item['media_type'] == 'profile_photo');
          media.add({
            'media_type': 'profile_photo',
            'asset_id': p['profile_photo_asset_id'],
            'storage_key': p['profile_photo_asset_id'],
          });
        }
        if (p['cover_photo_asset_id'] != null &&
            p['cover_photo_asset_id'].toString().isNotEmpty) {
          media.removeWhere((item) => item['media_type'] == 'cover_photo');
          media.add({
            'media_type': 'cover_photo',
            'asset_id': p['cover_photo_asset_id'],
            'storage_key': p['cover_photo_asset_id'],
          });
        }
        final ex = asMaps(p['professional_experience_entries']);
        if (ex.isNotEmpty) {
          for (final r in credits) {
            for (final v in r.values) {
              if (v is TextEditingController) v.dispose();
            }
          }
          credits.clear();
          for (var i = 0; i < ex.length; i++) {
            final r = ex[i];
            final linkedKeys = <String>[];
            final rawKey = (r['media_storage_key'] ?? r['media_asset_id'])
                ?.toString()
                .trim();
            if (rawKey != null && rawKey.isNotEmpty) {
              linkedKeys.add(rawKey);
              // Project videos are intentionally stored only on their
              // filmography row. Rebuild their editor card from that key so
              // Dashboard-created videos and newly saved Flutter videos both
              // remain visible after the form is reopened.
              final alreadyLoaded = media.any((item) {
                final itemKey = (item['media_storage_key'] ??
                    item['storage_key'] ??
                    item['asset_id'] ??
                    '')
                    .toString()
                    .trim();
                return itemKey == rawKey && item['credit_index'] == i;
              });
              if (!alreadyLoaded && CcExternalShowreel.parse(rawKey, '') == null) {
                media.add({
                  'media_type': 'video',
                  'asset_id': rawKey,
                  'storage_key': rawKey,
                  'media_storage_key': rawKey,
                  // Storage keys are transport identifiers, never user-facing
                  // labels in the Flutter application.
                  'title': (r['title']?.toString().trim().isNotEmpty ?? false)
                      ? r['title'].toString().trim()
                      : 'Project video',
                  'credit_index': i,
                  'media_unlock_date': r['media_unlock_date'],
                  'processing_status': 'ready',
                });
              }
            }


            credits.add({
              'id': r['id'],
              'media_unlock_date': r['media_unlock_date'],
              'entry_type': r['entry_type'] ??
                  (experienceTypeOptions.isNotEmpty
                      ? _optionValue(experienceTypeOptions.first)
                      : 'film'),
              'title': TextEditingController(text: '${r['title'] ?? ''}'),
              'organization': TextEditingController(
                  text: '${r['production_or_organization'] ?? ''}'),
              'role': TextEditingController(
                  text: '${r['role_or_description'] ?? ''}'),
              'year': TextEditingController(text: '${r['release_year'] ?? ''}'),
              'award': TextEditingController(text: '${r['award'] ?? ''}'),
              'media_storage_key':
              linkedKeys.isNotEmpty ? linkedKeys.first : null,
              'media_asset_id': linkedKeys.isNotEmpty ? linkedKeys.first : null,
              'media_asset_ids': linkedKeys,
            });
          }
        }
      }
      if (experienceTypeOptions.isNotEmpty) {
        final validTypes = experienceTypeOptions.map(_optionValue).toSet();
        for (final row in credits) {
          if (!validTypes.contains(row['entry_type']))
            row['entry_type'] = _optionValue(experienceTypeOptions.first);
        }
      }
      if (primaryCraft == null) {
        final wanted = norm(widget.craftTitle);
        for (final r in crafts) {
          final n = norm('${r['craft_name'] ?? ''}');
          if (n == wanted ||
              (wanted == 'actors' &&
                  {'actor', 'actors', 'acting'}.contains(n))) {
            primaryCraft = '${r['craft_key']}';
            break;
          }
        }
      }
      primaryCraft ??= crafts.isEmpty ? null : '${crafts.first['craft_key']}';
      if (primaryCraft != null) selectedCrafts.add(primaryCraft!);
      _loadedProfileOwnerId = ownerId;
      if (mounted) setState(() => loading = false);
    } catch (e) {
      if (mounted)
        setState(() {
          error = '$e';
          loading = false;
        });
    }
  }

  void addCredit() => credits.add({
    'entry_type': experienceTypeOptions.isNotEmpty
        ? _optionValue(experienceTypeOptions.first)
        : 'film',
    'title': TextEditingController(),
    'organization': TextEditingController(),
    'role': TextEditingController(),
    'year': TextEditingController(),
    'award': TextEditingController(),
    'media_asset_id': null,
  });

  void _watchVideoProcessing(String assetId) {
    Future<void>(() async {
      for (var attempt = 0; attempt < 180; attempt++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted) return;
        try {
          final status = await _repo.actorPortfolioMediaStatus(assetId);
          if (!mounted) return;
          setState(() {
            for (final item in media) {
              if ('${item['asset_id'] ?? ''}' == assetId)
                item['processing_status'] = status;
            }
          });
          if (status == 'ready' || status == 'failed' || status == 'deleted')
            return;
        } catch (_) {
          // Temporary network failures are retried; never expose media publicly.
        }
      }
    });
  }

  /// Remove the currently selected showreel from the editor. The existing
  /// profile Save flow persists the change and cleans up its stored media.
  Future<void> _confirmDeleteShowreel(Map<String, dynamic> showreel) async {
    if (saving || uploadingMedia || _ccMediaLocked(showreel)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderColor),
        ),
        title: const Text('Delete showreel?',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          'The showreel will be removed from this profile. You can select a replacement, then save the profile to apply the change.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child:
            const Text('Delete', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      _markMediaForRetirement(showreel);
      media.remove(showreel);
      error = null;
    });
  }

  bool get _hasLegacyShowreel => media.any((m) => m['media_type'] == 'showreel' &&
      CcExternalShowreel.parse(_mediaStorageKey(m), '') == null);

  Widget _externalShowreelButtons(List<Map<String, dynamic>> existing) =>
      _CcDirectVideoInput(
        enabled: !saving && !uploadingMedia && !_hasLegacyShowreel && existing.isEmpty,
        onAdd: _addExternalShowreel,
      );

  bool _addExternalShowreel(CcExternalShowreel chosen) {
    if (saving || uploadingMedia || _hasLegacyShowreel ||
        media.any((m) => m['media_type'] == 'showreel')) return false;
    setState(() => media.add({
      'media_type': 'showreel', 'media_storage_key': chosen.url,
      'storage_key': chosen.url, 'title': chosen.title,
      'is_featured': true, 'sort_order': 0,
    }));
    return true;
  }

  Widget _externalShowreelCard(Map<String, dynamic> row, CcExternalShowreel item) => Card(
    color: panel, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      InkWell(onTap: () => ccOpenExternalFullscreen(context, item, ownerAccess: true), child: SizedBox(width: item.source.ratio < 1 ? 100 : 200, height: item.source.ratio < 1 ? 150 : 112, child: CcExternalShowreelThumbnail(item: item, ownerAccess: true))),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center)),
      _ccVideoUnlockStatusLabel(row),
      Text(item.source.label),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(icon: const Icon(Icons.edit_outlined), onPressed: saving ? null : () async {
          String value = item.title;
          final result = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: const Text('Rename showreel'), content: TextFormField(initialValue: value, maxLength: 80, onChanged: (v) => value = v), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(ctx, value.trim()), child: const Text('Save'))]));
          if (mounted && result != null && result.isNotEmpty) setState(() => row['title'] = result);
        }),
        IconButton(icon: const Icon(Icons.delete_outline), onPressed: saving || uploadingMedia || _ccMediaLocked(row) ? null : () => _confirmDeleteShowreel(row)),
      ]),
    ]),
  );

  Future<void> pickMedia(String type) async {
    if (uploadingMedia || saving) return;
    if (type == 'showreel') return; // Showreels use external sources only.
    if (const {'profile_photo', 'cover_photo', 'photo', 'portfolio_photo'}.contains(type)) {
      setState(() { uploadingMedia = true; error = null; });
      try {
        final image = await _picker.pickImage(source: ImageSource.gallery);
        if (image != null && mounted) await _ccStageImage(image, type);
      } catch (e) {
        if (mounted) setState(() => error = e is StateError ? '${e.message}' : 'Unable to prepare image. Please select a supported image.');
      } finally {
        if (mounted) setState(() => uploadingMedia = false);
      }
      return;
    }
    final video = type == 'video';
    final XFile? f = video
        ? await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 10))
        : await _picker.pickImage(
        source: ImageSource.gallery, imageQuality: 88, maxWidth: 2400);
    if (!mounted) return;
    if (f == null) return;

    setState(() {
      uploadingMedia = true;
      error = null;
    });
    try {
      // A device filename is private local metadata.  It must not become a
      // visible profile label or be copied to a public media row.
      final displayName = type == 'showreel'
          ? 'Showreel'
          : video
          ? 'Acting video'
          : 'Portfolio photo';
      final ext =
      f.name.contains('.') ? f.name.split('.').last.toLowerCase() : '';
      if (!(video
          ? {'mp4', 'mov', 'webm', 'mkv'}
          : {
        'jpg',
        'jpeg',
        'jfif',
        'pjpeg',
        'pjp',
        'png',
        'webp',
        'avif',
        'heic',
        'heif'
      })
          .contains(ext)) throw StateError('Unsupported file type: $ext');
      final mime = video
          ? (ext == 'webm'
          ? 'video/webm'
          : ext == 'mov'
          ? 'video/quicktime'
          : ext == 'mkv'
          ? 'video/x-matroska'
          : 'video/mp4')
          : (ext == 'jpg' ||
          ext == 'jpeg' ||
          ext == 'jfif' ||
          ext == 'pjpeg' ||
          ext == 'pjp')
          ? 'image/jpeg'
          : 'image/$ext';
      // Image Picker may return an Android temporary filename such as
      // `scaled_<random-id>...`. Profile and cover images have dedicated,
      // per-user folders and only one active file each, so a stable filename
      // is both safe and easier to manage on the media server.
      final uploadFileName = type == 'profile_photo'
          ? _nextMediaFileName('profile_photo', ext)
          : type == 'cover_photo'
          ? _nextMediaFileName('cover_photo', ext)
          : type == 'showreel'
          ? _nextMediaFileName('showreel', ext)
          : f.name;
      final uploadDisplayName = type == 'profile_photo'
          ? 'Profile photo'
          : type == 'cover_photo'
          ? 'Cover photo'
          : type == 'showreel'
          ? 'Showreel'
          : displayName;
      final fileSize = await f.length();
      if (!mounted) return;
      if (!ActorProfileRules.isValidMediaSize(fileSize) ||
          !ActorProfileRules.isAllowedContentType(mime)) {
        throw StateError(
            'Media must be a supported type and no larger than 500 MB.');
      }
      final upload = await _repo.uploadActorPortfolioMediaStream(
          stream: f.openRead(),
          fileSize: fileSize,
          fileName: uploadFileName,
          contentType: mime,
          mediaType: type,
          displayName: uploadDisplayName,
          operationId: await _ensureProfileMediaOperation());
      if (!mounted) return;
      final assetId = upload['asset_id']?.toString() ?? '';
      if (assetId.isEmpty) {
        throw StateError('Upload did not return a media asset ID.');
      }
      if (mounted) {
        final keyStr =
        (upload['storage_key'] ?? upload['media_key'])?.toString();
        Uint8List? imagePreview;
        if (!video) {
          try {
            imagePreview = await f.readAsBytes();
          } catch (previewError) {
            debugPrint('Local preview unavailable: $previewError');
          }
        }
        if (!mounted) return;
        if (keyStr != null && keyStr.isNotEmpty) {
          stagedMediaKeys.add(keyStr);
          discardedStagedKeys.remove(keyStr); // A replacement may reuse a slot.
          if (imagePreview != null) _stagedImagePreviews[keyStr] = imagePreview;
        }

        setState(() {
          // There is one profile photo and one cover photo per profile.
          if (type == 'profile_photo' || type == 'cover_photo') {
            final replaced =
            media.where((item) => item['media_type'] == type).toList();
            for (final item in replaced) {
              _markMediaForRetirement(item);
            }
            media.removeWhere((item) => item['media_type'] == type);
          }
          media.add({
            'media_type': type,
            'asset_id': assetId,
            'storage_key': keyStr,
            'title': uploadDisplayName,
            'sort_order': media.length,
            'is_featured': type == 'showreel' &&
                !media.any((item) => item['is_featured'] == true),
            'visibility': 'private',
            'is_staged': true,
            if (video) '_local_preview_path': f.path,
            'processing_status':
            upload['processing_status'] ?? (video ? 'processing' : 'ready'),
          });
        });

        // Staged uploads must not create profile-related Supabase rows. The
        // final save persists the complete profile once, then commits media.
      }
    } catch (e) {
      if (mounted) {
        final fileExt = f.name.contains('.')
            ? f.name.split('.').last.toUpperCase()
            : 'UNKNOWN';
        final errStr = e.toString().toLowerCase();
        final msg = (errStr.contains('415') || errStr.contains('unsupported'))
            ? 'Unsupported ($fileExt) file format. Please select JPG, PNG, WEBP images or MP4, MOV, WEBM videos.'
            : (errStr.contains('socketexception') ||
            errStr.contains('connection abort') ||
            errStr.contains('clientexception'))
            ? 'Upload interrupted because the app was minimized. Please keep the app open while uploading.'
            : (!video && e is StateError) ? e.message.toString() : 'Media upload failed ($fileExt). Please check your connection and image upload permissions.';
        setState(() => error = msg);
      }
    } finally {
      if (mounted) setState(() => uploadingMedia = false);
    }
  }

  Future<void> pickMultipleImages() async {
    if (uploadingMedia || saving) return;
    setState(() { uploadingMedia = true; error = null; });
    try {
      final files = await _picker.pickMultiImage();
      if (!mounted || files.isEmpty) return;
      var added = 0;
      var failed = 0;
      for (final file in files) {
        if (!mounted) return;
        try { await _ccStageImage(file, 'photo'); added++; }
        catch (_) { failed++; }
      }
      if (!mounted) return;
      final message = '$added image(s) prepared locally. Upload occurs only when you save.';
      CineConnectMessageBox.show(context, message: message, type: CineConnectMessageType.success);
      if (failed > 0) setState(() => error = '$failed image(s) could not be optimized to 300 KB. Select smaller valid JPEG, PNG or WebP images.');
    } catch (_) {
      if (mounted) setState(() => error = 'Image selection failed. Please try again.');
    } finally {
      if (mounted) setState(() => uploadingMedia = false);
    }
  }

  static String _canonicalEntryType(dynamic raw) {
    final k = (raw ?? '').toString().trim().toLowerCase();
    if (k == 'film' || k == 'feature' || k == 'movie') return 'film';
    if (k == 'web' ||
        k == 'ott' ||
        k == 'web_series' ||
        k == 'ytb' ||
        k == 'youtube') return 'web';
    if (k == 'tv' || k == 'serial' || k == 'television') return 'tv';
    if (k == 'ad' || k == 'commercial') return 'ad';
    if (k == 'training' || k == 'workshop' || k == 'education')
      return 'training';
    if (k == 'award' || k == 'recognition') return 'award';
    return 'film';
  }

  Map<String, dynamic> payload(String s) {
    final keys = ActorProfileRules.buildCraftKeys(
        primaryCraft: primaryCraft, selectedCrafts: selectedCrafts);
    final exp = credits
        .asMap()
        .entries
        .where((entry) => (entry.value['title'] as TextEditingController)
        .text
        .trim()
        .isNotEmpty)
        .map((entry) {
      final r = entry.value;
      final assetList =
          (r['media_asset_ids'] as List?)?.map((e) => e.toString()).toList() ??
              [];
      final primaryKey = (r['media_storage_key'] ??
          (assetList.isNotEmpty ? assetList.first : r['media_asset_id']))
          ?.toString();
      int? parseReleaseYear(String raw) {
        final parsed = int.tryParse(raw.trim());
        if (parsed == null) return DateTime.now().year;
        if (parsed < 1960 || parsed > DateTime.now().year + 3) {
          return DateTime.now().year;
        }
        return parsed;
      }

      return {
        if (r['id'] != null) 'id': r['id'],
        'entry_type': _canonicalEntryType(r['entry_type']),
        'title': (r['title'] as TextEditingController).text.trim(),
        'production_or_organization':
        (r['organization'] as TextEditingController).text.trim(),
        'role_or_description': (r['role'] as TextEditingController).text.trim(),
        'release_year':
        parseReleaseYear((r['year'] as TextEditingController).text),
        'award': (r['award'] as TextEditingController).text.trim(),
        'media_storage_key': primaryKey,
        'sort_order': entry.key,
      };
    }).toList();
    final photo =
    media.where((m) => m['media_type'] == 'profile_photo').toList();
    final cover = media.where((m) => m['media_type'] == 'cover_photo').toList();

    final photoKey = photo.isEmpty
        ? null
        : (photo.first['storage_key'] ??
        photo.first['media_storage_key'] ??
        photo.first['asset_id'])
        ?.toString();
    final coverKey = cover.isEmpty
        ? null
        : (cover.first['storage_key'] ??
        cover.first['media_storage_key'] ??
        cover.first['asset_id'])
        ?.toString();

    final selectedBaseIndustry = _resolvedBaseIndustry();

    return {
      'status': s,
      'profile': {
        'full_name': ctrl('full_name').text.trim(),
        'display_name': ctrl('display_name').text.trim(),
        'headline': ctrl('headline').text.trim(),
        'biography': ctrl('biography').text.trim(),
        'city': ctrl('city').text.trim(),
        'state': ctrl('state').text.trim(),
        'country': ctrl('country').text.trim(),
        'union_card': ctrl('union_card').text.trim().isEmpty
            ? null
            : ctrl('union_card').text.trim(),
        'base_industry': selectedBaseIndustry,
        'date_of_birth': _dateOfBirthForStorage(),
        'overall_look': _lookPresenceJson('overall_look'),
        'screen_looks': _lookPresenceJson('screen_looks'),
        'screen_energy': _lookPresenceJson('screen_energy'),
        'facial_aapearance': _lookPresenceJson('facial_aapearance'),
        'open_to_collaborate':
        ctrl('open_to_collaborate').text.trim() == 'true',
        'profile_photo_asset_id': photoKey,
        'cover_photo_asset_id': coverKey,
      },
      'craft_keys': keys,
      'actor_details': {
        'social_instagram': ctrl('social_instagram').text.trim(),
        'social_youtube': ctrl('social_youtube').text.trim(),
        'social_website': ctrl('social_website').text.trim(),
        'social_imdb': ctrl('social_imdb').text.trim(),
        'social_wikipedia': ctrl('social_wikipedia').text.trim(),
        'gender_identity': ctrl('gender_identity').text.trim(),
        'height_cm': parseHeightCm(ctrl('height_cm').text),
        'industry_age_years': ctrl('industry_age_years').text.trim(),
        'eye_color': ctrl('eye_color').text.trim(),
        'hair_color': ctrl('hair_color').text.trim(),
        'body_type': ctrl('body_type').text.trim(),
        'overall_look': _lookPresenceJson('overall_look'),
        'screen_looks': _lookPresenceJson('screen_looks'),
        'screen_energy': _lookPresenceJson('screen_energy'),
        'facial_aapearance': _lookPresenceJson('facial_aapearance'),
        'languages_spoken': split(ctrl('languages_spoken').text),
        'accents': split(ctrl('accents').text),
        'skills': split(ctrl('skills').text),
        'talents': split(ctrl('talents').text),
        'training_summary': ctrl('training_summary').text.trim(),
        'open_to': split(ctrl('open_to').text),
        'availability': ctrl('availability').text.trim(),
      },
      // Profile and cover photos are persisted on professional_profiles. They
      // must never be duplicated as portfolio rows with the same storage key.
      'media': media
          .where((m) =>
      m['media_type'] != 'profile_photo' &&
          m['media_type'] != 'cover_photo' &&
          // Project videos are linked only from their filmography entry,
          // just like the Admin Dashboard. They must not be duplicated
          // in professional_portfolio_media.
          m['credit_index'] == null)
          .map((m) => {
        'media_type': m['media_type'],
        'asset_id': m['asset_id'],
        'storage_key': m['storage_key'],
        'media_storage_key': m['media_storage_key'],
        'title': m['title'],
        'sort_order': m['sort_order'] ?? 0,
        'is_featured': m['is_featured'] ?? false,
      })
          .toList(),
      'experience': exp,
      'private_contact': {
        'representation_name': c['representation_name']!.text.trim(),
        'representation_email': c['representation_email']!.text.trim(),
        'representation_phone': c['representation_phone']!.text.trim(),
        'contact_preference': c['contact_preference']!.text.isEmpty
            ? 'in_app'
            : c['contact_preference']!.text,
        'allow_industry_messages': true
      }
    };
  }

  /// Compare what the editor intends to persist with the exact set of files
  /// successfully staged in this editing session. No Job ID is issued on a
  /// mismatch; the server independently enforces the same invariant.
  void _validateStagedProfileInventory(Map<String, dynamic> draft) {
    final intended = <String>{};
    final profile = draft['profile'];
    if (profile is Map) {
      for (final name in ['profile_photo_asset_id', 'cover_photo_asset_id']) {
        final key = '${profile[name] ?? ''}'.trim();
        if (key.isNotEmpty) intended.add(key);
      }
    }
    for (final collectionName in ['media', 'experience']) {
      final rows = draft[collectionName];
      if (rows is! List) continue;
      for (final row in rows) {
        if (row is! Map) continue;
        final key = '${row['media_storage_key'] ?? row['storage_key'] ?? row['asset_id'] ?? ''}'.trim();
        if (key.isNotEmpty) intended.add(key);
      }
    }
    final invalidDiscard = discardedStagedKeys.intersection(intended);
    if (invalidDiscard.isNotEmpty) {
      throw StateError('A video or photo was replaced while still referenced. '
          'Reopen its media section before saving. No V4 job was started.');
    }
    final missing = stagedMediaKeys
        .difference(intended)
        .difference(discardedStagedKeys);
    if (missing.isNotEmpty) {
      throw StateError('An uploaded photo or video is no longer linked to '
          'the profile. Review its portfolio or project section. '
          'No V4 transaction was started.');
    }
  }

  Future<void> save(String targetStatus) async {
    if (saving) return;
    final ownerId = _loadedProfileOwnerId;
    if (ownerId == null || Supabase.instance.client.auth.currentUser?.id != ownerId) {
      setState(() => error = 'Profile is not loaded for this account. Reopen the editor.');
      return;
    }
    if (_resolvedBaseIndustry() == null) {
      setState(() {
        step = 0;
        _profileAccordionCollapsed = false;
        error = baseIndustryOptions.isEmpty
            ? 'Base Industry options are unavailable. Reopen the editor and retry.'
            : 'Select your Base Industry before saving.';
      });
      return;
    }
    final publicationIntent = (_publicationEdited || _loadedEditRevision == null)
        ? targetStatus : null;
    final showreels = media.where((m) => m['media_type'] == 'showreel').toList();
    final identities = showreels.map((m) => CcExternalShowreel.parse(_mediaStorageKey(m), '')?.identity ?? _mediaStorageKey(m)).toList();
    if (showreels.length > 1 || identities.toSet().length != identities.length) {
      setState(() => error = 'Add at most one showreel before saving.');
      return;
    }
    if (uploadingMedia) {
      setState(() => error =
          'Wait until the current media upload finishes before saving.');
      return;
    }
    // Contact Preference must be explicitly selected; never replace a blank
    // selection with the database default during a profile save.
    if (ctrl('contact_preference').text.trim().isEmpty) {
      setState(() => error = contactViaOptions.isEmpty
          ? 'Contact methods are unavailable. Reopen the profile and retry.'
          : 'Select a Contact Preference before saving.');
      return;
    }
    final missingRequiredFields = _missingRequiredProfileFields();
    if (missingRequiredFields.isNotEmpty) {
      final firstMissingField = missingRequiredFields.first;
      setState(() {
        step = _requiredFieldStep(firstMissingField);
        _profileAccordionCollapsed = false;
        _mandatoryFieldErrors
          ..clear()
          ..addAll(missingRequiredFields);
        error = 'Complete the highlighted required fields before saving.';
      });
      await _showRequiredFieldsDialog(missingRequiredFields);
      return;
    }
    final invalidReleaseYears = _invalidReleaseYearCredits();
    if (invalidReleaseYears.isNotEmpty) {
      setState(() {
        step = 3;
        _profileAccordionCollapsed = false;
        _invalidReleaseYearCreditIndexes
          ..clear()
          ..addAll(invalidReleaseYears);
        error =
        'Each entered release year must be between 1960 and ${DateTime.now().year + 3}.';
      });
      await _showReleaseYearDialog();
      return;
    }
    if (ActorProfileRules.identityError(
      fullName: c['full_name']!.text,
      primaryCraft: primaryCraft,
    ) !=
        null) {
      setState(() {
        step = 0;
        _profileAccordionCollapsed = false;
      });
      return;
    }
    if (publicationIntent == 'published') {
      // Existing database publishing validation is authoritative.
      final fullName = ctrl('full_name').text.trim();
      final city = ctrl('city').text.trim();
      if (fullName.isEmpty || city.isEmpty) {
        setState(() {
          step = 0;
          _profileAccordionCollapsed = false;
          error = 'Please complete your full legal name and city in Step 1 before publishing.';
        });
        return;
      }
    }

    setState(() {
      saving = true;
      error = null;
    });

    var saveStage = 'checking profile revision';
    try {
      await _repo.verifyCloudProfileSaveRevision(
          expectedOwnerUserId: ownerId, expectedEditRevision: _loadedEditRevision);
      saveStage = 'validating staged-media inventory';
      final desiredProfile = payload(targetStatus);
      _validateStagedProfileInventory(desiredProfile);
      saveStage = 'uploading locally prepared images';
      await _ccUploadPendingImages();
      saveStage = 'saving cloud profile transaction';
      final result = await _repo.saveActorProfileV4(desiredProfile,
          expectedOwnerUserId: ownerId,
          expectedEditRevision: _loadedEditRevision,
          publicationIntent: publicationIntent);
      _loadedEditRevision = (result['edit_revision'] as num).toInt();
      status = result['profile_status'].toString();
      _publicationEdited = false;
      for (final item in media) {
        if (item['is_staged'] == true) {
          item['is_staged'] = false;
          final type = '${item['media_type'] ?? ''}';
          final assetId = '${item['asset_id'] ?? ''}'.trim();
          if ((type == 'showreel' || type == 'video') && assetId.isNotEmpty) {
            _watchVideoProcessing(assetId);
          }
        }
        item.remove('_local_preview_path');
      }
      // The existing deferred DB media-lifecycle triggers track retired keys.
      // Never delete storage objects on an uncertain database outcome.
      stagedMediaKeys.clear();
      discardedStagedKeys.clear();
      retiredMediaStorageKeys.clear();
      removedMediaAssetIds.clear();
      _stagedImagePreviews.clear();
      _ccPendingImages.clear();
      _ccUploadedDuringSave.clear();
      _ccImageChanges = false;
      _ccSaveConfirmed = true;
      _profileMediaOperationId = null;
      if (!mounted) return;
      final message = publicationIntent == 'published'
          ? 'Profile published.' : publicationIntent == 'hidden'
          ? 'Profile hidden.' : publicationIntent == 'draft'
          ? 'Draft saved.' : 'Profile information saved.';
      CineConnectMessageBox.show(context, message: message, type: CineConnectMessageType.success);
      if (widget.onSaved != null) {
        // Parent usually closes this editor. If it remains mounted, require
        // a fresh load before another save so new project IDs cannot be lost.
        _loadedProfileOwnerId = null;
        widget.onSaved!();
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        _loadedProfileOwnerId = null;
      }
    } catch (e, st) {
      debugPrint('Cloud profile save failed at $saveStage: $e');
      debugPrintStack(stackTrace: st);
      if (mounted) {
        final message = '$e';
        final stale = message.contains('CC_V4_STALE_REVISION') || message.contains('Profile changed elsewhere');
        setState(() => error = message.contains('CC_MEDIA_LOCKED')
            ? 'Media update is locked by Cine Connect. Reopen your profile to check the current unlock date. $e'
            : stale
            ? 'Profile changed elsewhere. Reopen it before saving again.'
            : 'Save not confirmed ($saveStage). Uploaded objects are retained. Reopen profile if the connection was interrupted. $e');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  double? parseHeightCm(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    double? val = double.tryParse(trimmed);
    if (val == null) return null;

    if (val > 3.0 && val < 9.0) {
      final feet = val.truncate();
      final inches = ((val - feet) * 10).round();
      val = (feet * 30.48) + (inches * 2.54);
    }

    final rounded = val.roundToDouble();
    if (rounded < 50 || rounded > 250) return null;
    return rounded;
  }

  InputDecoration dec(String s,
      {String? hint,
        Widget? prefixIcon,
        bool isFilled = false,
        bool hasMandatoryError = false,
        String? validationError}) {
    final activeBorderColor = RuntimeTheme.uiPaint(context,isFilled ? borderColor : gold,'fieldBorder');
    return InputDecoration(
      labelText: s,
      hintText: hint,
      prefixIcon: prefixIcon,
      errorText:
      validationError ?? (hasMandatoryError ? 'Required field' : null),
      labelStyle: RuntimeTheme.uiTypography(context,'label','fieldLabel',const TextStyle(color:Colors.white70,fontSize:13)),
      hintStyle: RuntimeTheme.uiTypography(context,'helper','fieldHint',const TextStyle(color:Colors.white38,fontSize:13)),
      filled: true,
      fillColor: RuntimeTheme.uiPaint(context,panel,'fieldBackground'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide:
        BorderSide(color: activeBorderColor, width: isFilled ? 1.0 : 1.4),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(color: RuntimeTheme.uiPaint(context,gold,'fieldFocus'), width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.8),
      ),
    );
  }

  Widget field(String k, String label,
      {int lines = 1,
        bool required = false,
        bool readOnly = false,
        TextInputType? keyboard,
        String? hint,
        Widget? prefixIcon}) {
    final controller = ctrl(k);
    final isFilled = controller.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: TextFormField(
        controller: controller,
        maxLines: lines,
        readOnly: readOnly,
        keyboardType: keyboard,
        style: RuntimeTheme.uiTypography(context,'input','fieldText',TextStyle(color: readOnly ? Colors.white70 : Colors.white, fontSize:14)),
        validator: (required && !readOnly)
            ? (v) => v == null || v.trim().isEmpty ? 'Required field' : null
            : null,
        onChanged: saving
            ? null
            : (_) => setState(() => _mandatoryFieldErrors.remove(k)),
        decoration: dec(label,
            hint: hint,
            prefixIcon: prefixIcon,
            isFilled: isFilled,
            hasMandatoryError: _mandatoryFieldErrors.contains(k)),
      ),
    );
  }

  String? _resolvedBaseIndustry() {
    final raw = ctrl('base_film_industry').text.trim();
    if (raw.isEmpty) return null;
    final current = raw.toLowerCase();
    for (final opt in baseIndustryOptions) {
      final id = (opt['id'] ?? opt['option_key'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final name = (opt['industry_name'] ?? '').toString().trim();
      final label = (opt['option_label'] ?? '').toString().trim();
      if ([id, name, label].any((v) => v.toLowerCase() == current)) {
        return id;
      }
    }
    // Preserve an existing UUID if its master row is unavailable.
    if (RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false).hasMatch(raw)) {
      return raw;
    }
    return null;
  }

  Widget _baseIndustrySelector() {
    final options = <String, String>{};
    for (final opt in baseIndustryOptions) {
      final id = (opt['id'] ?? opt['option_key'] ?? '').toString().trim();
      final name = (opt['industry_name'] ?? opt['option_label'] ?? '').toString().trim();
      if (id.isNotEmpty && name.isNotEmpty) options[id] = name;
    }
    final resolved = _resolvedBaseIndustry();
    final selected = options.containsKey(resolved) ? resolved : null;
    final raw = ctrl('base_film_industry').text.trim();
    final sorted = options.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey('base-industry-${selected ?? "none"}'),
            isExpanded: true,
            value: selected,
            dropdownColor: RuntimeTheme.dropdownSurface(context,panel),
        iconEnabledColor: RuntimeTheme.dropdownArrow(context),
        style: RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white,fontSize:14)),
            decoration: dec('Base Film Industry',
              hint: 'Select Base Film Industry',
              prefixIcon: const Icon(Icons.movie_creation_outlined, color: gold),
              isFilled: selected != null),
            items: sorted.map((opt) => DropdownMenuItem<String>(
              value: opt.key, child: Text(opt.value))).toList(),
            onChanged: saving || options.isEmpty ? null : (v) => setState(() {
              ctrl('base_film_industry').text = v ?? '';
            }),
          ),
          if (options.isEmpty)
            TextButton.icon(
              onPressed: saving || uploadingMedia ? null : () async {
                final refreshed = await _repo.loadBaseIndustries();
                if (!mounted) return;
                setState(() { baseIndustryOptions = refreshed; });
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Retry industry list'),
            ),
          if (options.isEmpty || (raw.isNotEmpty && selected == null))
            Text(options.isEmpty
              ? 'Base Film Industry options unavailable. Tap Retry below.'
              : 'Saved industry is not in the current master list. Select an industry to change it.',
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _citySelector() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: InkWell(
        onTap: saving ? null : () => _showLocationSearchModal(),
        borderRadius: BorderRadius.circular(28),
        child: IgnorePointer(
          child: TextFormField(
            controller: ctrl('city'),
            style: const TextStyle(color: Colors.white, fontSize: 14),
            validator: (v) =>
            (v == null || v.trim().isEmpty) ? 'Required field' : null,
            decoration: dec(
              'City *',
              hint: 'Select or type City',
              hasMandatoryError: _mandatoryFieldErrors.contains('city'),
              prefixIcon: const Icon(Icons.location_on_outlined, color: gold),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showLocationSearchModal() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: panel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _LocationSearchModal(locations: locationMasters),
    );

    if (picked != null && mounted) {
      setState(() {
        ctrl('city').text = '${picked['city'] ?? ''}';
        ctrl('state').text = '${picked['state'] ?? ''}';
        ctrl('country').text = '${picked['country'] ?? ''}';
        _mandatoryFieldErrors
          ..remove('city')
          ..remove('state')
          ..remove('country');
      });
    }
  }

  Widget section(String title, List<Widget> children,
      {IconData icon = Icons.auto_awesome_outlined}) =>
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: gold, size: 19),
              const SizedBox(width: 9),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        color: gold,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      );

  Widget _mediaAction(String title, String subtitle, IconData icon, String type,
      {bool primary = false}) =>
      InkWell(
        onTap: saving ? null : () => pickMedia(type),
        borderRadius: BorderRadius.circular(13),
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: primary ? gold : panel,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: primary ? gold : borderColor),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: primary ? Colors.black : gold, size: 25),
            const SizedBox(height: 7),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: primary ? Colors.black : Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: primary ? Colors.black87 : Colors.white60,
                    fontSize: 10)),
          ]),
        ),
      );

  Map<String, String> _privateMediaHeaders() {
    try {
      return _repo.actorPortfolioPrivateMediaHeaders();
    } catch (_) {
      return const <String, String>{};
    }
  }

  String _mediaStorageKey(Map<String, dynamic> mediaItem) =>
      (mediaItem['media_storage_key'] ??
          mediaItem['storage_key'] ??
          mediaItem['asset_id'] ??
          '')
          .toString()
          .trim();

  /// Portfolio links are stored as Media Server storage keys. A fresh upload
  /// also has an asset id, but that id alone is not a URL accepted by the
  /// public `/by-key` endpoint.

  /// Match saved gallery videos to their authorized V4 source record.
  /// A generic video without a committed V4 source is deliberately not guessed.
  MapEntry<String, String>? _ccSavedVideoBinding(Map<String, dynamic> item) {
    if ('${item['media_type'] ?? ''}' == 'showreel') {
      return MapEntry('showreel', '${item['id'] ?? ''}');
    }
    final index = item['credit_index'];
    if (index is int && index >= 0 && index < credits.length) {
      return MapEntry('experience', '${credits[index]['id'] ?? ''}');
    }
    return null;
  }

  String _mediaUrl(Map<String, dynamic> mediaItem) {
    // A staged upload is deliberately private to the media operation. Never
    // give a player a final URL until commit has made that URL real.
    if (mediaItem['is_staged'] == true) return '';
    final storageKey = _mediaStorageKey(mediaItem);
    if (storageKey.isNotEmpty) {
      final byKey = _repo.mediaUriByKey(storageKey);
      if (byKey != null && byKey.isNotEmpty) return byKey;
    }
    final assetId = '${mediaItem['asset_id'] ?? ''}'.trim();
    return assetId.isEmpty ? '' : _repo.actorPortfolioPrivateUrl(assetId);
  }

  bool _addProjectVideo(Map<String, dynamic> row, CcExternalShowreel item) {
    final index = credits.indexWhere((r) => identical(r, row));
    if (index < 0 || saving || uploadingMedia || _ccMediaLocked(row) ||
        _mediaStorageKey(row).isNotEmpty || media.any((m) =>
          m['media_type'] == 'video' && m['credit_index'] == index)) return false;
    if ((row['title'] as TextEditingController).text.trim().isEmpty) {
      CineConnectMessageBox.show(context, message: 'Enter the project title first.', type: CineConnectMessageType.warning);
      return false;
    }
    setState(() {
      row['media_storage_key'] = item.url;
      row['media_asset_id'] = null;
      row['media_asset_ids'] = <String>[];
    });
    return true;
  }

  Widget _creditVideosSection(int creditIndex, Map<String, dynamic> creditRow) {
    final key = _mediaStorageKey(creditRow);
    final external = CcExternalShowreel.parse(key, (creditRow['title'] as TextEditingController).text);
    final creditVideos = media.where((m) => m['media_type'] == 'video' && m['credit_index'] == creditIndex).toList();
    final occupied = key.isNotEmpty || creditVideos.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Project Video', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      _CcDirectVideoInput(
        key: ObjectKey(creditRow),
        enabled: !occupied && !saving && !uploadingMedia && !_ccMediaLocked(creditRow),
        onAdd: (item) => _addProjectVideo(creditRow, item),
      ),
      if (external != null) Card(color: panel, child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: InkWell(
              onTap: () => ccOpenExternalFullscreen(context, external, ownerAccess: true),
              child: SizedBox(
                width: external.source.ratio < 1 ? 100 : 200,
                height: external.source.ratio < 1 ? 150 : 112,
                child: CcExternalShowreelThumbnail(item: external, ownerAccess: true),
              ),
            )),
            const SizedBox(height: 8),
            Text(external.title, textAlign: TextAlign.center),
            Center(child: _ccVideoUnlockStatusLabel(creditRow)),
            Text(external.source.label, textAlign: TextAlign.center),
            Center(child:
          IconButton(icon: const Icon(Icons.delete_outline), onPressed: saving || uploadingMedia || _ccMediaLocked(creditRow) ? null : () async {
          final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Remove Project Video?'), content: const Text('Only the Cine Connect reference will be removed when you save.'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove'))]));
          if (mounted && yes == true) setState(() { creditRow['media_storage_key'] = null; creditRow['media_asset_id'] = null; creditRow['media_asset_ids'] = <String>[]; });
        }),
            ),
          ],
        ),
      )) else if (creditVideos.isNotEmpty) ...[
        _legacyCreditVideosSection(creditIndex, creditRow),
        _ccVideoUnlockStatusLabel(creditRow),
      ] else if (occupied) ...[
        const Text('Existing video reference unavailable. Review before replacing.'),
        _ccVideoUnlockStatusLabel(creditRow),
      ]
      else const Text('Select one video for this project.', style: TextStyle(color: Colors.white54, fontSize: 12)),
    ]);
  }

  Widget _legacyCreditVideosSection(int creditIndex, Map<String, dynamic> creditRow) {
    final creditVideos = media.where((m) => m['media_type'] == 'video' && m['credit_index'] == creditIndex).toList();
    final activeIndex = (creditRow['_carousel_index'] as int?) ?? 0;
    final pageController = PageController(
      viewportFraction: 1.0,
      initialPage: activeIndex.clamp(
          0, creditVideos.isEmpty ? 0 : creditVideos.length - 1),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        if (creditVideos.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: chip,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: const Text(
              'No legacy video available.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          )
        else ...[
          SizedBox(
            height: 160,
            child: Stack(
              children: [
                PageView.builder(
                  controller: pageController,
                  itemCount: creditVideos.length,
                  onPageChanged: (idx) {
                    setState(() {
                      creditRow['_carousel_index'] = idx;
                    });
                  },
                  itemBuilder: (context, vIndex) {
                    final m = creditVideos[vIndex];
                    final assetId = '${m['asset_id'] ?? ''}';
                    final url = _mediaUrl(m);
                    final hlsUrl = url;

                    return Container(
                      decoration: BoxDecoration(
                        color: chip,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: gold, width: 1.4),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          GestureDetector(
                            onTap: () => _showPortfolioMediaFullScreen(
                              url: hlsUrl.isNotEmpty ? hlsUrl : url,
                              isVideo: true,
                              headers: _privateMediaHeaders(),
                              title: '${m['title'] ?? 'Project Video'}',
                              playbackKind: 'experience',
                              playbackRecordId: '${creditRow['id'] ?? ''}',
                              localPreviewPath: '${m['_local_preview_path'] ?? ''}',
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if ('${m['_local_preview_path'] ?? ''}'.isNotEmpty)
  _CcStagedVideoPoster(path: '${m['_local_preview_path'] ?? ''}')
else if (assetId.isNotEmpty) _CcSavedVideoPoster(kind: 'experience', recordId: '${creditRow['id'] ?? ''}')
else
                                  const ColoredBox(
                                    color: chip,
                                    child: Center(
                                        child: Icon(Icons.play_circle_fill,
                                            color: gold, size: 44)),
                                  ),
                                const Center(
                                    child: Icon(Icons.play_circle_fill,
                                        color: Colors.white, size: 38)),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xDD000000),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Rename',
                                    onPressed: () async {
                                      final controller = TextEditingController(
                                          text: '${m['title'] ?? ''}');
                                      final newTitle = await showDialog<String>(
                                        context: context,
                                        builder: (dialogContext) => AlertDialog(
                                          backgroundColor: panel,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                            BorderRadius.circular(14),
                                            side: const BorderSide(
                                                color: borderColor),
                                          ),
                                          title: const Text('Rename Video',
                                              style: TextStyle(
                                                  color: Colors.white)),
                                          content: TextField(
                                            controller: controller,
                                            autofocus: true,
                                            style: const TextStyle(
                                                color: Colors.white),
                                            decoration: const InputDecoration(
                                                labelText: 'Display Title',
                                                labelStyle: TextStyle(
                                                    color: Colors.white70)),
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () => Navigator.pop(
                                                    dialogContext),
                                                child: const Text('Cancel')),
                                            FilledButton(
                                                onPressed: () => Navigator.pop(
                                                    dialogContext,
                                                    controller.text.trim()),
                                                child: const Text('Save')),
                                          ],
                                        ),
                                      );
                                      if (newTitle != null &&
                                          newTitle.isNotEmpty) {
                                        setState(() {
                                          m['title'] = newTitle;
                                        });
                                      }
                                    },
                                    icon: const Icon(Icons.edit_outlined,
                                        color: Colors.white70, size: 18),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Delete Video',
                                    onPressed: saving || uploadingMedia || _ccMediaLocked(creditRow)
                                        ? null
                                        : () => setState(() {
                                      // Remove exactly the selected project video.
                                      // Storage keys for existing videos are not UUIDs.
                                      final targetAssetId =
                                      '${m['asset_id'] ?? m['media_asset_id'] ?? ''}'
                                          .trim();
                                      if (ActorProfileRules.isValidAssetId(
                                          targetAssetId)) {
                                        removedMediaAssetIds.add(targetAssetId);
                                      }
                                      _markMediaForRetirement(m);
                                      media.removeWhere((item) =>
                                          identical(item, m));

                                      final previousIds =
                                          (creditRow['media_asset_ids'] as List?)
                                              ?.map((value) => value.toString().trim())
                                              .where((value) => value.isNotEmpty)
                                              .toList() ??
                                              <String>[];
                                      previousIds.removeWhere((value) =>
                                      value == targetAssetId);
                                      creditRow['media_asset_ids'] = previousIds;
                                      creditRow['media_asset_id'] =
                                      previousIds.isEmpty ? null : previousIds.first;
                                      // CRITICAL: payload() reads this field first.
                                      // Clearing only media_asset_id leaves the old
                                      // project video linked in Supabase forever.
                                      creditRow['media_storage_key'] =
                                      previousIds.isEmpty ? null : previousIds.first;
                                      creditRow['_carousel_index'] = 0;
                                    }),
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.redAccent, size: 20),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.transparent, Colors.black87],
                                ),
                              ),
                              child: Text(
                                '${m['title'] ?? 'Video'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                if (creditVideos.length > 1)
                  Positioned(
                    left: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: InkWell(
                        onTap: () {
                          if (pageController.hasClients) {
                            final prev =
                                (activeIndex - 1 + creditVideos.length) %
                                    creditVideos.length;
                            pageController.animateToPage(
                              prev,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          }
                        },
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: panel.withOpacity(0.85),
                            shape: BoxShape.circle,
                            border: Border.all(color: borderColor, width: 1.2),
                          ),
                          child: const Icon(Icons.chevron_left,
                              color: gold, size: 22),
                        ),
                      ),
                    ),
                  ),
                if (creditVideos.length > 1)
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: InkWell(
                        onTap: () {
                          if (pageController.hasClients) {
                            final next =
                                (activeIndex + 1) % creditVideos.length;
                            pageController.animateToPage(
                              next,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          }
                        },
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: panel.withOpacity(0.85),
                            shape: BoxShape.circle,
                            border: Border.all(color: borderColor, width: 1.2),
                          ),
                          child: const Icon(Icons.chevron_right,
                              color: gold, size: 22),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (creditVideos.length > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(creditVideos.length, (idx) {
                final active = idx == activeIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active ? gold : Colors.white30,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }),
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _pickCreditVideo(
      int creditIndex, Map<String, dynamic> creditRow) async {
    final titleController = (creditRow['title'] as TextEditingController?);
    final projectTitle = titleController?.text.trim() ?? '';
    if (projectTitle.isEmpty) {
      CineConnectMessageBox.show(context, message: 'Enter the project title before adding its video.', type: CineConnectMessageType.warning);
      return;
    }

    final creditVideos = media.where((m) {
      if ('${m['media_type']}' != 'video') return false;
      final assetId = '${m['asset_id'] ?? m['media_asset_id'] ?? ''}'.trim();
      final mIndex = m['credit_index'];
      final mTitle = '${m['title'] ?? ''}'.toLowerCase();
      final pTitle = projectTitle.toLowerCase();

      return (mIndex != null && mIndex == creditIndex) ||
          (creditRow['media_asset_ids'] is List &&
              (creditRow['media_asset_ids'] as List).contains(assetId)) ||
          assetId == creditRow['media_asset_id'] ||
          (pTitle.isNotEmpty &&
              (mTitle.contains(pTitle) || pTitle.contains(mTitle)));
    }).toList();

    if (creditVideos.length >= _maxVideosPerProject) {
      CineConnectMessageBox.show(context, message: 'Only one video is allowed per experience/project.', type: CineConnectMessageType.warning);
      return;
    }

    final f = await _picker.pickVideo(source: ImageSource.gallery);
    if (f == null || !mounted) return;

    // Keep the meaningful project title, but never show a local device name.
    final sourceDisplayName =
    projectTitle.isEmpty ? 'Project video' : projectTitle;

    setState(() => uploadingMedia = true);
    try {
      final fileSize = await f.length();
      final ext = f.name.split('.').last.toLowerCase();
      final mime = ext == 'webm'
          ? 'video/webm'
          : ext == 'mov'
          ? 'video/quicktime'
          : 'video/mp4';

      final upload = await _repo.uploadActorPortfolioMediaStream(
        stream: f.openRead(),
        fileSize: fileSize,
        fileName: f.name,
        contentType: mime,
        mediaType: 'video',
        displayName: sourceDisplayName,
        projectTitle: projectTitle,
        operationId: await _ensureProfileMediaOperation(),
      );

      final assetId = upload['asset_id']?.toString() ?? '';
      if (assetId.isNotEmpty) {
        final videoKeyStr =
        (upload['storage_key'] ?? upload['media_key'])?.toString();
        if (videoKeyStr != null && videoKeyStr.isNotEmpty) {
          stagedMediaKeys.add(videoKeyStr);
          discardedStagedKeys.remove(videoKeyStr);
        }

        final newMediaMap = <String, dynamic>{
          'media_type': 'video',
          'asset_id': assetId,
          'storage_key': videoKeyStr,
          'media_storage_key': videoKeyStr,
          'title': sourceDisplayName,
          'credit_index': creditIndex,
          '_local_preview_path': f.path,
          'processing_status': 'ready',
        };

        setState(() {
          media.add(newMediaMap);
          final assetList = (creditRow['media_asset_ids'] as List?) ?? [];
          assetList.add(assetId);
          creditRow['media_asset_ids'] = List<String>.from(assetList);
          creditRow['media_asset_id'] = assetList.first;
          creditRow['media_storage_key'] = videoKeyStr;
          creditRow['_carousel_index'] = creditVideos.length;
        });
      }
    } catch (e) {
      if (mounted) {
        CineConnectMessageBox.show(context, message: 'Unable to upload the video. Please check your connection and try again.', type: CineConnectMessageType.error);
      }
    } finally {
      if (mounted) setState(() => uploadingMedia = false);
    }
  }

  Widget _profileImageTile(String type, String title, IconData icon) {
    final items = media.where((m) => m['media_type'] == type).toList();
    final storageKey = items.isEmpty
        ? ''
        : (items.first['storage_key'] ?? items.first['media_storage_key'] ?? '')
        .toString();
    final stagedPreview = _stagedImagePreviews[storageKey];
    final url = items.isEmpty || stagedPreview != null
        ? ''
        : (() {
      final storageKey =
          items.first['storage_key'] ?? items.first['media_storage_key'];
      if (storageKey != null && storageKey.toString().isNotEmpty) {
        return _repo.mediaUriByKey(storageKey.toString()) ?? '';
      }
      final assetId = '${items.first['asset_id'] ?? ''}';
      if (assetId.isNotEmpty) {
        return _repo.actorPortfolioPrivateUrl(assetId);
      }
      return '';
    })();
    return Expanded(
      child: InkWell(
        onTap: saving ? null : () => pickMedia(type),
        borderRadius: BorderRadius.circular(15),
        child: Container(
          height: 142,
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: borderColor),
            image: stagedPreview != null
                ? DecorationImage(
              image: ResizeImage.resizeIfNeeded(1024, null, MemoryImage(stagedPreview)),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            )
                : url.isNotEmpty
                ? DecorationImage(
              image: ResizeImage.resizeIfNeeded(1024, null,
                  ccImageProvider(url, headers: _privateMediaHeaders())),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            )
                : null,
          ),
          child: Stack(children: [
            if (stagedPreview == null && url.isEmpty)
              Center(child: Icon(icon, color: gold, size: 35)),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                decoration: BoxDecoration(
                  color: panel.withOpacity(0.9),
                  borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(14)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ),
                  const Icon(Icons.add_a_photo_outlined, color: gold, size: 17),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget craftPicker() => section(
      'Crafts & Talents',
      [
        DropdownButtonFormField<String>(
          value: crafts.any((r) => '${r['craft_key']}' == primaryCraft)
              ? primaryCraft
              : null,
          isExpanded: true,
          dropdownColor: RuntimeTheme.dropdownSurface(context,panel),
        iconEnabledColor: RuntimeTheme.dropdownArrow(context),
        style: RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white,fontSize:14)),
          decoration: dec('Primary craft *',
              hasMandatoryError:
              _mandatoryFieldErrors.contains('primary_craft')),
          items: crafts
              .where((r) {
            final ck = '${r['craft_key']}'.toLowerCase().trim();
            final cn = '${r['craft_name'] ?? ''}'.toLowerCase().trim();
            return !ck.contains('more_craft') &&
                !ck.contains('more-craft') &&
                !ck.contains('morecraft') &&
                !cn.contains('more craft');
          })
              .map((r) => DropdownMenuItem(
              value: '${r['craft_key']}',
              child: Text('${r['craft_name'] ?? ''}')))
              .toList(),
          onChanged: (v) => setState(() {
            // A former primary craft must not silently remain selected as an
            // 'other craft' when the user changes their primary craft.
            final previousPrimary = primaryCraft;
            if (previousPrimary != null && previousPrimary != v) {
              selectedCrafts.remove(previousPrimary);
            }
            primaryCraft = v;
            _mandatoryFieldErrors.remove('primary_craft');
            if (v != null) selectedCrafts.add(v);
          }),
        ),
        const SizedBox(height: 14),
        _craftSelector(),
      ],
      icon: Icons.movie_filter_outlined);

  Future<void> _showPortfolioMediaFullScreen({
    required String url,
    required bool isVideo,
    required Map<String, String> headers,
    required String title,
    String? playbackKind,
    String? playbackRecordId,
    String? localPreviewPath,
    Uint8List? localImageBytes,
  }) async {
    if (!mounted) return;
    // Persisted professional videos ALWAYS use V4's record-bound HLS ticket.
    // Staged/unsaved videos have no DB record yet and must not be served through
    // an unsafe direct-MP4 fallback or generic by-key endpoint.
    String playbackUrl = url;
    bool hls = false;
    Map<String, String> playbackHeaders = headers;
     final localPath = (localPreviewPath ?? '').trim();
     // A newly picked XFile has no committed V4 record or HLS derivative.
     // Play its local device copy; never expose staged server files.
     if (isVideo && localPath.isNotEmpty) {
       if (!await File(localPath).exists()) {
         if (!mounted) return;
         CineConnectMessageBox.show(context, message: 'Local preview expired. Choose the video again.', type: CineConnectMessageType.warning);
         return;
       }
     } else if (isVideo && playbackKind != null) {
      try {
        final recordId = (playbackRecordId ?? '').trim();
        if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(recordId)) {
          throw StateError('Save the profile first, then preview this video.');
        }
        final session = Supabase.instance.client.auth.currentSession;
        final ownerId = Supabase.instance.client.auth.currentUser?.id;
        if (session == null || ownerId == null) {
          throw StateError('Sign in to preview this video.');
        }
        final base = (await _repo.getMediaApiBaseUrl())
            .replaceAll(RegExp(r'/+$'), '');
        if (base.isEmpty) throw StateError('Media Server is unavailable.');
        final reply = await http.post(
          Uri.parse('$base/v1/cc-v4/playback/ticket'),
          headers: {
            'Authorization': 'Bearer ${session.accessToken}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'owner_id': ownerId,
            'kind': playbackKind,
            'record_id': recordId,
          }),
        ).timeout(const Duration(seconds: 20));
        if (reply.statusCode != 200) {
          throw StateError('HLS playback unavailable (HTTP ${reply.statusCode}).');
        }
        final payload = jsonDecode(reply.body);
        final path = payload is Map ? '${payload['path'] ?? ''}' : '';
        if (!RegExp(r'^/v1/cc-v4/playback/stream/[A-Za-z0-9_-]{32,128}/master\.m3u8$')
            .hasMatch(path)) {
          throw StateError('Invalid HLS playback ticket response.');
        }
        playbackUrl = '$base$path';
        playbackHeaders = const {};
        hls = true;
      } catch (exc) {
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Video preview unavailable'),
            content: Text('$exc'),
            actions: [TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            )],
          ),
        );
        return;
      }
    }
    if ((localPath.isEmpty && playbackUrl.isEmpty && localImageBytes == null) || !mounted) return;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      useSafeArea: false,
      builder: (_) => isVideo
          ? _FullScreenPortfolioVideo(
               url: playbackUrl, headers: playbackHeaders, title: title,
               isHls: hls, localPath: localPath.isEmpty ? null : localPath)
          : Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 5,
                child: localImageBytes != null
                    ? Image.memory(
                        localImageBytes,
                        fit: BoxFit.contain,
                        cacheWidth: 2048,
                      )
                    : ccImageNetwork(
                        url,
                        headers: headers,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white70,
                          size: 56,
                        ),
                        cacheWidth: 2048,
                      ),
              ),
            ),
            Positioned(
              top: 28,
              right: 12,
              child: IconButton(
                tooltip: 'Close preview',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close,
                    color: Colors.white, size: 30),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // CC_PORTFOLIO_SEQUENCE_V1: local, staged image ordering. The normal
  // V4 profile Save is the only writer; this widget never mutates Supabase.
  List<Map<String, dynamic>> _ccOrderedPhotos() {
    final candidates = media.where((m) => m['media_type'] == 'photo').toList();
    final indexed = candidates.asMap().entries.toList()
      ..sort((a, b) {
        final av = num.tryParse('${a.value['sort_order'] ?? a.value['display_order'] ?? 0}') ?? 0;
        final bv = num.tryParse('${b.value['sort_order'] ?? b.value['display_order'] ?? 0}') ?? 0;
        final order = av.compareTo(bv);
        return order != 0 ? order : a.key.compareTo(b.key);
      });
    return indexed.map((e) => e.value).toList();
  }

  void _ccMovePhotoOrder(int from, int to) {
    if (saving || uploadingMedia) return;
    final photos = _ccOrderedPhotos();
    if (from < 0 || from >= photos.length || to < 0 || to >= photos.length || from == to) return;
    final moved = photos.removeAt(from);
    photos.insert(to, moved);
    setState(() {
      for (var i = 0; i < photos.length; i++) {
        photos[i]['sort_order'] = i + 1;
        photos[i]['display_order'] = i + 1;
      }
      _ccPhotoOrderDirty = true;
    });
  }

  // CC_PORTFOLIO_INLINE_ORDER_V2: one gallery, inline ordering and existing V4 Save.

  Widget _portfolioCarousel(
      {required String title,
        required List<Map<String, dynamic>> items,
        required String emptyText,
        required bool isVideo}) {
    final uploadType = isVideo ? 'video' : 'photo';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
            child: Text('$title (${items.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800))),
        const SizedBox(width: 4),
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: chip,
            shape: BoxShape.circle,
            border: Border.all(color: gold.withOpacity(0.8), width: 1.0),
          ),
          child: InkWell(
            onTap: () {
              final controller =
              isVideo ? _videoScrollController : _imageScrollController;
              if (!controller.hasClients) return;
              controller.animateTo(
                (controller.offset - 170)
                    .clamp(0.0, controller.position.maxScrollExtent),
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
              );
            },
            customBorder: const CircleBorder(),
            child: const Center(
              child: Icon(Icons.chevron_left_rounded, color: gold, size: 16),
            ),
          ),
        ),
        const SizedBox(width: 3),
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: chip,
            shape: BoxShape.circle,
            border: Border.all(color: gold.withOpacity(0.8), width: 1.0),
          ),
          child: InkWell(
            onTap: () {
              final controller =
              isVideo ? _videoScrollController : _imageScrollController;
              if (!controller.hasClients) return;
              controller.animateTo(
                (controller.offset + 170)
                    .clamp(0.0, controller.position.maxScrollExtent),
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
              );
            },
            customBorder: const CircleBorder(),
            child: const Center(
              child: Icon(Icons.chevron_right_rounded, color: gold, size: 16),
            ),
          ),
        ),
        const SizedBox(width: 6),
        OutlinedButton.icon(
            onPressed: saving
                ? null
                : (isVideo ? () => pickMedia(uploadType) : pickMultipleImages),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              visualDensity: VisualDensity.compact,
              side: const BorderSide(color: borderColor),
              foregroundColor: gold,
            ),
            icon: Icon(
                isVideo
                    ? Icons.video_library_outlined
                    : Icons.add_photo_alternate_outlined,
                size: 15),
            label: Text(isVideo ? '+ Add Video' : '+ Add Images',
                style: const TextStyle(fontSize: 12))),
      ]),
      if (!isVideo) const Padding(padding: EdgeInsets.only(top: 6), child: Text('JPEG, PNG, WebP · Max 300 KB per image. Larger images are automatically optimized.', style: TextStyle(fontSize: 11, color: Colors.white70))),
      for (var i = 0; i < items.length; i++)
        if (isVideo && items[i]['media_unlock_date'] != null)
          Row(children: [Expanded(child: Text('${i + 1}. ${items[i]['title'] ?? 'Media'}', maxLines: 1, overflow: TextOverflow.ellipsis)), _ccMediaUnlockLabel(items[i])]),
      // CC_PORTFOLIO_INLINE_ORDER_V2: no separate duplicate photo gallery.
      if (!isVideo && items.length > 1) ...[
        const SizedBox(height: 7),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
          const Text('Long-press a photo to drag, or use its arrows to reorder.',
              style: TextStyle(color: Colors.white70, fontSize: 10.5)),
          const Text(
            'Order changes stay in this editor until you save the profile.',
            style: TextStyle(color: gold, fontSize: 10.5),
          ),
        ]),
        if (_ccPhotoOrderDirty)
          const Padding(
            padding: EdgeInsets.only(top: 3),
            child: Text('Unsaved order · saves using your existing V4 Profile Save',
              style: TextStyle(color: gold, fontSize: 10.5)),
          ),
      ],
      const SizedBox(height: 9),
      if (items.isEmpty)
        Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor)),
            child:
            Text(emptyText, style: const TextStyle(color: Colors.white60)))
      else
        SizedBox(
            height: isVideo ? 190 : 226,
            child: ListView.separated(
                controller:
                isVideo ? _videoScrollController : _imageScrollController,
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final m = items[index];
                  final type = '${m['media_type'] ?? ''}';
                  final assetId = '${m['asset_id'] ?? ''}';
                  final url = _ccPendingImages.containsKey(_mediaStorageKey(m)) ? '' : _mediaUrl(m);
                  // A locally prepared JPEG has no committed media URL yet.
                  // Show the bytes we already captured from ImagePicker.
                  final stagedImageBytes = !isVideo && m['is_staged'] == true
                      ? _stagedImagePreviews[_mediaStorageKey(m)]
                      : null;
                  final savedBinding = isVideo ? _ccSavedVideoBinding(m) : null;
                  final tile = SizedBox(
                      width: 150,
                      child: Container(
                          decoration: BoxDecoration(
                              color: panel,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: borderColor)),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () =>
                                          _showPortfolioMediaFullScreen(
                                            url: url,
                                            isVideo: isVideo,
                                            headers: _privateMediaHeaders(),
                                            title:
                                            '${m['title'] ?? (isVideo ? 'Video' : 'Image')}',
                                            playbackKind: savedBinding?.key,
                                            playbackRecordId: savedBinding?.value,
                                            localPreviewPath: '${m['_local_preview_path'] ?? ''}',
                                            localImageBytes: stagedImageBytes,
                                          ),
                                      child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            if ('${m['_local_preview_path'] ?? ''}'.isNotEmpty)
  _CcStagedVideoPoster(path: '${m['_local_preview_path'] ?? ''}')
else if (isVideo && savedBinding != null)
                                              _CcSavedVideoPoster(kind: savedBinding.key, recordId: savedBinding.value)
else if (!isVideo && stagedImageBytes != null)
                                              Image.memory(
                                                stagedImageBytes,
                                                fit: BoxFit.cover,
                                                alignment: Alignment.topCenter,
                                                cacheWidth: 1024,
                                              )
else if (!isVideo && url.isNotEmpty)
                                              ccImageNetwork(
                                                url,
                                                headers:
                                                _privateMediaHeaders(),
                                                fit: BoxFit.cover,
                                                alignment:
                                                Alignment.topCenter,
                                                errorBuilder: (_, __, ___) =>
                                                const ColoredBox(
                                                    color: chip,
                                                    child: Icon(
                                                        Icons.image_outlined,
                                                        color: gold,
                                                        size: 34)),
                                                cacheWidth: 1024,
                                              )
                                            else if (!isVideo)
                                              const ColoredBox(color: chip, child: Center(child: Icon(Icons.image_outlined, color: gold, size: 42)))
                                            else
                                              const ColoredBox(color: chip, child: Center(child: Icon(Icons.play_circle_fill, color: gold, size: 42))),
                                            if (isVideo)
                                              const Center(
                                                  child: Icon(
                                                      Icons.play_circle_fill,
                                                      color: Colors.white,
                                                      size: 38)),
                                            if (!isVideo)
                                              Positioned(
                                                left: 6,
                                                top: 6,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: panel.withOpacity(.92),
                                                    borderRadius: BorderRadius.circular(7),
                                                    border: Border.all(color: gold.withOpacity(.7)),
                                                  ),
                                                  child: Text('#${index + 1}${index == 0 ? ' · FIRST' : ''}',
                                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                                                ),
                                              ),
                                            Positioned(
                                                right: 0,
                                                top: 0,
                                                child: Row(
                                                    mainAxisSize:
                                                    MainAxisSize.min,
                                                    children: [
                                                      if (isVideo)
                                                        IconButton(
                                                            visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                            tooltip:
                                                            'Feature video',
                                                            onPressed: () =>
                                                                setState(() {
                                                                  for (final item
                                                                  in media) {
                                                                    item['is_featured'] =
                                                                        identical(
                                                                            item,
                                                                            m);
                                                                  }
                                                                }),
                                                            icon: Icon(
                                                                m['is_featured'] ==
                                                                    true
                                                                    ? Icons.star
                                                                    : Icons
                                                                    .star_border,
                                                                color: gold,
                                                                size: 20)),
                                                      IconButton(
                                                          visualDensity:
                                                          VisualDensity
                                                              .compact,
                                                          tooltip: 'Rename',
                                                          onPressed: () async {
                                                            final controller =
                                                            TextEditingController(
                                                                text:
                                                                '${m['title'] ?? ''}');
                                                            final newTitle =
                                                            await showDialog<
                                                                String>(
                                                              context: context,
                                                              builder:
                                                                  (dialogContext) =>
                                                                  AlertDialog(
                                                                    backgroundColor:
                                                                    panel,
                                                                    shape:
                                                                    RoundedRectangleBorder(
                                                                      borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                          14),
                                                                      side: const BorderSide(
                                                                          color:
                                                                          borderColor),
                                                                    ),
                                                                    title: Text(
                                                                        isVideo
                                                                            ? 'Rename video'
                                                                            : 'Rename image',
                                                                        style: const TextStyle(
                                                                            color: Colors
                                                                                .white)),
                                                                    content:
                                                                    TextField(
                                                                      controller:
                                                                      controller,
                                                                      autofocus:
                                                                      true,
                                                                      maxLength: 80,
                                                                      style: const TextStyle(
                                                                          color: Colors
                                                                              .white),
                                                                      decoration: const InputDecoration(
                                                                          labelText:
                                                                          'Display name',
                                                                          labelStyle:
                                                                          TextStyle(
                                                                              color: Colors.white70)),
                                                                    ),
                                                                    actions: [
                                                                      TextButton(
                                                                          onPressed: () =>
                                                                              Navigator.pop(
                                                                                  dialogContext),
                                                                          child: const Text(
                                                                              'Cancel')),
                                                                      FilledButton(
                                                                          onPressed: () => Navigator.pop(
                                                                              dialogContext,
                                                                              controller
                                                                                  .text
                                                                                  .trim()),
                                                                          child: const Text(
                                                                              'Save')),
                                                                    ],
                                                                  ),
                                                            );
                                                            await Future.delayed(
                                                                const Duration(
                                                                    milliseconds:
                                                                    50));
                                                            if (!mounted)
                                                              return;
                                                            controller
                                                                .dispose();
                                                            if (newTitle !=
                                                                null &&
                                                                newTitle
                                                                    .isNotEmpty &&
                                                                mounted) {
                                                              setState(() {
                                                                m['title'] =
                                                                    newTitle;
                                                              });
                                                              // Title remains staged until the cloud save transaction.
                                                            }
                                                          },
                                                          icon: const Icon(
                                                              Icons
                                                                  .edit_outlined,
                                                              color: Colors
                                                                  .white70,
                                                              size: 18)),
                                                      IconButton(
                                                          visualDensity:
                                                          VisualDensity
                                                              .compact,
                                                          tooltip: 'Delete',
                                                          onPressed: _ccMediaLocked(m) ? null : () =>
                                                              setState(() {
                                                                if (ActorProfileRules
                                                                    .isValidAssetId(
                                                                    assetId))
                                                                  removedMediaAssetIds
                                                                      .add(
                                                                      assetId);
                                                                _markMediaForRetirement(m);
                                                                media.remove(m);
                                                                error = null;
                                                              }),
                                                          icon: const Icon(
                                                              Icons
                                                                  .delete_outline,
                                                              color: Colors
                                                                  .redAccent,
                                                              size: 20)),
                                                    ])),
                                          ])),
                                ),
                                if (!isVideo)
                                  SizedBox(
                                    height: 36,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: [
                                        IconButton(
                                          tooltip: 'Move earlier',
                                          icon: const Icon(Icons.chevron_left, size: 21),
                                          color: gold,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 34, minHeight: 32),
                                          onPressed: index == 0 || saving || uploadingMedia
                                              ? null : () => _ccMovePhotoOrder(index, index - 1),
                                        ),
                                        const Icon(Icons.drag_indicator, size: 17, color: Colors.white54),
                                        IconButton(
                                          tooltip: 'Move later',
                                          icon: const Icon(Icons.chevron_right, size: 21),
                                          color: gold,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 34, minHeight: 32),
                                          onPressed: index == items.length - 1 || saving || uploadingMedia
                                              ? null : () => _ccMovePhotoOrder(index, index + 1),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (isVideo)
                                  Padding(
                                      padding:
                                      const EdgeInsets.fromLTRB(8, 7, 8, 2),
                                      child: Text('${m['title'] ?? type}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700))),
                                if (isVideo &&
                                    m['processing_status'] == 'processing')
                                  const Padding(
                                      padding: EdgeInsets.fromLTRB(8, 0, 8, 6),
                                      child: Text('Preparing video…',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              color: Colors.white60,
                                              fontSize: 10))),
                              ])));
                  if (isVideo) return tile;
                  // Long press drags the SAME image visible in the gallery.
                  // No duplicate image strip or separate media data source.
                  return DragTarget<int>(
                    onWillAcceptWithDetails: (details) => !saving && !uploadingMedia &&
                        details.data >= 0 && details.data < items.length && details.data != index,
                    onAcceptWithDetails: (details) => _ccMovePhotoOrder(details.data, index),
                    builder: (context, candidates, rejected) => LongPressDraggable<int>(
                      data: index,
                      maxSimultaneousDrags: saving || uploadingMedia ? 0 : 1,
                      feedback: Material(
                        color: Colors.transparent,
                        child: Container(
                          width: 130, height: 170,
                          decoration: BoxDecoration(
                            color: panel,
                            border: Border.all(color: gold, width: 2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: url.isEmpty
                              ? const Icon(Icons.photo_outlined, color: gold)
                              : ccImageNetwork(url, headers: _privateMediaHeaders(), fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(Icons.photo_outlined, color: gold)),
                        ),
                      ),
                      child: Opacity(opacity: candidates.isEmpty ? 1 : .7, child: tile),
                    ),
                  );
                })),
    ]);
  }

  /// The user can type an 8-digit DOB; separators are inserted automatically.
  /// The calendar button is a separate alternative for touch-first entry.
  Future<void> _chooseDateOfBirth() async {
    if (saving) return;
    final initialDate =
        _parseDateOfBirth(ctrl('date_of_birth').text) ?? DateTime(1995, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1930),
      lastDate: DateTime.now(),
      // Avoid the platform's locale-dependent unformatted text-entry dialog.
      // Manual DD/MM/YYYY keyboard entry remains available in the form field.
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF8B20F5),
            onPrimary: Colors.white,
            surface: Color(0xFF181222),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        ctrl('date_of_birth').text =
        '${picked.day.toString().padLeft(2, '0')}/'
            '${picked.month.toString().padLeft(2, '0')}/'
            '${picked.year.toString().padLeft(4, '0')}';
        _mandatoryFieldErrors.remove('date_of_birth');
      });
    }
  }

  Widget _dobPicker() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: TextFormField(
        controller: ctrl('date_of_birth'),
        enabled: !saving,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: const [_DobDdMmYyyyFormatter()],
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: dec(
          'Date of Birth (DD/MM/YYYY) *',
          hasMandatoryError: _mandatoryFieldErrors.contains('date_of_birth'),
          prefixIcon: const Icon(Icons.cake_outlined, color: gold),
        ).copyWith(
          hintText: 'DD/MM/YYYY',
          suffixIcon: IconButton(
            tooltip: 'Choose date from calendar',
            icon: const Icon(Icons.calendar_month_outlined, color: gold),
            onPressed: saving ? null : _chooseDateOfBirth,
          ),
        ),
        onChanged: (_) {
          if (_mandatoryFieldErrors.contains('date_of_birth')) {
            setState(() => _mandatoryFieldErrors.remove('date_of_birth'));
          }
        },
      ),
    );
  }

  Widget _collaborationSelector() {
    final val = c['open_to_collaborate']?.text.trim();
    final current = (val == 'true' || val == 'false') ? val : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        // CC_RESPONSIVE_DROPDOWNS_V2: compact selected values, full menu labels preserved.
        selectedItemBuilder: (context) => const [
          Text('Select preference', maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('Yes', maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('No', maxLines: 1, overflow: TextOverflow.ellipsis),
        ],

        value: current,
        dropdownColor: RuntimeTheme.dropdownSurface(context,panel),
        iconEnabledColor: RuntimeTheme.dropdownArrow(context),
        style: RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white,fontSize:14)),
        decoration: dec('Open for Collaboration *',
            hasMandatoryError:
            _mandatoryFieldErrors.contains('open_to_collaborate'),
            prefixIcon: const Icon(Icons.handshake_outlined, color: gold)),
        items: const [
          DropdownMenuItem(
              value: '', child: Text('Select collaboration preference')),
          DropdownMenuItem(
              value: 'true', child: Text('Yes (Open for Collaboration)')),
          DropdownMenuItem(
              value: 'false', child: Text('No (Not Open for Collaboration)')),
        ],
        onChanged: saving
            ? null
            : (v) => setState(() {
          c
              .putIfAbsent(
              'open_to_collaborate', () => TextEditingController())
              .text = v ?? '';
          _mandatoryFieldErrors.remove('open_to_collaborate');
        }),
      ),
    );
  }

  // UI-only presentation of the established five-step editor.
  // Every step still renders its original _stepBody() widgets, preserving
  // the existing controllers, upload flows, validation and save behavior.
  Widget _cineProfileAccordion() {
    const accent = Color(0xFF9729EF);
    const outline = Color(0xFF443050);
    const tileFill = Color(0xFF21192A);
    const inactiveText = Color(0xFFE4D5F1);
    const stepIcons = <IconData>[
      Icons.badge_outlined,
      Icons.edit_outlined,
      Icons.perm_media_outlined,
      Icons.movie_filter_outlined,
      Icons.send_outlined,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5, bottom: 17),
          child: Row(
            children: [
              const Icon(Icons.person_add_alt_1_rounded,
                  color: accent, size: 23),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Create Professional User Profile',
                  style: const TextStyle(
                    color: accent,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(color: outline, height: 1),
        const SizedBox(height: 15),
        for (var i = 0; i < titles.length; i++) ...[
          Builder(builder: (context) {
            final expanded = step == i && !_profileAccordionCollapsed;
            return Container(
              key: _profileSectionKeys[i],
              margin: const EdgeInsets.only(bottom: 9),
              decoration: BoxDecoration(
                color: tileFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: expanded ? accent : outline,
                  width: expanded ? 1.3 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: (saving || uploadingMedia)
                          ? null
                          : () {
                        FocusScope.of(context).unfocus();
                        final shouldScrollToTop =
                            step != i || _profileAccordionCollapsed;
                        setState(() {
                          if (step == i) {
                            _profileAccordionCollapsed =
                            !_profileAccordionCollapsed;
                          } else {
                            step = i;
                            _profileAccordionCollapsed = false;
                          }
                        });
                        if (shouldScrollToTop) {
                          _scrollToProfileSection(i);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 13),
                        child: Row(
                          children: [
                            Container(
                              height: 27,
                              width: 27,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: accent.withOpacity(0.17),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: Color(0xFFEBD3FF),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Icon(stepIcons[i], color: inactiveText, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                titles[i],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Icon(
                              expanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: inactiveText,
                              size: 21,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (expanded) ...[
                    const Divider(height: 1, color: outline),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(9, 13, 9, 5),
                      child: _stepBody(),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _stepBody() {
    switch (step) {
      case 0:
        return Column(children: [
          section(
              'Basic Profile',
              [
                const SizedBox(height: 8),
                Row(children: [
                  _profileImageTile(
                      'profile_photo', 'Profile photo', Icons.person_outline),
                  const SizedBox(width: 10),
                  _profileImageTile(
                      'cover_photo', 'Cover photo', Icons.panorama_outlined),
                ]),
                const Padding(padding: EdgeInsets.only(top: 8), child: Text('Profile and cover photos: JPEG, PNG, WebP. Max 300 KB each. Larger images are automatically optimized.', style: TextStyle(fontSize: 11, color: Colors.white70))),
                const SizedBox(height: 16),
                field('display_name', 'Display / Professional Name',
                    required: true, hint: 'Name shown to the industry'),
                field('full_name', 'Full legal name', required: true),
                KeyedSubtree(
                    key: _mandatoryFieldKeys['primary_craft'],
                    child: craftPicker()),
                field('headline', 'Professional headline',
                    hint: 'Actor | Performer | Storyteller'),
                KeyedSubtree(
                    key: _mandatoryFieldKeys['date_of_birth'],
                    child: _dobPicker()),
                _baseIndustrySelector(),
                field('union_card', 'Industry Union Card Number',
                    hint: 'e.g. MAA-10284 / TFFC-8840',
                    prefixIcon: const Icon(Icons.badge_outlined, color: gold)),
                KeyedSubtree(
                    key: _mandatoryFieldKeys['city'], child: _citySelector()),
                Row(children: [
                  Expanded(
                      key: _mandatoryFieldKeys['state'],
                      child: field('state', 'State *',
                          required: true,
                          readOnly: true,
                          hint: 'Auto-filled from City')),
                  const SizedBox(width: 10),
                  Expanded(
                      key: _mandatoryFieldKeys['country'],
                      child: field('country', 'Country *',
                          required: true,
                          readOnly: true,
                          hint: 'Auto-filled from City')),
                ]),
              ],
              icon: Icons.badge_outlined),
        ]);
      case 1:
        return Column(children: [
          section(
              'About You',
              [
                field('biography', 'Biography',
                    lines: 4,
                    hint: 'Tell casting directors about your journey...'),
                KeyedSubtree(
                  key: _mandatoryFieldKeys['gender_identity'],
                  child: _masterDropdown(
                      'gender_identity', 'Gender *', genderOptions,
                      allowBlank: false, useOptionLabelAsValue: true),
                ),
                // All crafts: Gender and Industry Age are universally visible.
                KeyedSubtree(
                  key: _mandatoryFieldKeys['industry_age_years'],
                  child: field(
                    'industry_age_years',
                    'Industry Age (Years) *',
                    hint: 'e.g. 25–45 years',
                  ),
                ),
                if (_hasActorCraft) ...[
                field('height_cm', 'Height (cm)',
                    keyboard: TextInputType.number),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _masterDropdown(
                        'eye_color',
                        'Eye colour',
                        eyeColorOptions,
                        useOptionLabelAsValue: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _masterDropdown(
                        'hair_color',
                        'Hair colour',
                        hairColorOptions,
                        useOptionLabelAsValue: true,
                      ),
                    ),
                  ],
                ),
                _masterDropdown(
                    'body_type', 'Build / body type', bodyTypeOptions,
                    useOptionLabelAsValue: true),
                ],
              ],
              icon: Icons.person_outline),
          if (_hasActorCraft) section(
              'Look & Screen Presence',
              [
                _lookPresenceDropdown('overall_look', 'Overall Look'),
                _lookPresenceDropdown('screen_looks', 'Screen Persona'),
                _lookPresenceDropdown('screen_energy', 'Screen Energy'),
                _lookPresenceDropdown('facial_aapearance', 'Facial Appearance'),
              ],
              icon: Icons.visibility_outlined),
          section(
              _hasActorCraft ? 'Languages & Skills' : 'Languages, Skills & Talents',
              [
                KeyedSubtree(
                    key: _mandatoryFieldKeys['languages_spoken'],
                    child: _languageSelector()),
                if (_hasActorCraft)
                  field('accents', 'Accents / dialects',
                      hint: 'Telangana, Rayalaseema, Neutral'),
                field('skills', 'Skills',
                    hint: 'Improvisation, Method acting'),
                field('talents', 'Special talents',
                    hint: 'Dance, singing, martial arts'),
                field('social_imdb', 'IMDb Profile URL',
                    hint: 'e.g. https://www.imdb.com/name/nm...'),
                field('social_wikipedia', 'Wikipedia Page URL',
                    hint: 'e.g. https://en.wikipedia.org/wiki/...'),
              ],
              icon: Icons.school_outlined),
        ]);
      case 2:
        final showreels =
        media.where((m) => m['media_type'] == 'showreel').toList();
        final photos = _ccOrderedPhotos();
        return Column(children: [
          section(
              'Showcase Your Work',
              [
                const Text(
                  'Add one external showreel and upload your portfolio photos. External videos remain subject to provider visibility.',
                  style: TextStyle(
                      color: Colors.white70, height: 1.4, fontSize: 12),
                ),
                const SizedBox(height: 14),
                const Text('Showreel',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                _externalShowreelButtons(showreels),
                const SizedBox(height: 8),
                if (_hasLegacyShowreel) const Text('Remove the legacy showreel before adding a replacement.', style: TextStyle(color: Colors.white60, fontSize: 11)),
                if (showreels.isNotEmpty)
                  CcShowreelCarousel(items: showreels.map((m) {
                    final external = CcExternalShowreel.parse(_mediaStorageKey(m), '${m['title'] ?? 'Showreel'}');
                    if (external != null) return _externalShowreelCard(m, external);
                    final assetId = '${m['asset_id'] ?? ''}';
                    final url = _mediaUrl(m);
                    return Container(
                      height: 140,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: panel,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: gold, width: 1.2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(fit: StackFit.expand, children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _showPortfolioMediaFullScreen(
                            url: url,
                            isVideo: true,
                            headers: _privateMediaHeaders(),
                            title: '${m['title'] ?? 'Showreel'}',
                            playbackKind: 'showreel',
                            playbackRecordId: '${m['id'] ?? ''}',
                            localPreviewPath: '${m['_local_preview_path'] ?? ''}',
                          ),
                          child: Stack(fit: StackFit.expand, children: [
                            if ('${m['_local_preview_path'] ?? ''}'.isNotEmpty)
  _CcStagedVideoPoster(path: '${m['_local_preview_path'] ?? ''}')
else if (assetId.isNotEmpty) _CcSavedVideoPoster(kind: 'showreel', recordId: '${m['id'] ?? ''}')
else
                              const ColoredBox(
                                  color: chip,
                                  child: Center(
                                      child: Icon(Icons.play_circle_fill,
                                          color: gold, size: 42))),
                            const Center(
                                child: Icon(Icons.play_circle_fill,
                                    color: Colors.white, size: 38)),
                          ]),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Rename',
                                  onPressed: () async {
                                    final controller = TextEditingController(
                                        text: '${m['title'] ?? ''}');
                                    final newTitle = await showDialog<String>(
                                      context: context,
                                      builder: (dialogContext) => AlertDialog(
                                        backgroundColor: panel,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(14),
                                          side: const BorderSide(
                                              color: borderColor),
                                        ),
                                        title: const Text('Rename showreel',
                                            style:
                                            TextStyle(color: Colors.white)),
                                        content: TextField(
                                          controller: controller,
                                          autofocus: true,
                                          maxLength: 80,
                                          style: const TextStyle(
                                              color: Colors.white),
                                          decoration: const InputDecoration(
                                              labelText: 'Display name',
                                              labelStyle: TextStyle(
                                                  color: Colors.white70)),
                                        ),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dialogContext),
                                              child: const Text('Cancel')),
                                          FilledButton(
                                              onPressed: () => Navigator.pop(
                                                  dialogContext,
                                                  controller.text.trim()),
                                              child: const Text('Save')),
                                        ],
                                      ),
                                    );
                                    await Future.delayed(
                                        const Duration(milliseconds: 50));
                                    if (!mounted) return;
                                    controller.dispose();
                                    if (newTitle != null &&
                                        newTitle.isNotEmpty) {
                                      setState(() {
                                        m['title'] = newTitle;
                                      });
                                      // Title remains staged until the cloud save transaction.
                                    }
                                  },
                                  icon: const Icon(Icons.edit_outlined,
                                      color: Colors.white70, size: 18)),
                              TextButton.icon(
                                onPressed: saving || uploadingMedia || _ccMediaLocked(m)
                                    ? null
                                    : () => _confirmDeleteShowreel(m),
                                style: TextButton.styleFrom(
                                  backgroundColor: const Color(0xE6150D1E),
                                  foregroundColor: Colors.redAccent,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon:
                                const Icon(Icons.delete_outline, size: 17),
                                label: const Text('Delete Showreel',
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 7),
                            decoration:
                            BoxDecoration(color: panel.withOpacity(0.9)),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m['title'] ?? 'Showreel'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700)),
                                _ccVideoUnlockStatusLabel(m),
                              ],
                            ),
                          ),
                        ),
                      ]),
                    );
                  }).toList()),
                const SizedBox(height: 18),
                _portfolioCarousel(
                    title: 'Images',
                    items: photos,
                    emptyText: 'Add images to your portfolio.',
                    isVideo: false),
              ],
              icon: Icons.video_library_outlined),
        ]);
      case 3:
        return Column(children: [
          section(
              'Filmography',
              [
                const Text(
                  'Add your filmography, roles, education, training and awards. Empty entries are ignored.',
                  style: TextStyle(
                      color: Colors.white70, fontSize: 12, height: 1.4),
                ),
                const SizedBox(height: 12),
                ...credits.asMap().entries.map((entry) {
                  final row = entry.value;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: panel,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(children: [
                      Row(children: [
                        const Icon(Icons.movie_creation_outlined, color: gold),
                        const SizedBox(width: 8),
                        Expanded(
                            child: DropdownButtonFormField<String>(
        isExpanded: true,
                              value: experienceTypeOptions.any((opt) =>
                              _optionValue(opt) == row['entry_type'])
                                  ? row['entry_type'] as String
                                  : (experienceTypeOptions.isNotEmpty
                                  ? _optionValue(experienceTypeOptions.first)
                                  : 'film'),
                              dropdownColor: RuntimeTheme.dropdownSurface(context,panel),
        iconEnabledColor: RuntimeTheme.dropdownArrow(context),
        style: RuntimeTheme.dropdownText(context,const TextStyle(color:Colors.white,fontSize:13)),
                              decoration: dec('Experience type'),
                              items: experienceTypeOptions
                                  .map((option) => DropdownMenuItem<String>(
                                value: _optionValue(option),
                                child: Text(_optionLabel(option)),
                              ))
                                  .toList(),
                              onChanged: (v) => setState(() => row['entry_type'] =
                                  v ??
                                      (experienceTypeOptions.isNotEmpty
                                          ? _optionValue(
                                          experienceTypeOptions.first)
                                          : 'film')),
                            )),
                        IconButton(
                          tooltip: 'Delete experience entry',
                          onPressed: _ccMediaLocked(row) ? null : () => setState(() {
                            // Remove associated project media from this draft
                            // before the filmography row disappears.
                            final matching = media.where((m) =>
                                m['credit_index'] == entry.key).toList();
                            for (final item in matching) {
                              _markMediaForRetirement(item);
                              media.remove(item);
                            }
                            if (credits.length > 1) {
                              final removed = credits.removeAt(entry.key);
                              for (final item in media) {
                                final idx = item['credit_index'];
                                if (idx is int && idx > entry.key) {
                                  item['credit_index'] = idx - 1;
                                }
                              }
                              for (final value in removed.values) {
                                if (value is TextEditingController) {
                                  value.dispose();
                                }
                              }
                            } else {
                              (row['title'] as TextEditingController?)?.clear();
                              (row['organization'] as TextEditingController?)
                                  ?.clear();
                              (row['role'] as TextEditingController?)?.clear();
                              (row['year'] as TextEditingController?)?.clear();
                              (row['award'] as TextEditingController?)?.clear();
                              row['media_asset_id'] = null;
                              row['media_asset_ids'] = null;
                              row['media_storage_key'] = null;
                            }
                          }),
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.redAccent),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: row['title'] as TextEditingController,
                        style:
                        const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: dec('Title / project / qualification'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller:
                        row['organization'] as TextEditingController,
                        style:
                        const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: dec('Production / institution'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: row['role'] as TextEditingController,
                        style:
                        const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: dec('Role / description'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: row['year'] as TextEditingController,
                        keyboardType: TextInputType.number,
                        style:
                        const TextStyle(color: Colors.white, fontSize: 14),
                        onChanged: (_) => setState(() =>
                            _invalidReleaseYearCreditIndexes.remove(entry.key)),
                        decoration: dec('Release year (optional)',
                            hint: '1960–${DateTime.now().year + 3}',
                            validationError: _invalidReleaseYearCreditIndexes
                                .contains(entry.key)
                                ? 'Use 1960–${DateTime.now().year + 3}'
                                : null),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: row['award'] as TextEditingController,
                        style:
                        const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: dec('Award / recognition (optional)'),
                      ),
                      const SizedBox(height: 12),
                      _creditVideosSection(entry.key, row),
                    ]),
                  );
                }),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => setState(addCredit),
                    icon: const Icon(Icons.add),
                    label: const Text('Add credit / qualification'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: gold,
                      side: const BorderSide(color: borderColor),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ],
              icon: Icons.workspace_premium_outlined),
        ]);
      default:
        return Column(children: [
          section(
              'Work Media & Availability',
              [
                KeyedSubtree(
                    key: _mandatoryFieldKeys['open_to'],
                    child: _openToSelector()),
                const SizedBox(height: 10),
                KeyedSubtree(
                    key: _mandatoryFieldKeys['availability'],
                    child: _availabilitySelector()),
                const SizedBox(height: 10),
                KeyedSubtree(
                    key: _mandatoryFieldKeys['open_to_collaborate'],
                    child: _collaborationSelector()),
              ],
              icon: Icons.work_outline),
          section(
              'Representation',
              [
                field('representation_name', 'Representative name',
                    hint: 'Agent, manager or representative'),
                field('representation_email', 'Agency / representative email',
                    keyboard: TextInputType.emailAddress),
                field('representation_phone', 'Representative phone',
                    keyboard: TextInputType.phone),
              ],
              icon: Icons.groups_2_outlined),
          section(
              'Contact Preference',
              [_contactPreferenceSelector()],
              icon: Icons.mail_outline),
          section(
              'Social Links',
              [
                field('social_instagram', 'Instagram URL'),
                field('social_youtube', 'YouTube URL'),
                field('social_website', 'Website / portfolio URL'),
              ],
              icon: Icons.link),
          section(
              'Profile Visibility',
              [
                const Text('Choose who can view your professional profile.',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 8),
                ...[
                  (
                  'draft',
                  'Save as draft',
                  'Only you can see your profile.',
                  Icons.edit_note
                  ),
                  (
                  'published',
                  'Publish my profile',
                  'Visible in the Cine Connect directory.',
                  Icons.public
                  ),
                  (
                  'hidden',
                  'Hide my profile',
                  'Remove your profile from the directory.',
                  Icons.visibility_off_outlined
                  ),
                ].map((item) => Material(
                  color: panel,
                  child: RadioListTile<String>(
                    value: item.$1,
                    groupValue: status,
                    activeColor: gold,
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.$2,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600)),
                    subtitle: Text(item.$3,
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 11)),
                    secondary: Icon(item.$4, color: gold),
                    onChanged: (v) => setState(() {
                      status = v!;
                      _publicationEdited = true;
                    }),
                  ),
                )),
                const SizedBox(height: 5),
                const Text(
                  'Representative contact information is owner-only. Existing media visibility is preserved. New media remains private until approved.',
                  style: TextStyle(
                      color: Colors.white54, fontSize: 11, height: 1.4),
                ),
              ],
              icon: Icons.visibility_outlined),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _ccSaveConfirmed || (!saving && !uploadingMedia && !_ccImageChanges),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !saving && !uploadingMedia && _ccImageChanges) {
          _ccConfirmDiscard();
        }
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF09080E),
      appBar: widget.isEmbedded
          ? null
          : AppBar(
        leading: IconButton(
          icon:
          const Icon(Icons.arrow_back, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        // Use the same approved masthead asset as the Home AppBar.
        // Do not recreate the logo from app_icon.png and RichText.
        titleSpacing: 0,
        title: LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            width: constraints.maxWidth,
            height: 46,
            child: Image.asset(
              'assets/branding/cine_connect_appbar_logo.png',
              width: constraints.maxWidth,
              height: 46,
              fit: BoxFit.fill,
              alignment: Alignment.centerLeft,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, __, ___) => const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'CINE CONNECT',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFFBB57FF),
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ),
        ),
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none,
                    color: Colors.white, size: 26),
                onPressed: () {},
              ),
              Positioned(
                right: 10,
                top: 8,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                      color: Color(0xFFFF3B30), shape: BoxShape.circle),
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {},
          ),
        ],
        backgroundColor: panel,
        elevation: 0,
      ),
      resizeToAvoidBottomInset: true,
      body: loading
          ? const Center(child: CircularProgressIndicator(color: gold))
          : Form(
        key: _formKey,
        child: Column(
          children: [
            if (uploadingMedia || saving)
              const LinearProgressIndicator(
                  color: gold, backgroundColor: chip),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.redAccent.withOpacity(0.45),
                    ),
                  ),
                  child: Text(
                    error!,
                    style: const TextStyle(
                      color: Color(0xFFFF8D9B),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  14,
                  9,
                  14,
                  MediaQuery.of(context).viewInsets.bottom > 0 ? 12 : 8,
                ),
                child: _cineProfileAccordion(),
              ),
            ),
            if (!_profileAccordionCollapsed) SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                decoration: const BoxDecoration(
                  color: panel,
                  border: Border(
                    top: BorderSide(color: borderColor),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (step > 0) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: saving
                                  ? null
                                  : () {
                                FocusScope.of(context).unfocus();
                                setState(() {
                                  step--;
                                  _profileAccordionCollapsed =
                                  false;
                                  error = null;
                                });
                                _scrollToProfileSection(step);
                              },
                              icon:
                              const Icon(Icons.arrow_back, size: 17),
                              label: const Text('Back'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(
                                  color: borderColor,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                        ],
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: saving
                                ? null
                                : () async {
                              FocusScope.of(context).unfocus();
                              if (step < 4) {
                                if (step == 0 || step == 1) {
                                  final isCurrentStepValid =
                                  await _validateRequiredFieldsForStep(
                                      step);
                                  if (!isCurrentStepValid) return;
                                }
                                setState(() {
                                  step++;
                                  _profileAccordionCollapsed =
                                  false;
                                  error = null;
                                });
                                _scrollToProfileSection(step);
                              } else {
                                save(status == 'published'
                                    ? 'published'
                                    : status);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: gold,
                              foregroundColor: Colors.black,
                              elevation: 4,
                              shadowColor: gold.withOpacity(0.35),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 11,
                              ),
                            ),
                            child: saving
                                ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.black,
                              ),
                            )
                                : Row(
                              mainAxisAlignment:
                              MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    step < 4
                                        ? 'Next: ${titles[step + 1]}'
                                        : 'Save Your Profile',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.arrow_forward,
                                  size: 17,
                                  color: Colors.black,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    // TextButton.icon(
                    //   onPressed: saving
                    //       ? null
                    //       : () {
                    //           FocusScope.of(context).unfocus();
                    //           save('draft');
                    //         },
                    //   icon: const Icon(Icons.save_outlined, size: 16),
                    //   label: const Text('Save as Draft'),
                    //   style: TextButton.styleFrom(
                    //     foregroundColor: gold,
                    //     visualDensity: VisualDensity.compact,
                    //     padding: const EdgeInsets.symmetric(
                    //       horizontal: 12,
                    //       vertical: 1,
                    //     ),
                    //     minimumSize: const Size(0, 28),
                    //   ),
                    // ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ));
  }
}


/// A temporary, device-only poster for a newly selected video.
/// Does not create an HLS ticket, upload a JPEG, or persist a local path.
/// The existing video_player dependency supplies the decoded first frame.

/// Renders a paused frame from V4's EXISTING authorized HLS stream.
/// No original MP4 URL, storage key, or media ticket is exposed to a widget URL.
/// The matching V4 owner/record/kind access checks are performed by FastAPI.
class _CcSavedVideoPoster extends StatelessWidget {
  final String kind;
  final String recordId;
  const _CcSavedVideoPoster({required this.kind, required this.recordId});

  @override
  Widget build(BuildContext context) {
    final ownerId = Supabase.instance.client.auth.currentUser?.id ?? '';
    return CcV4VideoPoster(ownerId: ownerId, kind: kind, recordId: recordId);
  }
}

class _CcStagedVideoPoster extends StatefulWidget {
  final String path;

  const _CcStagedVideoPoster({required this.path});

  @override
  State<_CcStagedVideoPoster> createState() => _CcStagedVideoPosterState();
}

class _CcStagedVideoPosterState extends State<_CcStagedVideoPoster> {
  VideoPlayerController? _posterController;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant _CcStagedVideoPoster oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.path != oldWidget.path) {
      _start();
    }
  }

  void _start() {
    final previous = _posterController;
    _posterController = null;
    _ready = false;
    if (previous != null) {
      previous.dispose();
    }
    final path = widget.path;
    if (path.isEmpty) {
      return;
    }
    final controller = VideoPlayerController.file(File(path));
    _posterController = controller;
    _load(controller);
  }

  Future<void> _load(VideoPlayerController controller) async {
    try {
      if (!await File(widget.path).exists()) {
        throw StateError('Local video file unavailable');
      }
      await controller.initialize().timeout(const Duration(seconds: 12));
      if (!mounted || _posterController != controller) return;
      await controller.setVolume(0);
      final duration = controller.value.duration;
      final framePosition = duration > const Duration(milliseconds: 850)
          ? const Duration(milliseconds: 800)
          : Duration.zero;
      await controller.seekTo(framePosition);
      await controller.pause();
      if (!mounted || _posterController != controller) return;
      setState(() => _ready = true);
    } catch (_) {
      if (!mounted || _posterController != controller) return;
      setState(() {});
    }
  }

  @override
  void dispose() {
    _posterController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _posterController;
    if (!_ready || controller == null || !controller.value.isInitialized) {
      return const ColoredBox(
        color: Color(0xFF221A30),
        child: Center(
          child: Icon(Icons.movie_outlined, color: Color(0xFF8B20F5), size: 36),
        ),
      );
    }
    final size = controller.value.size;
    if (size.width <= 0 || size.height <= 0) {
      return const ColoredBox(
        color: Color(0xFF221A30),
        child: Center(child: Icon(Icons.movie_outlined, color: Color(0xFF8B20F5), size: 36)),
      );
    }
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}

class _FullScreenPortfolioVideo extends StatefulWidget {
  final String url;
  final Map<String, String> headers;
  final String title;
   final bool isHls;
   final String? localPath;

  const _FullScreenPortfolioVideo({
    required this.url,
    required this.headers,
    required this.title,
     this.isHls = false,
     this.localPath,
  });

  @override
  State<_FullScreenPortfolioVideo> createState() =>
      _FullScreenPortfolioVideoState();
}

class _FullScreenPortfolioVideoState extends State<_FullScreenPortfolioVideo> {
  late final VideoPlayerController _controller =
      (widget.localPath != null && widget.localPath!.isNotEmpty)
          ? VideoPlayerController.file(File(widget.localPath!))
          : VideoPlayerController.networkUrl(
              Uri.parse(widget.url),
              httpHeaders: widget.headers,
              formatHint: widget.isHls ? VideoFormat.hls : null,
            );
  String? _previewError;
  bool _initializationStarted = false;

  @override
  void initState() {
    super.initState();
    _initializationStarted = true;
    _controller.initialize().timeout(const Duration(seconds: 30)).then((_) {
      if (!mounted) return;
      setState(() {});
      _controller.play();
    }).catchError((Object error) {
      if (!mounted) return;
      setState(() => _previewError =
          'Unable to preview this video on this device. '
          'Try an MP4 encoded with H.264/AAC, or save and use HLS.');
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Stack(
        children: [
          Center(
            child: _controller.value.isInitialized
                ? AspectRatio(
              aspectRatio: _controller.value.aspectRatio > 0
                  ? _controller.value.aspectRatio
                  : 16 / 9,
              child: VideoPlayer(_controller),
            )
                 : _previewError != null || _controller.value.hasError
                     ? const SizedBox.shrink()
                     : const CircularProgressIndicator(),
          ),
          Positioned(
            top: 4,
            right: 8,
            child: IconButton(
              tooltip: 'Close preview',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
            ),
          ),
          if (_controller.value.isInitialized)
            Center(
              child: IconButton(
                iconSize: 56,
                color: Colors.white,
                onPressed: () => setState(() {
                  if (_controller.value.isPlaying) {
                    _controller.pause();
                  } else {
                    _controller.play();
                  }
                }),
                icon: Icon(_controller.value.isPlaying
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_fill),
              ),
            ),
           if (_previewError != null ||
               (_initializationStarted &&
                !_controller.value.isInitialized &&
                _controller.value.hasError))
             Center(
               child: Padding(
                 padding: const EdgeInsets.all(24),
                 child: Text(
                   _previewError ?? 'Unable to play this video.',
                   textAlign: TextAlign.center,
                   style: const TextStyle(color: Colors.white),
                 ),
               ),
             ),
        ],
      ),
    ),
  );
}

class _LocationSearchModal extends StatefulWidget {
  final List<Map<String, dynamic>> locations;
  const _LocationSearchModal({required this.locations});

  @override
  State<_LocationSearchModal> createState() => _LocationSearchModalState();
}

class _LocationSearchModalState extends State<_LocationSearchModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.locations.where((loc) {
      if (_query.isEmpty) return true;
      final city = (loc['city'] ?? '').toString().toLowerCase();
      final state = (loc['state'] ?? '').toString().toLowerCase();
      final country = (loc['country'] ?? '').toString().toLowerCase();
      return city.contains(_query) ||
          state.contains(_query) ||
          country.contains(_query);
    }).toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        top: 16,
        left: 16,
        right: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Select City',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white70),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _searchCtrl,
            autofocus: true,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search city, state, country...',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF8B20F5)),
              filled: true,
              fillColor: const Color(0xFF181222),
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF382A4A)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF382A4A)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                const BorderSide(color: Color(0xFF8B20F5), width: 1.5),
              ),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: filtered.isEmpty
                ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _query.isEmpty
                      ? 'No locations available'
                      : 'No matching city found',
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 13),
                ),
              ),
            )
                : ListView.separated(
              shrinkWrap: true,
              itemCount: filtered.length,
              separatorBuilder: (_, __) =>
              const Divider(color: Color(0xFF2B223B), height: 1),
              itemBuilder: (ctx, idx) {
                final item = filtered[idx];
                final city = (item['city'] ?? '').toString();
                final state = (item['state'] ?? '').toString();
                final country = (item['country'] ?? '').toString();
                final hubCat = (item['hub_category'] ?? '').toString();

                return ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                  leading: const Icon(Icons.location_on,
                      color: Color(0xFF8B20F5), size: 20),
                  title: Text(city,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                  subtitle: Text(
                    '$state, $country${hubCat.isNotEmpty ? " • $hubCat" : ""}',
                    style: const TextStyle(
                        color: Color(0xFFD6C7FB), fontSize: 11.5),
                  ),
                  onTap: () => Navigator.pop(context, item),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}


// CC_R10: compact, shared direct external video input.
class _CcDirectVideoInput extends StatefulWidget {
  const _CcDirectVideoInput({super.key, required this.enabled, required this.onAdd});
  final bool enabled;
  final bool Function(CcExternalShowreel) onAdd;
  @override
  State<_CcDirectVideoInput> createState() => _CcDirectVideoInputState();
}

class _CcDirectVideoInputState extends State<_CcDirectVideoInput> {
  final _url = TextEditingController();
  CcShowreelSource _source = CcShowreelSource.youtubeVideo;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  void _validateAndAdd() {
    if (!widget.enabled) return;
    final item = CcExternalShowreel.parse(_url.text.trim(), _source.label);
    if (item == null || item.source != _source) {
      setState(() => _error = 'Enter a valid HTTPS ${_source.label} link.');
      return;
    }
    if (!widget.onAdd(item)) return;
    _url.clear();
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InputDecorator(
        decoration: InputDecoration(
          enabled: widget.enabled,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<CcShowreelSource>(
            value: _source,
            isExpanded: true,
            items: CcShowreelSource.values.map((source) => DropdownMenuItem(
              value: source, child: Text(source.label),
            )).toList(),
            onChanged: widget.enabled ? (value) {
              if (value != null) setState(() { _source = value; _error = null; });
            } : null,
          ),
        ),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _url,
        enabled: widget.enabled,
        keyboardType: TextInputType.url,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          hintText: 'Paste video URL',
          errorText: widget.enabled ? _error : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onChanged: (_) { if (_error != null) setState(() => _error = null); },
      ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: widget.enabled ? _validateAndAdd : null,
        child: const Text('Validate & Add'),
      ),
    ],
  );
}
