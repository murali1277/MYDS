import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/secure_config.dart';

/// Opt-in test builds only. Production builds keep the original ThemeData.
class RuntimeTheme {
  static const enabled = bool.fromEnvironment('CC_THEME_TEST');
  static const _cacheKey = 'cc_theme_dev_test_v3b';
  static const _colors = ['background','surface','primary','text','onPrimary','secondary','border','success','warning','error'];
  static const _roles = ['page','heading','section','subsection','menu','profile','metadata','content','label','input','dropdown','button','popupTitle','popup','navigation','helper','error','notification'];
  static const _uiColors = {'authBackground':'background', 'authSurface':'surface', 'authText':'text', 'authAccent':'primary', 'authOnAccent':'onPrimary', 'authBorder':'border', 'loaderSurface':'surface', 'loaderText':'text', 'loaderAccent':'primary', 'loaderTrack':'border', 'loaderBorder':'border', 'fieldBackground':'surface', 'fieldBorder':'border', 'fieldFocus':'primary', 'fieldText':'text', 'fieldHint':'text', 'fieldLabel':'text', 'fieldIcon':'text', 'dropdownBackground':'surface', 'dropdownText':'text', 'dropdownSelectedBackground':'primary', 'dropdownSelectedText':'onPrimary', 'dropdownIcon':'text'};
  static const _uiStyles = {'loaderTitle':'popupTitle', 'loaderMessage':'popup', 'loaderCount':'metadata'};
  static const _fontFamilies = ['Share Tech Mono', 'Inter', 'Roboto', 'Poppins', 'Montserrat', 'System Default', 'Open Sans', 'Lato', 'Nunito', 'Raleway', 'Manrope', 'Outfit', 'Urbanist', 'Source Sans 3', 'Work Sans', 'DM Sans', 'Figtree', 'Oswald', 'Cinzel', 'Bebas Neue', 'Anton', 'Rajdhani', 'JetBrains Mono', 'IBM Plex Mono', 'Space Mono', 'Fira Code', 'Roboto Mono', 'Playfair Display', 'Merriweather', 'Lora', 'Cormorant Garamond'];
  final Map<String, dynamic> config;
  RuntimeTheme._(this.config);
  static RuntimeTheme? parse(dynamic raw) {
    if (raw is! Map || raw['schema_version'] != 1 || raw['mode'] != 'custom') return null;
    final c = raw['colors'], t = raw['typography'], p = raw['components'];
    if (c is! Map || t is! Map || p is! Map) return null;
    for (final k in _colors) {
      if (c[k] is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c[k] as String)) return null;
    }
    for (final k in _roles) {
      final v = t[k];
      if (v is! Map || v['size'] is! int || v['size'] < 10 || v['size'] > 32 || ![400,500,600,700,800,900].contains(v['weight'])) return null;
    }
    for (final k in ['cardRadius','buttonRadius','buttonHeight']) {
      final v = p[k];
      if (v is! int || (k == 'buttonHeight' ? v < 44 || v > 72 : v < 0 || v > 32)) return null;
    }
    if (!_fontFamilies.contains(raw['fontFamily'])) return null;
    final ui = raw['ui'];
    if (raw.containsKey('ui')) {
      if (ui is! Map) return null;
      for (final entry in ui.entries) {
        final k = entry.key, v = entry.value;
        if (_uiColors.containsKey(k)) {
          if (v is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v)) return null;
        } else if (_uiStyles.containsKey(k)) {
          if (v is! Map || v.length != 2 || v['size'] is! int || v['size'] < 10 || v['size'] > 32 || ![400,500,600,700,800,900].contains(v['weight'])) return null;
        } else if (k == 'dropdownFamily') {
          if (v == 'System Default' || !_fontFamilies.contains(v)) return null;
        } else { return null; }
      }
    }
    final result = RuntimeTheme._(Map<String,dynamic>.from(raw));
    for (final pair in [['text','background'],['text','surface'],['onPrimary','primary']]) {
      final a=result.color(pair[0]).computeLuminance(), b=result.color(pair[1]).computeLuminance();
      if (((a>b?a:b)+.05)/((a<b?a:b)+.05)<4.5) return null;
    }
    if (ui is Map && ui.isNotEmpty) {
      for (final pair in [['authText', 'authBackground'], ['authText', 'authSurface'], ['authOnAccent', 'authAccent'], ['loaderText', 'loaderSurface'], ['fieldText', 'fieldBackground'], ['fieldHint', 'fieldBackground'], ['fieldLabel', 'fieldBackground'], ['dropdownText', 'dropdownBackground'], ['dropdownSelectedText', 'dropdownSelectedBackground']]) {
        final a=result.uiColor(pair[0]).computeLuminance(), b=result.uiColor(pair[1]).computeLuminance();
        if (((a>b?a:b)+.05)/((a<b?a:b)+.05)<4.5) return null;
      }
    }
    return result;
  }
  static bool get _canLoad {
    if (!enabled || !Supabase.instance.isInitialized) return false;
    // Do not use the test channel (or its cache) against any other project.
    const envUrl = String.fromEnvironment('SUPABASE_URL');
    return Uri.tryParse(envUrl.isNotEmpty ? envUrl : SecureConfig.supabaseUrl)?.host == 'obeddyfaptdyrhjfsedu.supabase.co';
  }

  /// Restore the last validated theme before Flutter paints its first frame.
  /// This never makes a network request and keeps the existing project guard.
  static Future<RuntimeTheme?> loadCached() async {
    if (!_canLoad) return null;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 2));
      final cached = prefs.getString(_cacheKey);
      if (cached != null) return parse(jsonDecode(cached));
    } catch (_) {}
    return null;
  }

  static Future<RuntimeTheme?> load() async {
    if (!_canLoad) return null;
    final client = Supabase.instance.client;
    SharedPreferences? prefs;
    try { prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 2)); } catch (_) {}
    try {
      final row = await client.from('cc_app_theme_runtime_v3b').select('config').eq('channel','test').maybeSingle().timeout(const Duration(seconds: 4));
      final theme = parse(row?['config']);
      try {
        if (theme == null) { await prefs?.remove(_cacheKey); }
        else { await prefs?.setString(_cacheKey,jsonEncode(theme.config)); }
      } catch (_) {}
      debugPrint(theme == null ? 'CC_THEME_V3B=FACTORY' : 'CC_THEME_V3B=CLOUD');
      return theme;
    } catch (_) {
      try {
        final cached = prefs?.getString(_cacheKey);
        if (cached != null) {
          final theme = parse(jsonDecode(cached));
          if (theme != null) { debugPrint('CC_THEME_V3B=CACHE'); return theme; }
        }
      } catch (_) {}
      debugPrint('CC_THEME_V3B=FACTORY');
      return null;
    }
  }
  Color color(String key) => Color(int.parse('FF${(config['colors'][key] as String).substring(1)}',radix:16));
  double component(String key) => (config['components'][key] as int).toDouble();
  /// Only registered app fonts are accepted by parse(). A null family lets
  /// Flutter choose the platform default; missing script glyphs use system fallback.
  String? get fontFamily => config['fontFamily'] == 'System Default'
      ? null : 'CCTheme_${config['fontFamily']}';
  TextStyle style(String role, [TextStyle? base]) {
    final t=config['typography'][role];
    return (base ?? const TextStyle()).copyWith(fontFamily:fontFamily,fontSize:(t['size'] as int).toDouble(),fontWeight:FontWeight.values[(t['weight'] as int) ~/ 100 - 1]);
  }
  dynamic _ui(String key) => (config['ui'] as Map?)?[key];
  Color uiColor(String key) {
    final value = _ui(key);
    return value is String ? Color(int.parse('FF${value.substring(1)}', radix: 16)) : color(_uiColors[key]!);
  }
  String? get dropdownFamily => _ui('dropdownFamily') == null ? fontFamily : 'CCTheme_${_ui('dropdownFamily')}';
  TextStyle uiStyle(String role, String colorKey, [TextStyle? base]) {
    final t = _ui(role) ?? config['typography'][_uiStyles[role] ?? role];
    return (base ?? const TextStyle()).copyWith(fontFamily: fontFamily,
      color: uiColor(colorKey), fontSize: (t['size'] as int).toDouble(),
      fontWeight: FontWeight.values[(t['weight'] as int) ~/ 100 - 1]);
  }
  TextStyle dropdownStyle({bool selected = false}) => style('dropdown').copyWith(
    color: uiColor(selected ? 'dropdownSelectedText' : 'dropdownText'), fontFamily: dropdownFamily);
  static Color uiPaint(BuildContext context, Color original, String role) => of(context)?.uiColor(role) ?? original;
  static TextStyle uiTypography(BuildContext context, String role, String colorKey, TextStyle original) => of(context)?.uiStyle(role,colorKey,original) ?? original;
  static TextStyle? dropdownText(BuildContext context, [TextStyle? original]) => of(context)?.dropdownStyle() ?? original;
  static Color? dropdownSurface(BuildContext context, [Color? original]) => of(context)?.uiColor('dropdownBackground') ?? original;
  static Color? dropdownArrow(BuildContext context, [Color? original]) => of(context)?.uiColor('dropdownIcon') ?? original;
  // For legacy DropdownButton routes, explicit item content is themed; the
  // collapsed field uses its original selectedItemBuilder or input style.
  static Widget menuItem(BuildContext context, String label, {required bool selected}) {
    final runtime = of(context);
    if (runtime == null) return Text(label, overflow: TextOverflow.ellipsis);
    return Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      color: selected ? runtime.uiColor('dropdownSelectedBackground') : null,
      child: Text(label, overflow: TextOverflow.ellipsis, style: runtime.dropdownStyle(selected: selected)));
  }
  static Widget selectedFieldItem(BuildContext context, String label) => Text(label,
    overflow: TextOverflow.ellipsis, style: of(context)?.uiStyle('input','fieldText'));
  static RuntimeTheme? of(BuildContext context) => Theme.of(context).extension<RuntimeThemeScope>()?.runtime;
  static Color paint(BuildContext context, Color original, String role) {
    final runtime = of(context);
    if (runtime == null) return original;
    return runtime.color(role).withAlpha(original.alpha);
  }
  static TextStyle typography(BuildContext context, String role, TextStyle original) => of(context)?.style(role, original) ?? original;
  static double radius(BuildContext context, double original) => of(context)?.component('cardRadius') ?? original;
  ThemeData apply(ThemeData original) {
    final bg=color('background'), surface=color('surface'), fg=color('text'), primary=color('primary'), onPrimary=color('onPrimary');
    final brightness=bg.computeLuminance()>.45?Brightness.light:Brightness.dark;
    final base=ThemeData(fontFamily:fontFamily,useMaterial3:original.useMaterial3,brightness:brightness,colorScheme:ColorScheme.fromSeed(seedColor:primary,brightness:brightness).copyWith(primary:primary,onPrimary:onPrimary,surface:surface,onSurface:fg,secondary:color('secondary'),error:color('error')));
    final text=base.textTheme.apply(bodyColor:fg,displayColor:fg);
    return base.copyWith(extensions: [...base.extensions.values, RuntimeThemeScope(this)], scaffoldBackgroundColor:bg,textTheme:text.copyWith(bodyLarge:style('content',text.bodyLarge),bodyMedium:style('content',text.bodyMedium),bodySmall:style('helper',text.bodySmall),titleLarge:style('page',text.titleLarge),titleMedium:style('section',text.titleMedium),titleSmall:style('subsection',text.titleSmall),displayLarge:style('heading',text.displayLarge),displayMedium:style('heading',text.displayMedium),displaySmall:style('heading',text.displaySmall),headlineLarge:style('heading',text.headlineLarge),headlineMedium:style('page',text.headlineMedium),headlineSmall:style('section',text.headlineSmall),labelLarge:style('button',text.labelLarge),labelMedium:style('label',text.labelMedium),labelSmall:style('helper',text.labelSmall)),
      appBarTheme:AppBarTheme(backgroundColor:bg,foregroundColor:fg,titleTextStyle:style('page',TextStyle(color:fg))),
      dialogTheme: DialogThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent, titleTextStyle: style('popupTitle', TextStyle(color: fg)), contentTextStyle: style('popup', TextStyle(color: fg)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(component('cardRadius')))),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface, modalBackgroundColor: surface, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(component('cardRadius'))))),
      chipTheme: base.chipTheme.copyWith(backgroundColor: surface, selectedColor: primary, secondarySelectedColor: primary, checkmarkColor: onPrimary, side: BorderSide(color: color('border')), labelStyle: style('menu', TextStyle(color: fg)), secondaryLabelStyle: style('menu', TextStyle(color: onPrimary))),
      dividerTheme: DividerThemeData(color: color('border')),
      popupMenuTheme: PopupMenuThemeData(color: surface, textStyle: style('menu', TextStyle(color: fg))),
      snackBarTheme: SnackBarThemeData(backgroundColor: surface, contentTextStyle: style('popup', TextStyle(color: fg)), actionTextColor: primary),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: uiColor('loaderAccent'), linearTrackColor: uiColor('loaderTrack'), circularTrackColor: uiColor('loaderTrack')),
      cardTheme:CardThemeData(color:surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(component('cardRadius')))),
      inputDecorationTheme:original.inputDecorationTheme.copyWith(fillColor:uiColor('fieldBackground'),labelStyle:uiStyle('label','fieldLabel'),floatingLabelStyle:uiStyle('label','fieldLabel'),hintStyle:uiStyle('helper','fieldHint'),helperStyle:style('helper',TextStyle(color:fg)),errorStyle:style('error',TextStyle(color:color('error'))),prefixIconColor:uiColor('fieldIcon'),suffixIconColor:uiColor('fieldIcon'),border:original.inputDecorationTheme.border?.copyWith(borderSide:BorderSide(color:uiColor('fieldBorder'))),enabledBorder: original.inputDecorationTheme.enabledBorder?.copyWith(borderSide: BorderSide(color: uiColor('fieldBorder'),width:1.4)), focusedBorder: original.inputDecorationTheme.focusedBorder?.copyWith(borderSide: BorderSide(color: uiColor('fieldFocus'),width:1.8))),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: style('button'))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(textStyle: style('button'))),
      elevatedButtonTheme:ElevatedButtonThemeData(style:ElevatedButton.styleFrom(backgroundColor:primary,foregroundColor:onPrimary,textStyle:style('button'),minimumSize:Size(0,component('buttonHeight')),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(component('buttonRadius'))))),
      filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(backgroundColor:primary,foregroundColor:onPrimary,textStyle:style('button'),minimumSize:Size(0,component('buttonHeight')),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(component('buttonRadius'))))));
  }
}

/// Carries validated runtime tokens through inherited Material themes.
class RuntimeThemeScope extends ThemeExtension<RuntimeThemeScope> {
  final RuntimeTheme runtime;
  const RuntimeThemeScope(this.runtime);
  @override
  RuntimeThemeScope copyWith({RuntimeTheme? runtime}) => RuntimeThemeScope(runtime ?? this.runtime);
  @override
  RuntimeThemeScope lerp(covariant RuntimeThemeScope? other, double t) => other != null && t >= 0.5 ? other : this;
}
