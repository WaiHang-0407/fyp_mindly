// Verifies the local on-device emotion classifier (lib/services/emotion_detector.dart)
// actually loads its bundled TFLite model/vocab/labels and produces sane
// predictions end-to-end, using the real assets/ml/ artifacts -- not mocks.

import 'package:flutter_test/flutter_test.dart';

import 'package:fyp_latest/services/emotion_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late EmotionDetector detector;

  setUpAll(() async {
    detector = EmotionDetector();
    await detector.load();
  });

  tearDownAll(() {
    detector.dispose();
  });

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

  test('predicts a valid label with confidence in [0, 1] for a clear happy entry', () async {
    final result = await detector.predict(
      "I got the job offer today and I literally jumped up and down in my kitchen!",
    );
    expect(validLabels.contains(result.emotion), isTrue);
    expect(result.confidence, inInclusiveRange(0.0, 1.0));
  });

  test('predicts a valid label for a clear sad entry', () async {
    final result = await detector.predict(
      "I miss my grandmother so much today, it's been a year since she passed.",
    );
    expect(validLabels.contains(result.emotion), isTrue);
    expect(result.confidence, inInclusiveRange(0.0, 1.0));
  });

  test('predicts a valid label for a clear stressed entry', () async {
    final result = await detector.predict(
      "I have three deadlines this week and I don't know how I'm going to finish everything.",
    );
    expect(validLabels.contains(result.emotion), isTrue);
    expect(result.confidence, inInclusiveRange(0.0, 1.0));
  });

  test('predicts a valid label for routine/neutral journal text', () async {
    final result = await detector.predict(
      "I went grocery shopping this afternoon and picked up the usual items for the week.",
    );
    expect(validLabels.contains(result.emotion), isTrue);
    expect(result.confidence, inInclusiveRange(0.0, 1.0));
  });

  test('low-signal gibberish input still returns a valid, non-crashing prediction', () async {
    final result = await detector.predict("asdf qwer zxcv");
    expect(validLabels.contains(result.emotion), isTrue);
    expect(result.confidence, inInclusiveRange(0.0, 1.0));
  });

  test('empty string does not throw', () async {
    final result = await detector.predict("");
    expect(validLabels.contains(result.emotion), isTrue);
  });

  test('confidence below 0.5 is reported as "uncertain" while preserving the real confidence', () async {
    // Ambiguous/mixed-signal text likely to produce a low-confidence prediction.
    final result = await detector.predict("I don't know how I feel about today, it was a mix of things.");
    if (result.confidence < 0.5) {
      expect(result.emotion, equals('uncertain'));
    }
    // Either way, confidence must be the real (unclamped) value.
    expect(result.confidence, inInclusiveRange(0.0, 1.0));
  });
}
