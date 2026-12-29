import 'dart:convert';
import 'dart:io';

import 'package:bloompath/core/utils/fallback_matcher.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:flutter_test/flutter_test.dart';

List<Roadmap> _loadActualCuratedTemplates() {
  final dir = Directory('assets/templates').existsSync()
      ? Directory('assets/templates')
      : Directory('../../content/templates');
  final files =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  return files.map((file) {
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    return Roadmap.fromJson(decoded);
  }).toList();
}

void main() {
  late List<Roadmap> templates;
  const matcher = FallbackMatcher();

  setUpAll(() {
    templates = _loadActualCuratedTemplates();
    expect(templates, isNotEmpty);
  });

  group('FallbackMatcher', () {
    test('1. matches exact sleep category', () {
      final result = matcher.match(
        'I want to improve my sleep schedule',
        templates,
      );
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.sleep);
      expect(result.matchedCategories, contains('sleep'));
    });

    test('2. maps insomnia to sleep', () {
      final result = matcher.match(
        'Struggling with insomnia every night',
        templates,
      );
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.sleep);
    });

    test('3. maps 3 am to sleep', () {
      final result = matcher.match('I keep waking up at 3 am', templates);
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.sleep);
    });

    test('4. maps acne to skincare', () {
      final result = matcher.match('Help me manage my acne safely', templates);
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.skincare);
    });

    test('5. maps pimples to skincare', () {
      final result = matcher.match(
        'How to reduce pimples on my face',
        templates,
      );
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.skincare);
    });

    test('6. maps workout to fitness', () {
      final result = matcher.match(
        'I want a daily home workout plan',
        templates,
      );
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.fitness);
    });

    test('7. maps gym to fitness', () {
      final result = matcher.match(
        'Starting a consistent gym routine',
        templates,
      );
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.fitness);
    });

    test('8. maps focus to study', () {
      final result = matcher.match('Need help improving my focus', templates);
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.study);
    });

    test('9. maps exam to study', () {
      final result = matcher.match('Preparing for my upcoming exam', templates);
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.study);
    });

    test('10. maps neck to ergonomics', () {
      final result = matcher.match('My neck hurts after long hours', templates);
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.ergonomics);
    });

    test('11. maps desk to ergonomics', () {
      final result = matcher.match(
        'Fix my sitting posture at my desk',
        templates,
      );
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.ergonomics);
    });

    test('12. performs case-insensitive matching', () {
      final upper = matcher.match('INSOMNIA AND SLEEP ROUTINE', templates);
      final lower = matcher.match('insomnia and sleep routine', templates);
      expect(upper.hasMatch, isTrue);
      expect(upper.roadmap?.id, equals(lower.roadmap?.id));
      expect(upper.confidence, equals(lower.confidence));
    });

    test('13. normalizes punctuation and repeated spaces', () {
      final noisy = matcher.match(
        '  acne!!!   pimples??  skincare... ',
        templates,
      );
      expect(noisy.hasMatch, isTrue);
      expect(noisy.roadmap?.categoryType, RoadmapCategory.skincare);
    });

    test('14. handles empty prompt cleanly with no match', () {
      final result = matcher.match('', templates);
      expect(result.hasMatch, isFalse);
      expect(result.meetsThreshold, isFalse);
      expect(result.roadmap, isNull);
      expect(result.confidence, 0.0);
    });

    test('15. handles whitespace-only input cleanly with no match', () {
      final result = matcher.match('   \n\t   ', templates);
      expect(result.hasMatch, isFalse);
      expect(result.meetsThreshold, isFalse);
      expect(result.roadmap, isNull);
      expect(result.confidence, 0.0);
    });

    test('16. returns no match for completely unrelated prompt', () {
      final result = matcher.match(
        'Quantum carburetor flux capacitor telemetry diagnostics',
        templates,
      );
      expect(result.hasMatch, isFalse);
      expect(result.meetsThreshold, isFalse);
      expect(result.roadmap, isNull);
      expect(result.confidence, lessThan(matcher.confidenceThreshold));
    });

    test('17. keeps confidence bounded between 0.0 and 1.0', () {
      final overloaded = matcher.match(
        'sleep insomnia 3 am circadian bedtime workout gym fitness skincare acne',
        templates,
      );
      expect(overloaded.confidence, inInclusiveRange(0.0, 1.0));
      final empty = matcher.match('', templates);
      expect(empty.confidence, inInclusiveRange(0.0, 1.0));
    });

    test('18. produces deterministic results for identical inputs', () {
      const prompt = 'Help me build a consistent bodyweight workout habit';
      final first = matcher.match(prompt, templates);
      final second = matcher.match(prompt, templates);
      expect(first.roadmap?.id, equals(second.roadmap?.id));
      expect(first.confidence, equals(second.confidence));
      expect(first.matchedCategories, equals(second.matchedCategories));
      expect(first.matchedKeywords, equals(second.matchedKeywords));
    });

    test(
      '19. handles ambiguous prompts without crashing or exceeding bounds',
      () {
        final result = matcher.match(
          'I feel tired at my desk and need better sleep and posture',
          templates,
        );
        expect(result.hasMatch, isTrue);
        expect(result.confidence, inInclusiveRange(0.0, 1.0));
        expect(
          result.roadmap?.categoryType,
          anyOf(RoadmapCategory.sleep, RoadmapCategory.ergonomics),
        );
      },
    );

    test('20. selects the top-ranked template matching specific keywords', () {
      final result = matcher.match(
        'I want to train from couch to 5k running fitness',
        templates,
      );
      expect(result.hasMatch, isTrue);
      expect(result.roadmap?.categoryType, RoadmapCategory.fitness);
      expect(result.roadmap?.id, contains('5k'));
    });
  });
}
