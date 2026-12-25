import 'package:cine_connect/widgets/cc_signed_image.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'cine_connect_message_box.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Cine Connect profile sharing UI. A shared URL is enabled only when the
/// production web endpoint confirms the EXACT public profile ID. This avoids
/// distributing placeholder URLs or accidentally sharing hidden profiles.
class CcProfileShareSheet extends StatefulWidget {
  const CcProfileShareSheet({
    super.key,
    required this.profileId,
    required this.name,
    required this.craft,
    required this.location,
    required this.verified,
    required this.filmsCount,
    required this.adsCount,
    required this.ottCount,
    required this.tvCount,
    required this.awardsCount,
    this.photoUrls = const <String>[],
  });

  final String profileId;
  final String name;
  final String craft;
  final String location;
  final bool verified;
  final int filmsCount;
  final int adsCount;
  final int ottCount;
  final int tvCount;
  final int awardsCount;
  final List<String> photoUrls;

  static Future<void> open(
    BuildContext context, {
    required String profileId,
    required String name,
    required String craft,
    required String location,
    required bool verified,
    required int filmsCount,
    required int adsCount,
    required int ottCount,
    required int tvCount,
    required int awardsCount,
    List<String> photoUrls = const <String>[],
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CcProfileShareSheet(
        profileId: profileId,
        name: name,
        craft: craft,
        location: location,
        verified: verified,
        filmsCount: filmsCount,
        adsCount: adsCount,
        ottCount: ottCount,
        tvCount: tvCount,
        awardsCount: awardsCount,
        photoUrls: List<String>.unmodifiable(photoUrls),
      ),
    );
  }

  @override
  State<CcProfileShareSheet> createState() => _CcProfileShareSheetState();
}

class _CcProfileShareSheetState extends State<CcProfileShareSheet> {
  static const _border = Color(0xFF60377E);
  // The visiting card has its own fixed brand palette. Do not pass these
  // colours or typography through RuntimeTheme: the app-wide green theme
  // was overriding the card's purple design.
  Color _paint(Color original, String role) => original;
  TextStyle _type(String role, TextStyle original) => original.copyWith(fontFamily: 'Roboto');
  Color _surface(Color original) => original;
  String? _publicId;
  Future<bool>? _resolution;
  bool _openingChooser = false;
  final GlobalKey _cardKey = GlobalKey();
  static const _edge =
      'https://obeddyfaptdyrhjfsedu.supabase.co/functions/v1/cc-public-profile-read';

  // Encode the already-authorised public UUID as a compact Base64URL token.
  // This is reversible encoding, not a new/random profile identifier.
  Uri? get _shortUri {
    final id = _publicId;
    if (id == null) return null;
    final hex = id.replaceAll('-', '');
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(hex)) return null;
    final bytes = <int>[
      for (var i = 0; i < 32; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ];
    final code = base64Url.encode(bytes).replaceAll('=', '');
    return Uri.https('www.cineconnect.cc', '/p/go/$code');
  }
  // The Edge Function resolves a stable random public ID only for a
  // published, publicly visible profile. Never share the internal user UUID.
  String get _message {
    final link = _shortUri;
    if (link == null) return '';
    return [
      'Check My Full Profile',
      link.toString(),
    ].join('\n');
  }

  @override
  void initState() {
    super.initState();
    // Background verification must NEVER block choosing an installed share app.
    _resolvePublicId();
  }

  // Resolve the published profile's stable, independently random public alias.
  // Never generate a new random ID on the phone; it would break later visits.
  Future<bool> _resolvePublicId() {
    if (_publicId != null) return Future<bool>.value(true);
    final existing = _resolution;
    if (existing != null) return existing;
    final future = _fetchPublicId();
    _resolution = future;
    future.then((_) {
      _resolution = null;
    }, onError: (Object _) {
      _resolution = null;
    });
    return future;
  }

