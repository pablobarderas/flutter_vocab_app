import 'dart:convert';
import 'package:http/http.dart' as http;

class SpotifyService {
  static final RegExp _trackIdRegex = RegExp(r'^[A-Za-z0-9]{10,}$');
  static const Set<String> _shortHosts = {'spotify.link', 'spoti.fi'};

  Future<String?> resolveTrackUrl(String rawUrl) async {
    if (rawUrl.trim().isEmpty) return null;

    var url = rawUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }

    final uri = Uri.parse(url);
    final host = uri.host.replaceFirst('www.', '');

    if (_shortHosts.contains(host)) {
      return _resolveShortLink(uri);
    }

    if (host != 'open.spotify.com') return null;

    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    final trackIdx = parts.indexOf('track');
    if (trackIdx == -1 || trackIdx + 1 >= parts.length) return null;

    final trackId = parts[trackIdx + 1];
    if (!_trackIdRegex.hasMatch(trackId)) return null;

    return 'https://open.spotify.com/track/$trackId';
  }

  Future<String?> _resolveShortLink(Uri uri) async {
    try {
      final response = await http.get(
        uri,
        headers: {'User-Agent': 'Mozilla/5.0'},
      );
      final redirected = response.request?.url;
      if (redirected != null && redirected.toString() != uri.toString()) {
        return resolveTrackUrl(redirected.toString());
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, String?>> fetchSongMetadata(String trackUrl) async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://open.spotify.com/oembed?url=${Uri.encodeComponent(trackUrl)}',
        ),
        headers: {'User-Agent': 'Mozilla/5.0'},
      );

      if (response.statusCode != 200) {
        return {'title': null, 'artist': null};
      }

      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final rawTitle = (payload['title'] as String? ?? '').trim();

      final authorName = (payload['author_name'] as String? ?? '').trim();

      if (rawTitle.isEmpty && authorName.isEmpty) {
        return {'title': null, 'artist': null};
      }

      if (authorName.isNotEmpty && rawTitle.isNotEmpty) {
        return {'title': rawTitle, 'artist': authorName};
      }

      if (rawTitle.isNotEmpty) {
        final parsed = _parseTitle(rawTitle);
        if (parsed['artist'] == null && authorName.isNotEmpty) {
          parsed['artist'] = authorName;
        }
        return parsed;
      }

      return {'title': rawTitle, 'artist': authorName.isNotEmpty ? authorName : null};
    } catch (e) {
      return {'title': null, 'artist': null};
    }
  }

  Map<String, String?> _parseTitle(String rawTitle) {
    var title = rawTitle.replaceAll('| Spotify', '').trim();

    final patterns = [
      RegExp(r'^(.+?)\s*-\s*song and lyrics by\s*(.+)$', caseSensitive: false),
      RegExp(r'^(.+?)\s+by\s+(.+)$', caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(title);
      if (match != null) {
        return {
          'title': match.group(1)!.trim().replaceAll(RegExp(r'\s+-\s*$'), ''),
          'artist': match.group(2)!.trim(),
        };
      }
    }

    return {'title': title, 'artist': null};
  }
}
