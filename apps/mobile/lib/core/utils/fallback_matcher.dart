import 'dart:collection';
import 'dart:math' as math;

import 'package:bloompath/models/roadmap.dart';

/// Result of matching a user's natural-language goal against curated roadmaps.
class FallbackMatchResult {
  const FallbackMatchResult({
    required this.roadmap,
    required this.confidence,
    required this.matchedCategories,
    required this.matchedKeywords,
    required this.matchReasons,
    required this.meetsThreshold,
  });

  /// Best-matching curated [Roadmap] when [meetsThreshold] is `true`, else `null`.
  final Roadmap? roadmap;

  /// Bounded confidence score in `[0.0, 1.0]`.
  final double confidence;

  /// Canonical categories matched from the prompt.
  final List<String> matchedCategories;

  /// Deduplicated prompt terms or synonyms that contributed to the match.
  final List<String> matchedKeywords;

  /// Human-readable explanation of why the template was selected.
  final List<String> matchReasons;

  /// Whether [confidence] meets or exceeds the matcher's threshold.
  final bool meetsThreshold;

  /// Convenience getter indicating a usable fallback match was found.
  bool get hasMatch => roadmap != null && meetsThreshold;
}

/// Deterministic, UI-independent matcher that pairs natural-language goals
/// with the closest reviewed [Roadmap] from `curatedTemplatesProvider`.
class FallbackMatcher {
  const FallbackMatcher({
    this.confidenceThreshold = defaultConfidenceThreshold,
  }) : assert(confidenceThreshold >= 0.0 && confidenceThreshold <= 1.0);

  /// Minimum confidence required before returning a fallback roadmap.
  static const double defaultConfidenceThreshold = 0.30;

  final double confidenceThreshold;

  static const Set<String> _stopWords = <String>{
    'a',
    'an',
    'and',
    'be',
    'better',
    'build',
    'can',
    'daily',
    'do',
    'for',
    'get',
    'habit',
    'habits',
    'help',
    'how',
    'i',
    'improve',
    'in',
    'is',
    'make',
    'me',
    'more',
    'my',
    'need',
    'of',
    'on',
    'or',
    'plan',
    'routine',
    'start',
    'the',
    'to',
    'want',
    'with',
  };

  /// Centralized wellness synonym dictionary mapping user phrases and terms
  /// to canonical BloomPath template categories.
  static const Map<String, List<String>> categorySynonyms =
      <String, List<String>>{
        'sleep': <String>[
          'sleep',
          'sleeping',
          'insomnia',
          'sleeplessness',
          'sleepless',
          '3 am',
          '3am',
          'cant sleep',
          'can t sleep',
          'bedtime',
          'circadian',
          'rest',
          'wake up',
        ],
        'skincare': <String>[
          'skincare',
          'skin care',
          'skin',
          'acne',
          'pimples',
          'pimple',
          'breakouts',
          'breakout',
          'blemish',
          'cleanser',
          'moisturizer',
          'spf',
          'sunscreen',
        ],
        'fitness': <String>[
          'fitness',
          'workout',
          'workouts',
          'gym',
          'exercise',
          'exercises',
          'strength',
          'bodyweight',
          'cardio',
          'mobility',
          'stretching',
          'stretch',
          '5k',
          'running',
          'run',
          'pushups',
        ],
        'study': <String>[
          'study',
          'studying',
          'focus',
          'concentration',
          'concentrate',
          'exam',
          'exams',
          'homework',
          'revision',
          'deep work',
          'procrastination',
          'learning',
        ],
        'ergonomics': <String>[
          'ergonomics',
          'ergonomic',
          'neck pain',
          'neck',
          'back pain',
          'desk',
          'posture',
          'sitting',
          'chair',
          'slouching',
          'wrist',
          'workspace',
        ],
        'hydration': <String>[
          'hydration',
          'hydrate',
          'water',
          'drink water',
          'dehydration',
          'electrolytes',
        ],
        'mental': <String>[
          'mental',
          'stress',
          'stressed',
          'anxiety',
          'anxious',
          'overwhelmed',
          'breathing',
          'mindful',
          'mindfulness',
          'journaling',
          'journal',
          'calm',
          'meditation',
        ],
        'nutrition': <String>[
          'nutrition',
          'meal',
          'meals',
          'diet',
          'eating',
          'hostel',
          'protein',
          'vegetables',
          'healthy food',
          'cooking',
        ],
        'haircare': <String>[
          'haircare',
          'hair care',
          'hair',
          'scalp',
          'dandruff',
          'hair fall',
        ],
        'eyecare': <String>[
          'eyecare',
          'eye care',
          'eyes',
          'eye strain',
          'screen break',
          '20 20 20',
          'dry eyes',
        ],
        'wellness': <String>[
          'wellness',
          'walking',
          'walk',
          'steps',
          'morning routine',
          'energy',
        ],
      };

