import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class MemoryTurn {
  MemoryTurn({
    required this.role,
    required this.text,
    required this.timestampMs,
  });

  final String role; // 'user' or 'assistant'
  final String text;
  final int timestampMs;

  Map<String, dynamic> toJson() => {
        'role': role,
        'text': text,
        'ts': timestampMs,
      };

  factory MemoryTurn.fromJson(Map<String, dynamic> json) => MemoryTurn(
        role: (json['role'] ?? 'user').toString(),
        text: (json['text'] ?? '').toString(),
        timestampMs: (json['ts'] is int) ? json['ts'] as int : 0,
      );
}

/// Persistent companion memory stored locally on device so uqsmbrella
/// remembers Arafa across conversations without feeling like isolated sessions.
class MemoryStore {
  static const _kTurns = 'uqsmbrella_memory_turns_v1';
  static const _kHighlights = 'uqsmbrella_memory_highlights_v1';
  static const int _maxTurns = 40;
  static const int _maxHighlights = 25;

  Future<List<MemoryTurn>> loadTurns() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kTurns);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(MemoryTurn.fromJson)
          .where((t) => t.text.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<String>> loadHighlights() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_kHighlights) ?? [];
  }

  Future<int> getMemoryCount() async {
    final turns = await loadTurns();
    return turns.length;
  }

  Future<void> recordExchange({
    required String userText,
    required String assistantText,
  }) async {
    final u = userText.trim();
    final a = assistantText.trim();
    if (u.isEmpty && a.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final turns = await loadTurns();
    final now = DateTime.now().millisecondsSinceEpoch;

    if (u.isNotEmpty) {
      turns.add(MemoryTurn(role: 'user', text: u, timestampMs: now));
      await _extractHighlightIfRelevant(prefs, u);
    }
    if (a.isNotEmpty) {
      turns.add(MemoryTurn(role: 'assistant', text: a, timestampMs: now));
    }

    while (turns.length > _maxTurns) {
      turns.removeAt(0);
    }

    await prefs.setString(
      _kTurns,
      jsonEncode(turns.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _extractHighlightIfRelevant(
    SharedPreferences prefs,
    String userText,
  ) async {
    if (userText.length < 12) return;
    final highlights = List<String>.from(prefs.getStringList(_kHighlights) ?? []);
    final compact = userText.replaceAll(RegExp(r'\s+'), ' ').trim();
    final clipped =
        compact.length > 160 ? '${compact.substring(0, 160)}...' : compact;

    if (!highlights.contains(clipped)) {
      highlights.add(clipped);
      while (highlights.length > _maxHighlights) {
        highlights.removeAt(0);
      }
      await prefs.setStringList(_kHighlights, highlights);
    }
  }

  Future<String> buildMemoryContext() async {
    final turns = await loadTurns();
    final highlights = await loadHighlights();
    if (turns.isEmpty && highlights.isEmpty) return '';

    final buf = StringBuffer();
    if (highlights.isNotEmpty) {
      buf.writeln('أبرز ما ذكره عرفة سابقاً:');
      for (final h in highlights.take(15)) {
        buf.writeln('- $h');
      }
    }

    if (turns.isNotEmpty) {
      buf.writeln('\nآخر ما دار بينكما:');
      final recent = turns.length > 16 ? turns.sublist(turns.length - 16) : turns;
      for (final t in recent) {
        final speaker = t.role == 'user' ? 'عرفة' : 'uqsmbrella';
        buf.writeln('$speaker: ${t.text}');
      }
    }
    return buf.toString().trim();
  }

  Future<void> clearMemory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kTurns);
    await prefs.remove(_kHighlights);
  }
}