  Future<bool> _fetchPublicId() async {
    try {
      final uri = Uri.parse(_edge)
          .replace(queryParameters: {'lookup_user_id': widget.profileId});
      final reply = await http.get(uri).timeout(const Duration(seconds: 10));
      if (reply.statusCode != 200) return false;
      final value = jsonDecode(reply.body);
      final candidate = value is Map ? value['public_id'] : null;
      if (candidate is! String ||
          !RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$')
              .hasMatch(candidate)) return false;
      if (mounted)
        setState(() {
          _publicId = candidate;
        });
      return mounted;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _prepareForShare() async {
    if (!await _resolvePublicId()) {
      _notify(
          'This profile is not published publicly, or its link is unavailable.');
      return false;
    }
    // Public alias lookup already enforces publication/visibility. Do not
    // block sharing on a second GET to Hostinger: transient hosting/network
    // failures must not silently remove the URL from the share message.
    return _shortUri != null;
  }

  void _notify(String message) {
    if (!mounted) return;
    CineConnectMessageBox.show(context,
        message: message, duration: const Duration(seconds: 4));
  }

  Future<void> _copy() async {
    if (!await _prepareForShare()) return;
    await Clipboard.setData(ClipboardData(text: _shortUri!.toString()));
    _notify('Profile link copied.');
  }

  Future<File> _createCardImage() async {
    await WidgetsBinding.instance.endOfFrame;

    if (!mounted) {
      throw StateError('Profile card is no longer available.');
    }

    final renderObject = _cardKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Unable to capture the visiting card.');
    }

    final ui.Image image = await renderObject.toImage(pixelRatio: 3.0);

    try {
      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );

      if (byteData == null) {
        throw StateError('Unable to encode visiting card image.');
      }

      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}${Platform.pathSeparator}cine_connect_profile_card_${DateTime.now().millisecondsSinceEpoch}.png',
      );

      await file.writeAsBytes(
        byteData.buffer.asUint8List(),
        flush: true,
      );

