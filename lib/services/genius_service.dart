import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart' show Element;

class GeniusService {
  String _slugify(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s-]'), '')
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
  }

  List<String> _possibleUrls(String title, String artist) {
    final t = _slugify(title);
    final a = _slugify(artist);
    final urls = <String>[];
    final seen = <String>{};

    void add(String url) {
      if (seen.add(url.toLowerCase())) urls.add(url);
    }

    if (a.isNotEmpty) {
      add('https://genius.com/$a-$t-lyrics');
    }
    add('https://genius.com/$t-lyrics');

    if (a.isNotEmpty) {
      final noThe = a.replaceAll(RegExp(r'^the-'), '');
      if (noThe != a) {
        add('https://genius.com/$noThe-$t-lyrics');
      }
      final titleWords = t.split('-');
      if (titleWords.length > 1) {
        add('https://genius.com/$a-${titleWords.first}-lyrics');
      }
    }

    return urls;
  }

  String _extractTextWithSpaces(Element el) {
    final html = el.innerHtml;
    return html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'&nbsp;'), ' ')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .trim();
  }

  Future<String?> fetchLyrics(String songTitle, String artist) async {
    return _fetchViaUrlGuess(songTitle, artist);
  }

  Future<String?> _fetchViaUrlGuess(
    String songTitle,
    String artist,
  ) async {
    final urls = _possibleUrls(songTitle, artist);
    for (final url in urls) {
      try {
        final result = await _scrapeLyrics(url);
        if (result != null) return result;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<String?> _scrapeLyrics(String url) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
              ' (KHTML, like Gecko) Chrome/149.0.0.0 Safari/537.36',
        },
      );

      if (response.statusCode != 200) return null;

      final document = html_parser.parse(response.body);
      final containers =
          document.querySelectorAll('div[data-lyrics-container="true"]');

      if (containers.isNotEmpty) {
        return containers.map(_extractTextWithSpaces).join('\n');
      }

      final scripts = document.querySelectorAll(
        'script[type="application/ld+json"]',
      );
      for (final script in scripts) {
        try {
          final json = jsonDecode(script.text) as Map<String, dynamic>;
          if (json['@type'] == 'MusicRecording' && json['lyrics'] != null) {
            return json['lyrics'] as String;
          }
        } catch (_) {}
      }

      return null;
    } catch (_) {
      return null;
    }
  }
}
