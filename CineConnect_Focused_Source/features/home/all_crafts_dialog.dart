import 'package:flutter/material.dart';
import 'package:cine_connect/theme/runtime_theme.dart';
import 'cinematic_media_loader.dart';

/// Home-only presentation for the complete craft catalogue. It deliberately
/// owns its search state so opening and closing it never changes Home state.
class AllCraftsDialog extends StatefulWidget {
  const AllCraftsDialog({
    super.key,
    required this.initialCrafts,
    required this.loadCrafts,
    required this.icons,
    required this.translate,
    required this.mediaUriForKey,
    required this.onSelectCraft,
  });

  final List<Map<String, dynamic>> initialCrafts;
  final Future<List<Map<String, dynamic>>> Function() loadCrafts;
  final Map<String, IconData> icons;
  final String Function(String key, String fallback) translate;
  final String? Function(String storageKey) mediaUriForKey;
  final ValueChanged<String> onSelectCraft;

  @override
  State<AllCraftsDialog> createState() => _AllCraftsDialogState();
}

class _AllCraftsDialogState extends State<AllCraftsDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _crafts = const [];
  bool _loading = true;
  double _mediaProgress = 0.07;
  int _readyImages = 0;
  int _totalImages = 0;
  String _phase = 'Finding cinema crafts...';

  @override
  void initState() {
    super.initState();
    _loadCrafts();
  }

  Future<void> _loadCrafts() async {
    try {
      final crafts = widget.initialCrafts.isNotEmpty
          ? widget.initialCrafts
          : await widget.loadCrafts();
      if (!mounted) return;
      setState(() {
        _phase = 'Preparing craft artwork...';
        _mediaProgress = 0.15;
      });
      final urls = crafts.where((craft) => craft['icon_type'] == 'image')
          .map((craft) => (craft['media_storage_key'] ?? '').toString().trim())
          .where((key) => key.isNotEmpty)
          .map(widget.mediaUriForKey)
          .whereType<String>();
      await prewarmCinematicThumbnails(
        context: context, imageUrls: urls, cacheWidth: 128,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _readyImages = done;
            _totalImages = total;
            _mediaProgress = 0.15 + 0.85 * (total == 0 ? 1 : done / total);
          });
        },
      );
      if (!mounted) return;
      setState(() { _crafts = crafts; _loading = false; });
    } catch (error) {
      if (!mounted) return;
      debugPrint('All Crafts initial load failed: $error');
      setState(() { _crafts = widget.initialCrafts; _loading = false; });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _craftName(Map<String, dynamic> craft) {
    return (craft['label'] ?? craft['craft_name'] ?? craft['feature_key'] ?? '')
        .toString()
        .trim();
  }

  String _translationKey(String name) {
    final slug = name
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'craft.title.$slug';
  }

  List<Map<String, dynamic>> get _filteredCrafts {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _crafts;
    return _crafts.where((craft) {
      final name = _craftName(craft);
      final translated = widget.translate(_translationKey(name), name);
      return name.toLowerCase().contains(query) ||
          translated.toLowerCase().contains(query);
    }).toList(growable: false);
  }

  void _selectCraft(String title) {
    // Keep this dialog route underneath the craft page. When Android system
    // Back (or the app bar back button) pops the craft route, the user returns
    // here with the search query and scroll position intact.
    // The caller opens the craft using the same root Navigator as showDialog.
    widget.onSelectCraft(title);
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    return Dialog(
      backgroundColor: RuntimeTheme.paint(context, Color(0xFF15121E), 'surface'),
      insetPadding: EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 700, maxHeight: screenHeight * .82),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 12, 16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.translate('page.crafts.title', 'All Crafts'),
                      style: TextStyle(
                        color: RuntimeTheme.paint(context, Colors.white, 'text'),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: RuntimeTheme.paint(context, Colors.white, 'text')),
                  ),
                ],
              ),
              Divider(color: RuntimeTheme.paint(context, Color(0xFF332A40), 'border')),
              SizedBox(height: 8),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: RuntimeTheme.paint(context, Colors.white, 'text')),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search, color: RuntimeTheme.paint(context, Colors.white70, 'text')),
                  hintText: widget.translate(
                    'crafts.search_hint',
                    'Search crafts (e.g. Acting, Direction, Editing)...',
                  ),
                  hintStyle: TextStyle(color: RuntimeTheme.paint(context, Colors.white38, 'text')),
                  filled: true,
                  fillColor: RuntimeTheme.paint(context, Color(0xFF0E0B14), 'surface'),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: RuntimeTheme.paint(context, Color(0xFF613084), 'border')),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: RuntimeTheme.paint(context, Color(0xFF613084), 'border')),
                  ),
                ),
              ),
              SizedBox(height: 14),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return CinematicMediaLoader(
        title: 'Every Craft. One Industry.',
        phase: _phase,
        progress: _mediaProgress,
        completed: _readyImages,
        total: _totalImages,
      );
    }

    final crafts = _filteredCrafts;
    if (crafts.isEmpty) {
      return Center(
        child: Text(
          widget.translate('crafts.no_matching', 'No matching crafts found.'),
          style: TextStyle(color: RuntimeTheme.paint(context, Colors.white60, 'text')),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 580 ? 4 : 3;
        return GridView.builder(
          padding: EdgeInsets.only(right: 8),
          itemCount: crafts.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
                  // Keep room for the 58px artwork and a two-line craft name.
                  // The previous, shorter tiles caused Flutter's bottom overflow.
                  childAspectRatio: .74,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (_, index) => _CraftTile(
            craft: crafts[index],
            title: widget.translate(
              _translationKey(_craftName(crafts[index])),
              _craftName(crafts[index]),
            ),
            icons: widget.icons,
            mediaUriForKey: widget.mediaUriForKey,
            onTap: () => _selectCraft(_craftName(crafts[index])),
          ),
        );
      },
    );
  }
}

class _CraftTile extends StatelessWidget {
  const _CraftTile({
    required this.craft,
    required this.title,
    required this.icons,
    required this.mediaUriForKey,
    required this.onTap,
  });

  final Map<String, dynamic> craft;
  final String title;
  final Map<String, IconData> icons;
  final String? Function(String storageKey) mediaUriForKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = icons[(craft['icon_key'] ?? '').toString()] ??
        Icons.movie_outlined;
    final storageKey = (craft['media_storage_key'] ?? '').toString().trim();
    final imageUrl = craft['icon_type'] == 'image' && storageKey.isNotEmpty
        ? mediaUriForKey(storageKey)
        : null;

    return Material(
      color: RuntimeTheme.paint(context, Color(0xFF17131F), 'surface'),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: RuntimeTheme.paint(context, Color(0xFF613084), 'border')),
          ),
          padding: EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 58,
                height: 58,
                child: imageUrl == null
                    ? _fallbackIcon(context, icon)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          cacheWidth: 128,
                          filterQuality: FilterQuality.low,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => _fallbackIcon(context, icon),
                          loadingBuilder: (_, child, progress) =>
                              progress == null ? child : _fallbackIcon(context, icon),
                        ),
                      ),
              ),
              SizedBox(height: 9),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: RuntimeTheme.paint(context, Colors.white, 'text'),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackIcon(BuildContext context, IconData icon) {
    return Container(
      decoration: BoxDecoration(
        color: RuntimeTheme.paint(context, Color(0xFF251B31), 'surface'),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: RuntimeTheme.paint(context, Color(0xFFDDB9FF), 'primary'), size: 30),
    );
  }
}
