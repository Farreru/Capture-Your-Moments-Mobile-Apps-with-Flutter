class MoodOption {
  const MoodOption({
    required this.key,
    required this.emoji,
    required this.label,
  });

  final String key;
  final String emoji;
  final String label;

  String get display => '$emoji $label';
}

class MoodCatalog {
  MoodCatalog._();

  static const List<MoodOption> all = [
    MoodOption(key: 'nostalgic', emoji: '✨', label: 'Nostalgic'),
    MoodOption(key: 'cozy', emoji: '☕', label: 'Cozy'),
    MoodOption(key: 'calm', emoji: '🌿', label: 'Calm'),
    MoodOption(key: 'energized', emoji: '⚡', label: 'Energized'),
    MoodOption(key: 'adventurous', emoji: '🌊', label: 'Adventurous'),
    MoodOption(key: 'reflective', emoji: '🌙', label: 'Reflective'),
  ];

  static MoodOption? byKey(String? key) {
    if (key == null || key.isEmpty) return null;
    final normalized = key.trim().toLowerCase();
    for (final option in all) {
      if (option.key == normalized) return option;
    }
    return null;
  }

  static String displayFor(String? key) {
    return byKey(key)?.display ?? (key ?? '✨ Nostalgic');
  }
}
