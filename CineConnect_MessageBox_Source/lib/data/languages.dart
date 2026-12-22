class AppLanguage {
  final String code;
  final String englishName;
  final String nativeName;
  const AppLanguage(this.code, this.englishName, this.nativeName);
}

/// The single source of truth for languages offered by Cine Connect.
/// Keep this list aligned with app_*.arb files and MaterialApp.supportedLocales.
const supportedLanguages = <AppLanguage>[
  AppLanguage('en', 'English', 'English'),
  AppLanguage('te', 'Telugu', 'తెలుగు'),
  AppLanguage('kn', 'Kannada', 'ಕನ್ನಡ'),
  AppLanguage('hi', 'Hindi', 'हिन्दी'),
  AppLanguage('ta', 'Tamil', 'தமிழ்'),
  AppLanguage('ml', 'Malayalam', 'മലയാളം'),
  AppLanguage('bn', 'Bengali', 'বাংলা'),
  AppLanguage('gu', 'Gujarati', 'ગુજરાતી'),
  AppLanguage('mni', 'Manipuri', 'ꯃꯩꯇꯩꯂꯣꯟ'),
  AppLanguage('mr', 'Marathi', 'मराठी'),
  AppLanguage('or', 'Odia', 'ଓଡ଼ିଆ'),
  AppLanguage('pa', 'Punjabi', 'ਪੰਜਾਬੀ'),
];
