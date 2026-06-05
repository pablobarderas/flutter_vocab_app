class VocabularyWord {
  final String word;
  final String translation;
  final String songTitle;
  final String artist;
  final String addedAt;

  VocabularyWord({
    required this.word,
    required this.translation,
    required this.songTitle,
    required this.artist,
    required this.addedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'word': word,
      'translation': translation,
      'song_title': songTitle,
      'artist': artist,
      'added_at': addedAt,
    };
  }

  factory VocabularyWord.fromMap(Map<String, dynamic> map) {
    return VocabularyWord(
      word: map['word'] as String,
      translation: map['translation'] as String,
      songTitle: (map['song_title'] as String?) ?? '',
      artist: (map['artist'] as String?) ?? '',
      addedAt: (map['added_at'] as String?) ?? '',
    );
  }
}
