import 'package:flutter/material.dart';
import '../theme/runtime_theme.dart';

import '../data/languages.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localization_lookup.dart';

class LanguageScreen extends StatefulWidget {
  final ValueChanged<String> onSelected;
  final String initialLanguageCode;
  const LanguageScreen({
    super.key,
    required this.onSelected,
    this.initialLanguageCode = 'en',
  });

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  String search = '';
  late String selectedCode;

  @override
  void initState() {
    super.initState();
    selectedCode = widget.initialLanguageCode;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = supportedLanguages.where((language) {
      final query = search.trim().toLowerCase();
      return '${language.englishName} ${language.nativeName}'
          .toLowerCase()
          .contains(query);
    }).toList(growable: false);

    return Scaffold(
      backgroundColor: const Color(0xFF07040A),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              // Header Icon & Title
              Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF5B82E), Color(0xFF8B20F5)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF8B20F5).withOpacity(0.4),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(Icons.language, color: Colors.white, size: 32),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              RichText(
                text: TextSpan(
                  style: TextStyle(
                      fontFamily: RuntimeTheme.of(context)?.fontFamily,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                  children: [
                    TextSpan(text: 'Choose your\n'),
                    TextSpan(
                      text: 'language',
                      style: TextStyle(
                        color: Color(0xFFC9A5E8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.text('language.choose_subtitle',
                    'Select a language to continue.\nYou can change it later.'),
                style: const TextStyle(
                    color: Colors.white70, fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 24),
              // Search Bar
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFF150D1E),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                      color: const Color(0xFF6B4F8A), width: 1.2),
                ),
                child: TextField(
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    prefixIcon:
                        const Icon(Icons.search, color: Colors.white70),
                    hintText: l10n.text('language.search', 'Search languages'),
                    hintStyle: const TextStyle(color: Colors.white38),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 14),
                  ),
                  onChanged: (value) => setState(() => search = value),
                ),
              ),
              const SizedBox(height: 20),
              // Language Cards List
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final language = items[index];
                  final isSelected = selectedCode == language.code;
                  final initials = language.englishName.length >= 2
                      ? language.englishName.substring(0, 2).toUpperCase()
                      : language.englishName.toUpperCase();

                  return InkWell(
                    onTap: () {
                      setState(() => selectedCode = language.code);
                      widget.onSelected(language.code);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF150D1E),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFFC9A5E8)
                              : const Color(0xFF6B4F8A),
                          width: isSelected ? 1.8 : 1.2,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF8B20F5)
                                      .withOpacity(0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          // Circular Initials Badge
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF8B20F5),
                                  Color(0xFF3A2150)
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                  color: const Color(0xFFF5B82E), width: 1.4),
                            ),
                            child: Center(
                              child: Text(
                                initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Names
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  language.nativeName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  language.englishName,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Selection Checkmark Badge
                          if (isSelected)
                            Container(
                              width: 28,
                              height: 28,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF8B20F5),
                              ),
                              child: const Center(
                                child: Icon(Icons.check,
                                    color: Colors.white, size: 18),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
