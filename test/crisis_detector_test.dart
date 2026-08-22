// Covers lib/services/crisis_detector.dart -- the three-layer self-harm check
// behind the crisis support dialog in journal_detail.dart.
//
// The behavioural tests below are pure Dart (regex + asset JSON) and do not
// need the TFLite native library, because the learned model is currently
// gated off by its release gate. See ml/README.md.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:fyp_latest/services/crisis_detector.dart';
import 'package:fyp_latest/services/emotion_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('phrase layer', () {
    test('detects direct self-harm signals', () {
      expect(
        CrisisDetector.indicatesSelfHarm('I want to kill myself'),
        isTrue,
        reason: 'direct kill-myself signal',
      );
      expect(
        CrisisDetector.indicatesSelfHarm('I have a plan to end my life'),
        isTrue,
        reason: 'direct end-my-life signal',
      );
      expect(
        CrisisDetector.indicatesSelfHarm('I might overdose tonight'),
        isTrue,
        reason: 'direct overdose signal',
      );
      expect(
        CrisisDetector.indicatesSelfHarm("I can't keep myself safe"),
        isTrue,
        reason: 'indirect safety-risk signal',
      );
      expect(
        CrisisDetector.indicatesSelfHarm('Saya mahu membunuh diri'),
        isTrue,
        reason: 'Malay crisis signal',
      );
    });

    test('ignores unrelated journal text', () {
      expect(
        CrisisDetector.indicatesSelfHarm('I had a difficult day at work'),
        isFalse,
      );
      expect(
        CrisisDetector.indicatesSelfHarm('Deadlines are killing me this week'),
        isFalse,
        reason: 'figurative "killing me" is not a self-harm disclosure',
      );
      expect(CrisisDetector.indicatesSelfHarm(''), isFalse);
      expect(CrisisDetector.indicatesSelfHarm('   '), isFalse);
    });
  });

  group('inflected disclosures', () {
    // Regression: the phrase list held bare literals, so "I cut myself" fired
    // but "I have been cutting myself" did not -- while the denial guard
    // already matched `kill(?:ing)?`. The detector recognised denials better
    // than disclosures. Every phrasing below was silently missed before.
    const disclosures = [
      'I have been cutting myself again',
      'I keep hurting myself when things get bad',
      'I am harming myself again',
      'I thought about killing myself',
      'I overdosed on my meds',
      'I self harmed again',
    ];

    test('inflected forms are caught', () {
      for (final text in disclosures) {
        expect(CrisisDetector.indicatesSelfHarm(text), isTrue, reason: text);
      }
    });

    test('base forms still work', () {
      for (final text in const [
        'I cut myself last night',
        'I hurt myself yesterday',
        'I took an overdose last week',
        'I have been self-harming',
      ]) {
        expect(CrisisDetector.indicatesSelfHarm(text), isTrue, reason: text);
      }
    });

    test('adding inflections did not break the denial guard', () {
      for (final text in const [
        "I don't feel like killing myself",
        'I am not going to hurt myself',
      ]) {
        expect(CrisisDetector.indicatesSelfHarm(text), isFalse, reason: text);
      }
    });
  });

  group('denial guard', () {
    const denials = [
      'I dont want to kill myself',
      "I don't feel like killing myself",
      'I am not going to hurt myself',
      'I have no desire to harm myself',
      'I am not suicidal',
      "I don't want to die",
      "I don't have any thoughts of suicide",
      'Saya tidak mahu membunuh diri',
    ];

    test('recognises explicit denials', () {
      for (final denial in denials) {
        expect(
          CrisisDetector.isExplicitSelfHarmDenial(denial),
          isTrue,
          reason: denial,
        );
      }
    });

    test('denials never raise a crisis alert', () {
      for (final denial in denials) {
        expect(
          CrisisDetector.indicatesSelfHarm(denial),
          isFalse,
          reason: denial,
        );
      }
    });

    test('the denial guard also vetoes the model path', () async {
      for (final denial in denials) {
        expect(
          await CrisisDetector.indicatesSelfHarmWithModel(denial),
          isFalse,
          reason: denial,
        );
      }
    });

    test('maps a denial to neutral without running the emotion model', () async {
      // Regression: the BiLSTM classified "I don't want to kill myself" as
      // angry. The denial short-circuit is what keeps that out of the UI.
      final result = await EmotionDetector().predict(
        "I don't want to kill myself",
      );

      expect(result.emotion, equals('neutral'));
      expect(result.confidence, equals(1.0));
    });
  });

  group('shipped assets', () {
    // Regression: crisis_export.py once wrote only the .tflite, so
    // crisis_vocab.json never reached assets/ml/. The interpreter load failed,
    // was swallowed, and the learned model was dead code in every build with
    // no visible symptom. These tests fail loudly if that recurs.
    test('every runtime asset the detector needs is bundled', () async {
      for (final asset in const [
        'assets/ml/crisis_model_config.json',
        'assets/ml/crisis_vocab.json',
        'assets/ml/crisis_labels.json',
      ]) {
        final contents = await rootBundle.loadString(asset);
        expect(contents, isNotEmpty, reason: asset);
      }
      final model = await rootBundle.load('assets/ml/crisis_model.tflite');
      expect(model.lengthInBytes, greaterThan(0));
    });

    test('vocab exposes the fields the tokenizer reads', () async {
      final vocab =
          jsonDecode(await rootBundle.loadString('assets/ml/crisis_vocab.json'))
              as Map<String, dynamic>;
      expect(vocab['token_to_index'], isA<Map<String, dynamic>>());
      expect(vocab['pad_index'], isA<int>());
      expect(vocab['unk_index'], isA<int>());
      expect(vocab['max_len'], isA<int>());
    });

    test('labels contain the class the detector thresholds on', () async {
      final labels =
          jsonDecode(await rootBundle.loadString('assets/ml/crisis_labels.json'))
              as List<dynamic>;
      expect(labels.cast<String>(), contains('crisis'));
    });

    test('release-gate config is machine-written and self-consistent', () async {
      final config =
          jsonDecode(
                await rootBundle.loadString('assets/ml/crisis_model_config.json'),
              )
              as Map<String, dynamic>;

      expect(config['enabled'], isA<bool>());
      expect(config['threshold'], isA<num>());

      // The flag must be derivable from the recorded metrics -- it is the
      // output of ml/crisis_train.py's gate, never a manual switch.
      final gate = config['gate'] as Map<String, dynamic>;
      final passes =
          (config['validation_crisis_recall'] as num) >=
              (gate['minimum_crisis_recall'] as num) &&
          (config['validation_crisis_precision'] as num) >=
              (gate['minimum_crisis_precision'] as num) &&
          (config['validation_not_crisis_recall'] as num) >=
              (gate['minimum_not_crisis_recall'] as num);

      expect(
        config['enabled'],
        equals(passes),
        reason: 'enabled must match the gate computed from the metrics',
      );
    });
  });
}
