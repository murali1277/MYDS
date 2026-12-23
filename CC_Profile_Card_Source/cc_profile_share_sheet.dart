import 'package:cine_connect/widgets/cc_signed_image.dart';
import 'dart:convert';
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
  TextStyle _type(String role, TextStyle original) => original;
  Color _surface(Color original) => original;
  String? _publicId;
  Future<bool>? _resolution;
  bool _openingChooser = false;
  static const _edge =
      'https://obeddyfaptdyrhjfsedu.supabase.co/functions/v1/cc-public-profile-read';

  Uri? get _uri => _publicId == null
      ? null
      : Uri.https('www.cineconnect.cc', '/p/$_publicId');
  // The Edge Function resolves a stable random public ID only for a
  // published, publicly visible profile. Never share the internal user UUID.
  String get _message {
    final link = _uri;
    if (link == null) return '';
    return [
      'View ${widget.name}\'s professional profile on Cine Connect:',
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
    return _uri != null;
  }

  void _notify(String message) {
    if (!mounted) return;
    CineConnectMessageBox.show(context,
        message: message, duration: const Duration(seconds: 4));
  }

  Future<void> _copy() async {
    if (!await _prepareForShare()) return;
    await Clipboard.setData(ClipboardData(text: _uri!.toString()));
    _notify('Profile link copied.');
  }

  Future<void> _nativeShare() async {
    if (_openingChooser) return;
    _openingChooser = true;
    try {
      // Never send a private user UUID. Resolve the permanent public alias,
      // and tell the user what is happening instead of ignoring their tap.
      if (_uri == null) {
        _notify('Preparing public profile link…');
      }
      if (!await _prepareForShare()) return;
      if (!mounted) return;
      // The Android system chooser displays installed apps (WhatsApp, etc.).
      // The app-specific buttons are deliberately NOT part of this sheet.
      await Share.share(_message, subject: '${widget.name} | Cine Connect');
    } catch (error) {
      _notify('Unable to open device sharing. Please try again.');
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF292039),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFF454052)),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: const TextStyle(
          color: Color(0xFFE9B85F),
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
        child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
        decoration: BoxDecoration(
          color: _surface(const Color(0xFF1C1328)),
          border: Border(
              top:
                  BorderSide(color: _paint(const Color(0xFF8E3DC3), 'border'))),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SingleChildScrollView(
            child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 27),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                    child: Text('Share this profile',
                        style: _type(
                            'popupTitle',
                            TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: _paint(Colors.white, 'text'))))),
                IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close,
                        color: _paint(Colors.white70, 'text'))),
              ]),
              const SizedBox(height: 5),
              Text('Preview of the recipient experience',
                  style: _type(
                      'popup',
                      TextStyle(
                          color: _paint(const Color(0xFFBBA9CB), 'text')))),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(19),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    _surface(const Color(0xFF421A56)),
                    _paint(const Color(0xFF171020), 'background')
                  ]),
                  border: Border.all(color: _paint(_border, 'border')),
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            'assets/icon/ccconnect_app.png',
                            width: 42,
                            height: 42,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Image.asset(
                              'assets/branding/cine_connect_appbar_logo.png',
                              width: 42,
                              height: 42,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const SizedBox(
                                width: 42,
                                height: 42,
                                child: Center(
                                  child: Text(
                                    'CC',
                                    style: TextStyle(
                                      color: Color(0xFFBA5DFF),
                                      fontSize: 19,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('CINE CONNECT',
                                  style: _type(
                                      'section',
                                      const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          letterSpacing: 1.15,
                                          fontSize: 16))),
                              Text('YOUR CINEMA. YOUR IDENTITY.',
                                  style: _type(
                                      'helper',
                                      const TextStyle(
                                          color: Color(0xFFC8A8DE),
                                          fontSize: 8,
                                          letterSpacing: 1.0,
                                          fontWeight: FontWeight.w600))),
                            ]),
                      ]),
                      const SizedBox(height: 23),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            CircleAvatar(
                                radius: 38,
                                backgroundColor:
                                    _surface(const Color(0xFF2A163D)),
                                child: ClipOval(
                                    child: SizedBox(
                                        width: 76,
                                        height: 76,
                                        child: _photoAt(0)))),
                            const SizedBox(width: 14),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Row(children: [
                                    Flexible(
                                        child: Text(widget.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: _type(
                                                'profile',
                                                TextStyle(
                                                    color: _paint(
                                                        Colors.white, 'text'),
                                                    fontSize: 20,
                                                    fontWeight:
                                                        FontWeight.bold)))),
                                    if (widget.verified)
                                      const Padding(
                                          padding: EdgeInsets.only(left: 7),
                                          child: Icon(Icons.verified,
                                              color: Color(0xFF19D38D),
                                              size: 20)),
                                  ]),
                                  Text(widget.craft,
                                      style: _type(
                                          'metadata',
                                          TextStyle(
                                              color: _paint(
                                                  const Color(0xFFE0C0F4),
                                                  'text')))),
                                ])),
                          ]),
                      const SizedBox(height: 17),
                      Row(children: [
                        Icon(Icons.location_on_outlined,
                            color: _paint(const Color(0xFFCFA4EA), 'primary'),
                            size: 17),
                        const SizedBox(width: 5),
                        Expanded(
                            child: Text(
                                widget.location.isEmpty
                                    ? 'Cine Connect professional'
                                    : widget.location,
                                style: _type(
                                    'metadata',
                                    TextStyle(
                                        color: _paint(
                                            const Color(0xFFE2D0EB), 'text'),
                                        fontSize: 13)))),
                      ]),
                      const SizedBox(height: 20),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                            color: const Color(0x33100918),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: const Color(0x557D55A0))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('PROJECT DETAILS',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: .45)),
                            const SizedBox(height: 11),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                _projectChip('${widget.filmsCount} Films'),
                                _projectChip('${widget.ottCount} OTT'),
                                _projectChip('${widget.tvCount} TV'),
                                _projectChip('${widget.adsCount} Ad'),
                                _projectChip('${widget.awardsCount} Awards'),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text('THE CINEMA ECOSYSTEM',
                          style: _type(
                              'helper',
                              TextStyle(
                                  color:
                                      _paint(const Color(0xFFAF8CC2), 'text'),
                                  letterSpacing: 1.5,
                                  fontSize: 10))),
                    ]),
              ),
              const SizedBox(height: 18),
              Row(children: [
                _action(Icons.share_outlined, 'Device', _nativeShare),
                const SizedBox(width: 10),
                _action(Icons.copy_outlined, 'Copy Link', _copy),
              ]),
            ],
          ),
        )),
      ),
    ));
  }
}
