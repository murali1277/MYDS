import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'package:cine_connect/theme/runtime_theme.dart';
import 'package:cine_connect/data/cine_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'service_subscription_screen.dart';
import '../features/home/cinematic_media_loader.dart';

/// Browse published Cine Connect production services.
/// A selected category filters by its immutable UUID; More displays every category.
class ProductionServicesScreen extends StatefulWidget {
  final String? serviceTypeId;
  final String? serviceName;

  const ProductionServicesScreen({super.key, this.serviceTypeId, this.serviceName});

  @override
  State<ProductionServicesScreen> createState() => _ProductionServicesScreenState();
}

class _ProductionServicesScreenState extends State<ProductionServicesScreen> {
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _listings = [];
  String? _selectedId;
  String? _error;
  bool _loading = true;
  int _requestGeneration = 0;
  double _mediaProgress = 0.06;
  int _readyImages = 0;
  int _totalImages = 0;
  String _loadingPhase = 'Finding production services...';

  @override
  void initState() {
    super.initState();
    _selectedId = widget.serviceTypeId;
    _reload();
  }

  Future<void> _reload() async {
    final generation = ++_requestGeneration;
    if (mounted) setState(() {
      _loading = true; _error = null;
      _mediaProgress = 0.06; _readyImages = 0; _totalImages = 0;
      _loadingPhase = 'Finding production services...';
    });
    try {
      // Category and listings calls are independent; begin together.
      final rows = await Future.wait<List<Map<String, dynamic>>>([
        cineRepo.allActiveServiceTypes(),
        cineRepo.productionServiceListings(serviceTypeId: _selectedId),
      ]);
      if (!mounted || generation != _requestGeneration) return;
      final categories = rows[0];
      final listings = rows[1];
      setState(() {
        _mediaProgress = 0.15;
        _loadingPhase = 'Preparing service photos...';
      });
      final urls = listings
          .map((item) => (item['image_url'] ?? '').toString().trim());
      await prewarmCinematicThumbnails(
        context: context, imageUrls: urls, cacheWidth: 144,
        onProgress: (done, total) {
          if (!mounted || generation != _requestGeneration) return;
          setState(() {
            _readyImages = done;
            _totalImages = total;
            _mediaProgress = 0.15 + 0.85 * (total == 0 ? 1 : done / total);
          });
        },
      );
      if (!mounted || generation != _requestGeneration) return;
      setState(() { _categories = categories; _listings = listings; _loading = false; });
    } catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      debugPrint('Production Services load error: $error');
      setState(() { _error = 'Could not load production services. Please check the network and Supabase permissions.'; _loading = false; });
    }
  }

  Future<void> _openRegistration() async {
    if (!Supabase.instance.isInitialized ||
        Supabase.instance.client.auth.currentUser == null) {
      CineConnectMessageBox.show(context, message: 'Please sign in to Cine Connect before registering a service.', type: CineConnectMessageType.warning);
      return;
    }

    // The current category is preselected when a user enters from a
    // particular service type; otherwise the subscription screen offers all
    // active service types. This never changes the existing listing filters.
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ServiceSubscriptionScreen(
          initialServiceTypeId: _selectedId,
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _selectedId = null); // Show new listing even if service type changed.
      await _reload();
    }
  }

  Widget _registrationCallToAction() {
    return Container(
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [RuntimeTheme.paint(context, Color(0xFF28143D), 'surface'), RuntimeTheme.paint(context, Color(0xFF161020), 'surface')],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RuntimeTheme.paint(context, Color(0xFF8740C7), 'border')),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 390;
          final intro = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Offer your services on Cine Connect',
                style: TextStyle(
                  color: RuntimeTheme.paint(context, Colors.white, 'text'),
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Choose a service type and view subscription plans.',
                style: TextStyle(color: RuntimeTheme.paint(context, Color(0xFFC9B7D9), 'text'), fontSize: 11.5),
              ),
            ],
          );
          final button = FilledButton.icon(
            onPressed: _openRegistration,
            icon: Icon(Icons.app_registration, size: 18),
            label: Text('Post Your Service'),
            style: FilledButton.styleFrom(
              backgroundColor: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary'),
              foregroundColor: RuntimeTheme.paint(context, Colors.white, 'onPrimary'),
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
          return compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [intro, SizedBox(height: 10), button],
                )
              : Row(
                  children: [
                    Icon(Icons.storefront_outlined,
                        color: RuntimeTheme.paint(context, Color(0xFFBE84F8), 'primary'), size: 26),
                    SizedBox(width: 10),
                    Expanded(child: intro),
                    SizedBox(width: 8),
                    button,
                  ],
                );
        },
      ),
    );
  }

  String _categoryName(String? id) {
    for (final item in _categories) {
      if ('${item['id']}' == id) return '${item['service_name']}';
    }
    return widget.serviceName ?? 'Production Services';
  }

  Widget _listingTile(Map<String, dynamic> item) {
    final title = '${item['service_title'] ?? 'Production service'}';
    final provider = '${item['provider_name'] ?? ''}';
    final city = '${item['city'] ?? ''}';
    final rawPrice = item['price_amount'];
    final price = rawPrice == null
        ? 'Request a quote'
        : '${item['currency_code'] ?? 'INR'} $rawPrice / ${item['price_unit'] ?? 'unit'}';
    final imageUrl = '${item['image_url'] ?? ''}'.trim();
    final validUrl = Uri.tryParse(imageUrl);
    final showImage = validUrl != null && (validUrl.scheme == 'http' || validUrl.scheme == 'https');

    return Card(
      color: RuntimeTheme.paint(context, Color(0xFF21182D), 'surface'),
      margin: EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: RuntimeTheme.paint(context, Color(0xFF4E326E), 'border')),
      ),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 72,
              width: 72,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: showImage
                    ? Image.network(imageUrl, fit: BoxFit.cover,
                        cacheWidth: 144,
                        errorBuilder: (_, __, ___) => Icon(Icons.movie_filter_outlined, color: RuntimeTheme.paint(context, Color(0xFFBD8BFF), 'primary')))
                    : ColoredBox(color: RuntimeTheme.paint(context, Color(0xFF30213F), 'surface'),
                        child: Icon(Icons.movie_filter_outlined, color: RuntimeTheme.paint(context, Color(0xFFBD8BFF), 'primary'))),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: RuntimeTheme.paint(context, Colors.white, 'text'), fontWeight: FontWeight.bold, fontSize: 14)),
                  SizedBox(height: 4),
                  Text(provider, style: TextStyle(color: RuntimeTheme.paint(context, Color(0xFFDFD0F3), 'text'), fontSize: 12)),
                  if (city.isNotEmpty) Text(city, style: TextStyle(color: RuntimeTheme.paint(context, Colors.white60, 'text'), fontSize: 11)),
                  SizedBox(height: 5),
                  Text(price, style: TextStyle(color: RuntimeTheme.paint(context, Color(0xFFE1B777), 'text'), fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RuntimeTheme.paint(context, Color(0xFF100B17), 'background'),
      appBar: AppBar(
        backgroundColor: RuntimeTheme.paint(context, Color(0xFF191120), 'surface'),
        foregroundColor: RuntimeTheme.paint(context, Colors.white, 'text'),
        title: Text(_selectedId == null ? 'Explore Services' : _categoryName(_selectedId)),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            14,
            14,
            14,
            MediaQuery.of(context).padding.bottom + 48,
          ),
          children: [
            if (_categories.isNotEmpty)
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _filterChip(null, 'All'),
                    for (final category in _categories)
                      _filterChip('${category['id']}', '${category['service_name']}'),
                  ],
                ),
              ),
            SizedBox(height: 12),
            _registrationCallToAction(),
            SizedBox(height: 12),
            if (_loading)
              CinematicMediaLoader(
                title: 'Explore Production Services',
                phase: _loadingPhase,
                progress: _mediaProgress,
                completed: _readyImages,
                total: _totalImages,
              )
            else if (_error != null)
              Padding(padding: EdgeInsets.all(14), child: Text(_error!, style: TextStyle(color: Colors.orangeAccent)))
            else if (_listings.isEmpty)
              Padding(padding: EdgeInsets.all(24), child: Text('No published services in this category yet.',
                style: TextStyle(color: RuntimeTheme.paint(context, Colors.white70, 'text')), textAlign: TextAlign.center))
            else
              for (final item in _listings) _listingTile(item),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String? id, String label) {
    return Padding(
      padding: EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _selectedId == id,
        onSelected: (_) { setState(() => _selectedId = id); _reload(); },
        selectedColor: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary'),
        backgroundColor: RuntimeTheme.paint(context, Color(0xFF282033), 'surface'),
        labelStyle: RuntimeTheme.typography(context, 'menu', TextStyle(color: RuntimeTheme.paint(context, Colors.white, _selectedId == id ? 'onPrimary' : 'text'), fontSize: 12)),
        checkmarkColor: RuntimeTheme.of(context)?.color('onPrimary'),
        side: RuntimeTheme.of(context) == null ? null : BorderSide(color: RuntimeTheme.of(context)!.color('border')),
      ),
    );
  }
}