  /// Matches [prompt] against [templates] and returns a bounded, deterministic
  /// [FallbackMatchResult].
  FallbackMatchResult match(String prompt, List<Roadmap> templates) {
    final normalized = _normalizeText(prompt);
    if (normalized.isEmpty || templates.isEmpty) {
      return const FallbackMatchResult(
        roadmap: null,
        confidence: 0.0,
        matchedCategories: <String>[],
        matchedKeywords: <String>[],
        matchReasons: <String>[],
        meetsThreshold: false,
      );
    }

    final promptTokens = _tokenizeNormalized(normalized);
    final categorySignals = <String, double>{};
    final categoryReasons = <String, LinkedHashSet<String>>{};
    final matchedKeywords = LinkedHashSet<String>();

    for (final entry in categorySynonyms.entries) {
      final category = entry.key;
      final synonyms = entry.value;

      if (_containsWholePhrase(normalized, category)) {
        _addSignal(
          categorySignals,
          categoryReasons,
          category,
          0.55,
          'Exact category match: "$category"',
        );
        matchedKeywords.add(category);
      }

      for (final synonym in synonyms) {
        if (synonym == category) continue;
        if (_containsWholePhrase(normalized, synonym)) {
          final weight = synonym.contains(' ') ? 0.50 : 0.45;
          _addSignal(
            categorySignals,
            categoryReasons,
            category,
            weight,
            'Matched synonym "$synonym" -> $category',
          );
          matchedKeywords.add(synonym);
        }
      }
    }

    Roadmap? bestTemplate;
    var bestScore = 0.0;
    var bestCategoryScore = 0.0;
    var bestMatchedKeywords = const <String>[];
    var bestReasons = const <String>[];
    var bestMatchedCategories = const <String>[];

    for (final template in templates) {
      final templateCategory = template.category.trim().toLowerCase();
      final templateText = _normalizeText(_buildTemplateCorpus(template));
      final templateTokens = _tokenizeNormalized(templateText).toSet();

      final categorySignal = categorySignals[templateCategory] ?? 0.0;
      final tokenMatches = LinkedHashSet<String>();

      for (final token in promptTokens) {
        if (templateTokens.contains(token)) {
          tokenMatches.add(token);
        }
      }

      var tokenOverlapScore = 0.0;
      if (promptTokens.isNotEmpty && tokenMatches.isNotEmpty) {
        final overlapRatio = tokenMatches.length / promptTokens.length;
        tokenOverlapScore = math.min(0.45, overlapRatio * 0.45);
      }

      // Small tie-breaker bonus when multiple synonyms for the template's
      // category appear in the prompt.
      final synonymHitCount = categoryReasons[templateCategory]?.length ?? 0;
      final multiHitBonus = synonymHitCount > 1
          ? math.min(0.10, (synonymHitCount - 1) * 0.05)
          : 0.0;

      final totalScore = (categorySignal + tokenOverlapScore + multiHitBonus)
          .clamp(0.0, 1.0);

      final isBetter =
          totalScore > bestScore ||
          (totalScore == bestScore &&
              (categorySignal > bestCategoryScore ||
                  (categorySignal == bestCategoryScore &&
                      bestTemplate != null &&
                      template.id.compareTo(bestTemplate.id) < 0)));

      if (bestTemplate == null || isBetter) {
        bestTemplate = template;
        bestScore = totalScore;
        bestCategoryScore = categorySignal;

        final templateKeywords = LinkedHashSet<String>()
          ..addAll(tokenMatches);
        if (categorySignal > 0) {
          for (final kw in matchedKeywords) {
            if (categorySynonyms[templateCategory]?.contains(kw) ?? false) {
              templateKeywords.add(kw);
            }
          }
          bestMatchedCategories = <String>[templateCategory];
        } else {
          bestMatchedCategories = categorySignals.keys.toList(growable: false);
        }

        final reasons = <String>[
          ...?categoryReasons[templateCategory],
          if (tokenMatches.isNotEmpty)
            'Matched keywords in template: ${tokenMatches.join(', ')}',
        ];

        bestMatchedKeywords = templateKeywords.toList(growable: false);
        bestReasons = List<String>.unmodifiable(reasons);
      }
    }

    final boundedConfidence = bestScore.clamp(0.0, 1.0);
    final meetsThreshold =
        bestTemplate != null && boundedConfidence >= confidenceThreshold;

    return FallbackMatchResult(
      roadmap: meetsThreshold ? bestTemplate : null,
      confidence: boundedConfidence,
      matchedCategories: List<String>.unmodifiable(
        meetsThreshold
            ? bestMatchedCategories
            : categorySignals.keys.toList(growable: false),
      ),
      matchedKeywords: List<String>.unmodifiable(
        bestMatchedKeywords.isNotEmpty
            ? bestMatchedKeywords
            : matchedKeywords.toList(growable: false),
      ),
      matchReasons: bestReasons,
      meetsThreshold: meetsThreshold,
    );
  }

  static void _addSignal(
    Map<String, double> signals,
    Map<String, LinkedHashSet<String>> reasons,
    String category,
    double weight,
    String reason,
  ) {
    final existing = signals[category] ?? 0.0;
    if (weight > existing) {
      signals[category] = weight;
    }
    reasons.putIfAbsent(category, LinkedHashSet<String>.new).add(reason);
  }

  static String _buildTemplateCorpus(Roadmap template) {
    final buffer = StringBuffer()
      ..write(template.title)
      ..write(' ')
      ..write(template.category)
      ..write(' ')
      ..write(template.description)
      ..write(' ')
      ..write(template.targetAudience);

    for (final phase in template.phases) {
      buffer
        ..write(' ')
        ..write(phase.title);
      for (final task in phase.tasks) {
        buffer
          ..write(' ')
          ..write(task.title);
      }
    }
    return buffer.toString();
  }

  static String _normalizeText(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp("['’]"), '')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> _tokenizeNormalized(String normalized) {
    if (normalized.isEmpty) return const <String>[];
    final tokens = LinkedHashSet<String>();
    for (final part in normalized.split(' ')) {
      if (part.isEmpty || _stopWords.contains(part)) continue;
      tokens.add(part);
    }
    return tokens.toList(growable: false);
  }

  static bool _containsWholePhrase(String normalizedText, String phrase) {
    final normalizedPhrase = _normalizeText(phrase);
    if (normalizedPhrase.isEmpty) return false;
    final pattern = RegExp(
      r'(?:^|\s)' + RegExp.escape(normalizedPhrase) + r'(?:$|\s)',
    );
    return pattern.hasMatch(normalizedText);
  }
}
