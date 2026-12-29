/// Parses only recognized YouTube video links; never accepts lookalike hosts.
class CcYoutubeLink {
  static const _hosts = {
    'youtube.com', 'www.youtube.com', 'm.youtube.com', 'music.youtube.com',
    'youtu.be', 'www.youtu.be', 'youtube-nocookie.com',
    'www.youtube-nocookie.com',
  };

  static bool isYoutubeUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null && _hosts.contains(uri.host.toLowerCase());
  }

  static String? videoId(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !{'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty || !_hosts.contains(uri.host.toLowerCase())) {
      return null;
    }
    final host = uri.host.toLowerCase();
    final parts = uri.pathSegments;
    String? id;
    if (host == 'youtu.be' || host == 'www.youtu.be') {
      if (parts.length == 1) id = parts.first;
    } else if (uri.path == '/watch') {
      id = uri.queryParameters['v'];
    } else if (parts.length == 2 &&
        {'embed', 'shorts', 'live', 'v'}.contains(parts.first)) {
      id = parts[1];
    }
    return id != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)
        ? id : null;
  }
}
