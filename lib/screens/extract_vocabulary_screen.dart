import 'dart:math';
import 'package:flutter/material.dart';
import '../models/vocabulary_word.dart';
import '../services/database_service.dart';
import '../services/genius_service.dart';
import '../services/translation_service.dart';
import '../utils/constants.dart';

class ExtractVocabularyScreen extends StatefulWidget {
  const ExtractVocabularyScreen({super.key});

  @override
  State<ExtractVocabularyScreen> createState() =>
      _ExtractVocabularyScreenState();
}

class _ExtractVocabularyScreenState extends State<ExtractVocabularyScreen> {
  final _titleController = TextEditingController();
  final _artistController = TextEditingController();
  final _geniusService = GeniusService();
  final _translationService = TranslationService();
  final _dbService = DatabaseService();

  bool _isProcessing = false;
  List<String> _candidateWords = [];
  int _currentIndex = 0;
  String _currentSongTitle = '';
  String _currentSongArtist = '';
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _titleController.addListener(_clearMessages);
    _artistController.addListener(_clearMessages);
  }

  void _clearMessages() {
    if (_errorMessage != null || _successMessage != null) {
      setState(() {
        _errorMessage = null;
        _successMessage = null;
      });
    }
  }

  @override
  void dispose() {
    _titleController.removeListener(_clearMessages);
    _artistController.removeListener(_clearMessages);
    _titleController.dispose();
    _artistController.dispose();
    super.dispose();
  }

  bool get _hasMoreWords =>
      _candidateWords.isNotEmpty && _currentIndex < _candidateWords.length;

  Future<void> _processSong() async {
    final title = _titleController.text.trim();
    final artist = _artistController.text.trim();

    if (title.isEmpty || artist.isEmpty) {
      _showError('Both title and artist are required.');
      return;
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final lyrics = await _geniusService.fetchLyrics(
      title,
      artist,
    );

    if (lyrics == null) {
      setState(() {
        _candidateWords = [];
        _currentIndex = 0;
        _isProcessing = false;
      });
      _showError(
        'Lyrics not found. Try a different song title/artist combination.',
      );
      return;
    }

    final seenWords = await _dbService.getSeenWords();
    final candidates = _extractUniqueWords(lyrics, seenWords);

    setState(() {
      _candidateWords = candidates;
      _currentIndex = 0;
      _currentSongTitle = title;
      _currentSongArtist = artist;
      _translationService.clearCache();
      _isProcessing = false;

      if (candidates.isNotEmpty) {
        _successMessage =
            'Loaded ${candidates.length} new words from "$title".';
      } else {
        _successMessage =
            'No new words left after filtering common/saved/discarded words.';
      }
    });
  }

  String _normalizeWord(String token) {
    var normalized = token.toLowerCase().trim();
    if (normalized.endsWith("'")) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized.replaceAll(RegExp(r'[^a-z]'), '');
  }

  String _cleanLyricsText(String lyrics) {
    var cleaned = lyrics.replaceAll(RegExp(r'\[.*?\]'), ' ');
    cleaned = cleaned.replaceAll(
      RegExp(r'you might also like.*', caseSensitive: false, dotAll: true),
      ' ',
    );
    cleaned = cleaned.replaceAll(
      RegExp(r'\d*\s*embed\s*$', caseSensitive: false, multiLine: false),
      ' ',
    );
    cleaned = cleaned.replaceAll(RegExp(r'[ \t\n\r]+'), ' ');
    return cleaned;
  }

  List<String> _extractUniqueWords(
    String lyrics,
    Set<String> seenWords,
  ) {
    final cleaned = _cleanLyricsText(lyrics);
    final tokens = RegExp(r"[A-Za-z']+").allMatches(cleaned);
    final List<String> uniqueWords = [];
    final Set<String> localSeen = {};

    for (final match in tokens) {
      final word = _normalizeWord(match.group(0)!);
      if (word.isEmpty) continue;
      if (word.length < 3) continue;
      if (commonWords.contains(word)) continue;
      if (seenWords.contains(word)) continue;
      if (localSeen.contains(word)) continue;

      localSeen.add(word);
      uniqueWords.add(word);
      if (uniqueWords.length >= maxWordsPerSong) break;
    }

    return uniqueWords;
  }

  Future<void> _addWord(String word) async {
    final translation =
        await _translationService.translateToSpanish(word);
    await _dbService.saveVocabularyWord(
      VocabularyWord(
        word: word,
        translation: translation,
        songTitle: _currentSongTitle,
        artist: _currentSongArtist,
        addedAt: DateTime.now().toIso8601String(),
      ),
    );
    setState(() {
      _currentIndex++;
    });
  }

  Future<void> _passWord(String word) async {
    await _dbService.saveDiscardedWord(word);
    setState(() {
      _currentIndex++;
    });
  }

  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildInputCard(theme),
            const SizedBox(height: 16),
            if (_errorMessage != null && !_isProcessing)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: Colors.orange.shade300),
                ),
              ),
            if (_isProcessing)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Fetching lyrics and preparing your word list...'),
                  ],
                ),
              ),
            if (_successMessage != null && _candidateWords.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  _successMessage!,
                  style: TextStyle(color: Colors.green.shade300),
                  textAlign: TextAlign.center,
                ),
              ),
            if (_candidateWords.isNotEmpty) _buildWordDisplay(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildInputCard(ThemeData theme) {
    return Card(
      color: const Color(0xFF1B1B1B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF2E2E2E)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Extract Vocabulary',
              style: theme.textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Enter a song title and artist to fetch lyrics and learn new words.',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              decoration: _inputDecoration(
                'Song title',
                'Shape of You',
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _artistController,
              decoration: _inputDecoration(
                'Artist',
                'Ed Sheeran',
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isProcessing ? null : _processSong,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1DB954),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  disabledBackgroundColor: Colors.grey.shade700,
                ),
                child: const Text(
                  'Process Song',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(
    String label,
    String? placeholder,
  ) {
    return InputDecoration(
      labelText: label,
      hintText: placeholder,
      labelStyle: TextStyle(color: Colors.grey.shade400),
      hintStyle: TextStyle(color: Colors.grey.shade600),
      filled: true,
      fillColor: const Color(0xFF1F1F1F),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF373737)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF373737)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF1DB954)),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  Widget _buildWordDisplay(ThemeData theme) {
    final total = _candidateWords.length;
    final currentIndex = min(_currentIndex, total);
    final remaining = total - currentIndex;
    final progress = total > 0 ? currentIndex / total : 1.0;

    if (currentIndex >= total) {
      return Card(
        color: const Color(0xFF1B1B1B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF2E2E2E)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: 1.0,
                  backgroundColor: Colors.grey.shade800,
                  valueColor: const AlwaysStoppedAnimation(Color(0xFF1DB954)),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '0 words left in this song',
                style: TextStyle(color: Colors.grey.shade400),
              ),
              const SizedBox(height: 16),
              Text(
                'Song finished. You processed all available words.',
                style: TextStyle(
                  color: Colors.green.shade300,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final word = _candidateWords[currentIndex];

    return FutureBuilder<String>(
      future: _translationService.translateToSpanish(word),
      builder: (context, snapshot) {
        final translation = snapshot.data ?? 'Translating...';

        return Card(
          color: const Color(0xFF1B1B1B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF2E2E2E)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.grey.shade800,
                    valueColor:
                        const AlwaysStoppedAnimation(Color(0xFF1DB954)),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$remaining words left in this song',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                ),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1F1F1F), Color(0xFF171717)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF323232)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        word,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1DB954),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        translation,
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade300,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () => _addWord(word),
                          icon: const Icon(Icons.check),
                          label: const Text(
                            'Add',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1DB954),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () => _passWord(word),
                          icon: const Icon(Icons.skip_next),
                          label: const Text(
                            'Pass',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF242424),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            side: const BorderSide(color: Color(0xFF3A3A3A)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
