import 'dart:convert';
import '../models/vocabulary_word.dart';
import 'storage/platform_storage.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  final PlatformStorage _storage = PlatformStorage();

  List<VocabularyWord> _vocabulary = [];
  Set<String> _discarded = {};

  Future<void> _load() async {
    if (_vocabulary.isNotEmpty || _discarded.isNotEmpty) return;

    final vocabJson = await _storage.read('vocabulary');
    if (vocabJson != null) {
      final list = jsonDecode(vocabJson) as List<dynamic>;
      _vocabulary = list
          .map((e) => VocabularyWord.fromMap(e as Map<String, dynamic>))
          .toList();
    }

    final discardedJson = await _storage.read('discarded');
    if (discardedJson != null) {
      final list = jsonDecode(discardedJson) as List<dynamic>;
      _discarded = list.map((e) => (e as String).toLowerCase()).toSet();
    }
  }

  Future<void> _save() async {
    await _storage.write(
      'vocabulary',
      jsonEncode(_vocabulary.map((w) => w.toMap()).toList()),
    );
    await _storage.write(
      'discarded',
      jsonEncode(_discarded.toList()),
    );
  }

  Future<Set<String>> getSeenWords() async {
    await _load();
    final vocabWords = _vocabulary.map((w) => w.word.toLowerCase()).toSet();
    return vocabWords.union(_discarded);
  }

  Future<void> saveVocabularyWord(VocabularyWord word) async {
    await _load();
    _discarded.remove(word.word.toLowerCase());
    _vocabulary.removeWhere(
      (w) => w.word.toLowerCase() == word.word.toLowerCase(),
    );
    _vocabulary.insert(0, word);
    await _save();
  }

  Future<void> saveDiscardedWord(String word) async {
    await _load();
    _discarded.add(word.toLowerCase());
    await _save();
  }

  Future<List<VocabularyWord>> loadVocabulary() async {
    await _load();
    return List.unmodifiable(_vocabulary);
  }
}