      return file;
    } finally {
      image.dispose();
    }
  }

  Future<void> _nativeShare() async {
    if (_openingChooser) return;
    _openingChooser = true;

    try {
      // Resolve the authorised public link and capture the card concurrently.
      final linkFuture = _prepareForShare();
      final imageFuture = _createCardImage();

      final cardImage = await imageFuture;

      if (!await linkFuture) return;
      if (!mounted) return;

      await Share.shareXFiles(
        [
          XFile(
            cardImage.path,
            mimeType: 'image/png',
            name: 'CineConnect_Profile_Card.png',
          ),
        ],
        text: _message,
        subject: '${widget.name} | Cine Connect',
      );
    } catch (error) {
      _notify('Unable to prepare the visiting card. Please try again.');
    } finally {
      _openingChooser = false;
    }
  }
  Future<void> _whatsApp() async {
    if (!await _prepareForShare()) return;
    // Prefer the installed WhatsApp application rather than a browser intermediary.
    final direct = Uri(
        scheme: 'whatsapp', host: 'send', queryParameters: {'text': _message});
    try {
      if (await launchUrl(direct, mode: LaunchMode.externalApplication)) return;
    } catch (_) {/* WhatsApp may not be installed. */}
    // Android package visibility can make direct schemes unavailable; universal
    // WhatsApp links are the fallback and may show a browser if not installed.
    try {
      final fallback = Uri.https('wa.me', '/', {'text': _message});
      if (await launchUrl(fallback, mode: LaunchMode.externalApplication))
        return;
    } catch (_) {/* No usable handler. */}
    _notify('WhatsApp could not be opened on this device.');
  }

  Future<void> _email() async {
    if (!await _prepareForShare()) return;
    final uri = Uri(
      scheme: 'mailto',
      queryParameters: {
        'subject': '${widget.name} | Cine Connect',
        'body': _message,
      },
    );
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {/* No email handler available. */}
    _notify('No email application is available on this device.');
  }

  // Preview only: do not attach images or credentials to the share message.
  Widget _photoAt(int index) {
    final fallback = Icon(Icons.person_outline,
        size: 34, color: _paint(const Color(0xFFD9B0FE), 'primary'));
    if (index >= widget.photoUrls.length) return Center(child: fallback);
    final url = widget.photoUrls[index].trim();
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return _photoAt(index + 1);
    }
    return ccImageNetwork(
      url,
      width: 76,
      height: 76,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      errorBuilder: (_, __, ___) => _photoAt(index + 1),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback action) {
    return Expanded(
        child: OutlinedButton.icon(
      onPressed: action,
      icon: Icon(icon, size: 19),
      label: Text(label, style: _type('button', const TextStyle(fontSize: 12))),
      style: OutlinedButton.styleFrom(
        foregroundColor: _paint(Colors.white, 'text'),
        side: BorderSide(color: _paint(_border, 'border')),
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ));
  }

  String _countLabel(int value) => value.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (match) => '${match[1]},');

  Widget _projectChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFF292039), borderRadius: BorderRadius.circular(30), border: Border.all(color: const Color(0xFF6B547D))),
      child: Text(label, maxLines: 1, style: const TextStyle(fontFamily: 'Roboto', color: Color(0xFFE9B85F), fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: .15)),
    );
  }

  // CINE CONNECT VISITING CARD PATCH: 3:2 ROBOTO
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
          decoration: BoxDecoration(
            color: _surface(const Color(0xFF1C1328)),
            border: Border(top: BorderSide(color: _paint(const Color(0xFF8E3DC3), 'border'))),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text('Share this profile', style: _type('popupTitle', TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _paint(Colors.white, 'text'))))),
                    IconButton(onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close, color: _paint(Colors.white70, 'text'))),
                  ]),
                  Text('Your professional visiting card', style: _type('popup', TextStyle(color: _paint(const Color(0xFFBBA9CB), 'text')))),
                  const SizedBox(height: 14),
                  RepaintBoundary(
                    key: _cardKey,
                    child: AspectRatio(
                    aspectRatio: 3 / 2,
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF49205F), Color(0xFF21152F), Color(0xFF130D1D)]),
                        border: Border.all(color: const Color(0xFF8151A0), width: 1.2),
                        borderRadius: BorderRadius.circular(17),
                        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 16, offset: Offset(0, 7))],
                      ),
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(fontFamily: 'Roboto'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.asset(
                                  'assets/icon/ccconnect_app.png',
                                  width: 35, height: 35, fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => Image.asset(
                                    'assets/branding/cine_connect_appbar_logo.png',
                                    width: 35, height: 35, fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                                Text('CINE CONNECT', maxLines: 1, style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1.15)),
                                SizedBox(height: 2),
                                Text('YOUR CINEMA. YOUR IDENTITY.', maxLines: 1, style: TextStyle(color: Color(0xFFD0B1E4), fontSize: 7, fontWeight: FontWeight.w600, letterSpacing: .9)),
                              ])),
                              const Text('PROFESSIONAL', style: TextStyle(color: Color(0xFFE9B85F), fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: .8)),
                            ]),
                            const SizedBox(height: 10),
                            Container(height: 1, color: const Color(0x668F68A7)),
                            const SizedBox(height: 10),
                            Expanded(child: Row(children: [
                              Container(
                                width: 66, height: 66, padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE9B85F), width: 1.5), color: const Color(0xFF2A163D)),
                                child: ClipOval(child: SizedBox(width: 62, height: 62, child: _photoAt(0))),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  Flexible(child: Text(widget.name.trim().isEmpty ? 'Cine Connect Professional' : widget.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.05, fontWeight: FontWeight.w800))),
                                  if (widget.verified) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.verified, color: Color(0xFF19D38D), size: 17)),
                                ]),
                                if (widget.craft.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(widget.craft, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFE3C8F3), fontSize: 11, fontWeight: FontWeight.w600)),
                                ],
                                if (widget.location.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Row(children: [
                                    const Icon(Icons.location_on_outlined, color: Color(0xFFCFA4EA), size: 12),
                                    const SizedBox(width: 3),
                                    Expanded(child: Text(widget.location, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFD8C8E2), fontSize: 9))),
                                  ]),
                                ],
                              ])),
                            ])),
                            const SizedBox(height: 7),
                            Container(height: 1, color: const Color(0x668F68A7)),
                            const SizedBox(height: 7),
                            const Text('PROJECT DETAILS', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
                            const SizedBox(height: 6),
                            Wrap(spacing: 5, runSpacing: 5, children: [
                              _projectChip('FILMS  ${_countLabel(widget.filmsCount)}'),
                              _projectChip('ADS  ${_countLabel(widget.adsCount)}'),
                              _projectChip('WEB SERIES  ${_countLabel(widget.ottCount + widget.tvCount)}'),
                              _projectChip('AWARDS  ${_countLabel(widget.awardsCount)}'),
                            ]),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    _action(Icons.share_outlined, 'Device', _nativeShare),
                    const SizedBox(width: 10),
                    _action(Icons.copy_outlined, 'Copy Link', _copy),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

