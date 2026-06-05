import 'dart:convert';
import 'package:http/http.dart' as http;

class TranslationService {
  final Map<String, String> _cache = {};

  void clearCache() {
    _cache.clear();
  }

  Future<String> translateToSpanish(String word) async {
    if (_cache.containsKey(word)) return _cache[word]!;

    try {
      final response = await http.get(
        Uri.parse(
          'https://translate.googleapis.com/translate_a/single'
          '?client=gtx&sl=en&tl=es&dt=t&q=${Uri.encodeComponent(word)}',
        ),
        headers: {'User-Agent': 'Mozilla/5.0'},
      );

      if (response.statusCode == 200) {
        final body = response.body;
        final json = jsonDecode(body) as List;
        String? translated;
        if (json.isNotEmpty && json[0] is List && (json[0] as List).isNotEmpty) {
          final firstSegment = (json[0] as List)[0];
          if (firstSegment is List && firstSegment.isNotEmpty) {
            translated = firstSegment[0] as String?;
          }
        }
        final result = translated?.trim() ?? '(sin traducción)';
        _cache[word] = result;
        return result;
      }
    } catch (_) {}

    _cache[word] = '(traducción no disponible)';
    return _cache[word]!;
  }
}
