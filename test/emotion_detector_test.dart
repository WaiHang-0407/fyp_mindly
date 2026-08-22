// Covers lib/services/emotion_detector.dart end-to-end against the real
// assets/ml/ artifacts -- no mocks.
//
// These tests need the TFLite native library (libtensorflowlite_c). It ships
// with the Android/iOS builds but is not present for desktop `flutter test`
// runs on every machine, so the suite skips rather than fails when the
// interpreter cannot be opened. Skips are reported explicitly; a skipped run
// is not a passing run.

import 'package:flutter_test/flutter_test.dart';

import 'package:fyp_latest/services/emotion_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late EmotionDetector detector;
  String? unavailableReason;

  setUpAll(() async {
    detector = EmotionDetector();
    try {
      await detector.load();
    } catch (error) {
      unavailableReason =
          'TFLite native library unavailable in this environment: $error';
    }
  });

  tearDownAll(() {
    if (unavailableReason == null) detector.dispose();
  });

  /// Returns null when the interpreter could not be loaded, after marking the
  /// test skipped, so each test can bail out on its first line.
  bool skipIfUnavailable() {
    if (unavailableReason == null) return false;
    markTestSkipped(unavailableReason!);
    return true;
  }

  const validLabels = {
    'angry',
    'anxious',
    'calm',
    'happy',
    'neutral',
    'sad',
    'stressed',
    'uncertain',
  };

  const samples = <String, String>{
    'happy':
        'I got the job offer today and I literally jumped up and down in my kitchen!',
    'sad': "I miss my grandmother so much today, it's been a year since she passed.",
    'stressed':
        "I have three deadlines this week and I don't know how I'm going to finish everything.",
    'neutral':
        'I went grocery shopping this afternoon and picked up the usual items for the week.',
  };

  test('every sample yields a known label and a real confidence', () async {
    if (skipIfUnavailable()) return;

    for (final entry in samples.entries) {
      final result = await detector.predict(entry.value);
      expect(validLabels, contains(result.emotion), reason: entry.key);
      expect(result.confidence, inInclusiveRange(0.0, 1.0), reason: entry.key);
    }
  });

  test('the model is not degenerate -- it distinguishes between entries', () async {
    if (skipIfUnavailable()) return;

    // Deliberately weaker than "each sample gets its own label": at macro F1
    // 0.545 that would be flaky. But a classifier that answers the same thing
    // for every input is broken, and this catches that.
    final predicted = <String>{};
    for (final text in samples.values) {
      predicted.add((await detector.predict(text)).emotion);
    }
    expect(
      predicted.length,
      greaterThan(1),
      reason: 'all four samples collapsed to a single label: $predicted',
    );
  });

  test('predictions are deterministic', () async {
    if (skipIfUnavailable()) return;

    final text = samples['happy']!;
    final first = await detector.predict(text);
    final second = await detector.predict(text);

    expect(second.emotion, equals(first.emotion));
    expect(second.confidence, closeTo(first.confidence, 1e-6));
  });

  test('degenerate input does not throw', () async {
    if (skipIfUnavailable()) return;

    for (final text in const ['', '   ', 'asdf qwer zxcv', '!!! ??? ...']) {
      final result = await detector.predict(text);
      expect(validLabels, contains(result.emotion), reason: '"$text"');
      expect(result.confidence, inInclusiveRange(0.0, 1.0), reason: '"$text"');
    }
  });

  test('low confidence is reported as "uncertain" without hiding the score', () async {
    if (skipIfUnavailable()) return;

    final result = await detector.predict(
      "I don't know how I feel about today, it was a mix of things.",
    );

    if (result.confidence < 0.5) {
      expect(result.emotion, equals('uncertain'));
    } else {
      expect(validLabels, contains(result.emotion));
    }
    // Either way the caller sees the real, unclamped confidence.
    expect(result.confidence, inInclusiveRange(0.0, 1.0));
  });
}
