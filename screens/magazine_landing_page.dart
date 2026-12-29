import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/cine_repository.dart';

/// The public Magazine destination. Every item displayed here comes from the
/// Magazine, Category, or Article tables; image columns contain media-server
/// storage keys and are resolved through the same endpoint as profile media.
class MagazineLandingPage extends StatefulWidget {
  const MagazineLandingPage({super.key});

  @override
  State<MagazineLandingPage> createState() => _MagazineLandingPageState();
}

class _MagazineLandingPageState extends State<MagazineLandingPage> {
  static const _pageColor = Color(0xFF09080E);
  static const _surfaceColor = Color(0xFF15121E);
  static const _purple = Color(0xFF8B20F5);
  static const _previewItemCount = 3;

  List<Map<String, dynamic>> _magazines = const [];
  List<Map<String, dynamic>> _categories = const [];
  List<Map<String, dynamic>> _articles = const [];
  final Set<String> _bookmarkedArticleIds = <String>{};
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<Map<String, dynamic>> _rows(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    }

    try {
      // Image URLs are created synchronously below. Refresh the active tunnel
      // first so a restarted Cloudflare quick-tunnel cannot leave this page
      // pointing at an old Media Server address.
      await cineRepo.getMediaApiBaseUrl(forceRefresh: true);
      final db = Supabase.instance.client;
      final results = await Future.wait<dynamic>([
        db
            .from('magazines')
            .select()
            .eq('visible_to_public', true)
            .order('order_no', ascending: true),
        db.from('categories').select().order('order_no', ascending: true),
        db
            .from('articles')
            .select()
            .eq('visible_to_public', true)
            .order('order_no', ascending: true),
      ]);
      if (!mounted) return;
      setState(() {
        _magazines = _rows(results[0]);
        _categories = _rows(results[1]);
        _articles = _rows(results[2]);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Unable to load magazine content.');
      debugPrint('Magazine landing page load failed: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _mediaUrl(
      Map<String, dynamic> row,
      String column, {
        required int maxDimension,
      }) {
    final fileName = (row[column] ?? '').toString().trim();
    final pathKey = (row['storage_path_key'] ?? '').toString().trim();
    if (fileName.isEmpty || pathKey.isEmpty) return null;
    return cineRepo.mediaThumbnailUriByStoragePath(
      pathKey,
      fileName,
      maxDimension: maxDimension,
    );
  }

  String _text(Map<String, dynamic> row, String key, String fallback) {
    final value = (row[key] ?? '').toString().trim();
    return value.isEmpty ? fallback : value;
  }

  /// Existing rows predate this field, so a missing value keeps the current
  /// behavior and shows the name.
  bool _shouldShowName(Map<String, dynamic> row) {
    return row['show_name_in_app'] != false;
  }

  String _issueDate(Map<String, dynamic> magazine) {
    final rollingMonth = (magazine['rolling_month'] ?? '').toString().trim();
    if (rollingMonth.isNotEmpty) return rollingMonth;

    final source = (magazine['created_at'] ?? '').toString();
    final date = DateTime.tryParse(source)?.toLocal();
    if (date == null) return 'Latest issue';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  Future<void> _openLink(Map<String, dynamic> row) async {
    var raw = (row['linkpage'] ?? '').toString().trim();
    if (raw.isNotEmpty &&
        !raw.startsWith('https://') &&
        !raw.startsWith('http://')) {
      raw = 'https://$raw';
    }
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      CineConnectMessageBox.show(context, message: 'Unable to open this link.', type: CineConnectMessageType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewIssues = _magazines.take(_previewItemCount).toList();
    final previewCategories = _categories.take(_previewItemCount).toList();
    final previewArticles = _articles.take(_previewItemCount).toList();

    return ColoredBox(
      color: _pageColor,
      child: RefreshIndicator(
        color: _purple,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Magazine',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Stories, people and ideas shaping cinema.',
                        style: TextStyle(
                          color: Color(0xFFBBB5C5),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_loading) ...[
              const SizedBox(height: 64),
              const Center(child: CircularProgressIndicator(color: _purple)),
            ] else if (_errorMessage != null) ...[
              _errorState(),
            ] else ...[
              const SizedBox(height: 26),
              _sectionHeader(
                icon: Icons.auto_stories_rounded,
                title: 'Latest Issues',
              ),
              const SizedBox(height: 12),
              if (_magazines.isEmpty)
                _emptySection('New magazine issues will appear here.')
              else
                SizedBox(
                  height: 245,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: previewIssues.length +
                        (_magazines.length > _previewItemCount ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, index) {
                      if (index < previewIssues.length) {
                        return _issueCard(previewIssues[index]);
                      }
                      return _issueMoreCard();
                    },
                  ),
                ),
              const SizedBox(height: 28),
              _sectionHeader(
                icon: Icons.explore_outlined,
                title: 'Explore by Category',
                showIcon: false,
              ),
              const SizedBox(height: 12),
              if (_categories.isEmpty)
                _emptySection('Categories will appear here.')
              else
                _categoryGrid(previewCategories),
              const SizedBox(height: 30),
              _sectionHeader(
                icon: Icons.local_fire_department_outlined,
                title: 'Trending Articles',
              ),
              const SizedBox(height: 12),
              if (_articles.isEmpty)
                _emptySection('Trending articles will appear here.')
              else
                ...previewArticles.map(_articleCard),
              if (_articles.length > _previewItemCount) _articleMoreCard(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    bool showIcon = true,
  }) {
    return _MagazineSectionHeader(
      icon: icon,
      title: title,
      showIcon: showIcon,
    );
  }

  Future<void> _showMoreDialog({
    required String title,
    required List<Map<String, dynamic>> items,
    required _MagazinePopupLayout layout,
    required Widget Function(Map<String, dynamic>) itemBuilder,
  }) {
    final remainingItems = items.skip(_previewItemCount).toList();
    if (remainingItems.isEmpty) return Future.value();

    return showDialog<void>(
      context: context,
      builder: (_) => _MagazineItemsDialog(
        title: 'More $title',
        items: remainingItems,
        layout: layout,
        itemBuilder: itemBuilder,
      ),
    );
  }

  Widget _issueMoreCard() {
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: 150,
        height: 215,
        child: _MagazineMoreTile(
          onTap: () => _showMoreDialog(
            title: 'Latest Issues',
            items: _magazines,
            layout: _MagazinePopupLayout.issueGrid,
            itemBuilder: _issueCard,
          ),
        ),
      ),
    );
  }

  Widget _categoryMoreCard() {
    return SizedBox(
      width: 116,
      child: _MagazineMoreTile(
        onTap: () => _showMoreDialog(
          title: 'Explore by Category',
          items: _categories,
          layout: _MagazinePopupLayout.categoryGrid,
          itemBuilder: _categoryCard,
        ),
      ),
    );
  }

  Widget _articleMoreCard() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SizedBox(
        height: 108,
        child: _MagazineMoreTile(
          icon: Icons.window_rounded,
          onTap: () => _showMoreDialog(
            title: 'Trending Articles',
            items: _articles,
            layout: _MagazinePopupLayout.articleList,
            itemBuilder: _articleCard,
          ),
        ),
      ),
    );
  }

  Widget _issueCard(Map<String, dynamic> magazine) {
    final imageUrl = _mediaUrl(
      magazine,
      'magazine_image',
      maxDimension: 480,
    );
    final showName = _shouldShowName(magazine);
    final canOpen = (magazine['linkpage'] ?? '').toString().trim().isNotEmpty;
    return Semantics(
      button: canOpen,
      label: _text(magazine, 'magazine_name', 'Magazine issue'),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: canOpen ? () => _openLink(magazine) : null,
        child: SizedBox(
          width: 150,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _imageOrPlaceholder(
                        imageUrl,
                        Icons.menu_book_rounded,
                        cacheWidth: 480,
                      ),
                      if (showName)
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Color(0xB8000000)],
                            ),
                          ),
                        ),
                      if (showName)
                        Positioned(
                          left: 10,
                          right: 10,
                          bottom: 10,
                          child: Text(
                            _text(magazine, 'magazine_name', 'Magazine'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _issueDate(magazine),
                style: const TextStyle(color: Color(0xFFC7A6EC), fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryGrid(List<Map<String, dynamic>> previewCategories) {
    return SizedBox(
      height: 116,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: previewCategories.length +
            (_categories.length > _previewItemCount ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, index) {
          if (index < previewCategories.length) {
            return _categoryCard(previewCategories[index]);
          }
          return _categoryMoreCard();
        },
      ),
    );
  }

  Widget _categoryCard(Map<String, dynamic> category) {
    final imageUrl = _mediaUrl(
      category,
      'category_image',
      maxDimension: 256,
    );
    final showName = _shouldShowName(category);
    return SizedBox(
      width: 116,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF130D1D),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFF63327F)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.28),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _categoryArtwork(imageUrl),
            if (showName)
              Positioned(
                left: 6,
                right: 6,
                bottom: 6,
                child: Text(
                  _text(category, 'category_name', 'Category'),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Artwork stays complete in the foreground. The soft duplicate behind it
  /// fills the square card without cropping the image the user reads.
  Widget _categoryArtwork(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return _imagePlaceholder(Icons.category_outlined);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(
          opacity: .25,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Image.network(
              imageUrl,
              fit: BoxFit.cover,
              cacheWidth: 256,
              filterQuality: FilterQuality.low,
              errorBuilder: (_, __, ___) => _imagePlaceholder(
                Icons.category_outlined,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(6),
          child: _imageOrPlaceholder(
            imageUrl,
            Icons.category_outlined,
            cacheWidth: 256,
            fit: BoxFit.contain,
          ),
        ),
      ],
    );
  }

  Widget _articleCard(Map<String, dynamic> article) {
    final articleId = (article['article_id'] ?? '').toString();
    final imageUrl = _mediaUrl(
      article,
      'article_image',
      maxDimension: 640,
    );
    final canOpen = (article['linkpage'] ?? '').toString().trim().isNotEmpty;
    final title = _text(
      article,
      'article_header',
      _text(article, 'article_name', 'Article'),
    );
    final showName = _shouldShowName(article);
    final description = (article['article_text'] ?? '').toString().trim();
    final bookmarked = _bookmarkedArticleIds.contains(articleId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canOpen ? () => _openLink(article) : null,
          child: SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 6,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(15, 15, 6, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _purple.withOpacity(.22),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                _text(article, 'article_type', 'Article'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFE5C8FF),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark',
                              visualDensity: VisualDensity.compact,
                              onPressed: articleId.isEmpty
                                  ? null
                                  : () => setState(() {
                                if (bookmarked) {
                                  _bookmarkedArticleIds.remove(articleId);
                                } else {
                                  _bookmarkedArticleIds.add(articleId);
                                }
                              }),
                              icon: Icon(
                                bookmarked
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: bookmarked
                                    ? const Color(0xFFDDB9FF)
                                    : const Color(0xFFCAC3D1),
                              ),
                            ),
                          ],
                        ),
                        if (showName) ...[
                          const SizedBox(height: 9),
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Text(
                            description,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFBDB7C4),
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: _imageOrPlaceholder(
                    imageUrl,
                    Icons.article_outlined,
                    cacheWidth: 640,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _imageOrPlaceholder(
      String? url,
      IconData icon, {
        int? cacheWidth,
        BoxFit fit = BoxFit.cover,
      }) {
    if (url == null || url.isEmpty) return _imagePlaceholder(icon);
    return Image.network(
      url,
      fit: fit,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => _imagePlaceholder(icon),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _imagePlaceholder(icon, loading: true);
      },
    );
  }

  Widget _imagePlaceholder(IconData icon, {bool loading = false}) {
    return Container(
      color: const Color(0xFF251B31),
      alignment: Alignment.center,
      child: loading
          ? const SizedBox(
        height: 22,
        width: 22,
        child: CircularProgressIndicator(strokeWidth: 2, color: _purple),
      )
          : Icon(icon, color: const Color(0xFFDDB9FF), size: 30),
    );
  }

  Widget _emptySection(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF2D2639)),
      ),
      child: Text(message, style: const TextStyle(color: Color(0xFFBBB5C5))),
    );
  }

  Widget _errorState() {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, color: Color(0xFFDDB9FF), size: 38),
          const SizedBox(height: 12),
          Text(_errorMessage!, style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

/// Keeps the three section popups consistent while allowing each section to
/// retain its own familiar tile layout.
enum _MagazinePopupLayout { issueGrid, categoryGrid, articleList }

class _MagazineSectionHeader extends StatelessWidget {
  const _MagazineSectionHeader({
    required this.icon,
    required this.title,
    required this.showIcon,
  });

  final IconData icon;
  final String title;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (showIcon) ...[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFF8B20F5).withOpacity(.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: const Color(0xFFDDB9FF), size: 19),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// The fourth tile in a section. Its only job is to open the matching popup.
class _MagazineMoreTile extends StatelessWidget {
  const _MagazineMoreTile({
    required this.onTap,
    this.icon = Icons.grid_view_rounded,
  });

  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF15121E),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF8B20F5)),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Color(0xFFDDB9FF)),
              const SizedBox(height: 8),
              const Text(
                'More',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Displays only the items that do not fit in the first three page tiles.
class _MagazineItemsDialog extends StatelessWidget {
  const _MagazineItemsDialog({
    required this.title,
    required this.items,
    required this.layout,
    required this.itemBuilder,
  });

  final String title;
  final List<Map<String, dynamic>> items;
  final _MagazinePopupLayout layout;
  final Widget Function(Map<String, dynamic>) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    return Dialog(
      backgroundColor: const Color(0xFF15121E),
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 700, maxHeight: screenHeight * .82),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
              const Divider(color: Color(0xFF332A40)),
              const SizedBox(height: 8),
              Expanded(child: _buildItems()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItems() {
    switch (layout) {
      case _MagazinePopupLayout.issueGrid:
        return GridView.builder(
          padding: const EdgeInsets.only(right: 8),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 170,
            mainAxisExtent: 245,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (_, index) => itemBuilder(items[index]),
        );
      case _MagazinePopupLayout.categoryGrid:
        return GridView.builder(
          padding: const EdgeInsets.only(right: 8),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 130,
            childAspectRatio: 1,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (_, index) => itemBuilder(items[index]),
        );
      case _MagazinePopupLayout.articleList:
        return ListView.builder(
          padding: const EdgeInsets.only(right: 8),
          itemCount: items.length,
          itemBuilder: (_, index) => itemBuilder(items[index]),
        );
    }
  }
}
