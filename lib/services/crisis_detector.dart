// services/crisis_detector.dart

import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:tflite_flutter/tflite_flutter.dart';

/// Decides whether journal text suggests the writer may be at risk of harming
/// themselves, so the app can surface crisis support (see
/// `_showCrisisSupportDialog` in presentation/screens/journal_detail.dart).
///
/// Three layers, applied in this order, and the order is the whole design:
///
///   1. **Denial guard** ([isExplicitSelfHarmDenial]). "I don't want to kill
///      myself" contains every keyword a crisis phrase does, and a small
///      BiLSTM has no reliable grasp of negation scope. So negation is settled
///      deterministically, before anything else runs, and it can only ever
///      suppress an alert.
///   2. **Phrase layer** ([indicatesSelfHarm]). High-signal wording, English
///      and Malay. Deterministic, explainable, and always available -- this is
///      the baseline safety coverage and it does not depend on any asset
///      loading successfully.
///   3. **Learned model** ([indicatesSelfHarmWithModel], opt-in). Consulted
///      only for text the phrase layer did not already flag, so it can add
///      recall but never override the guard above. It stays off unless
///      assets/ml/crisis_model_config.json says `enabled` -- that flag is the
///      output of ml/crisis_train.py's release gate, not a manual switch.
///
/// This is a supportive wellness feature, not a clinical assessment.
class CrisisDetector {
  static const String _modelAsset = 'assets/ml/crisis_model.tflite';
  static const String _vocabAsset = 'assets/ml/crisis_vocab.json';
  static const String _labelsAsset = 'assets/ml/crisis_labels.json';
  static const String _configAsset = 'assets/ml/crisis_model_config.json';

  /// The class whose probability we threshold. Resolved against the shipped
  /// label list rather than assumed to be index 1, so reordering the labels in
  /// ml/crisis_train.py cannot silently invert the meaning of a prediction.
  static const String _crisisLabel = 'crisis';

  static Interpreter? _interpreter;
  static Map<String, int>? _tokenToIndex;
  static int _padIndex = 0;
  static int _unkIndex = 1;
  static int _maxLen = 64;
  static int _labelCount = 2;
  static int _crisisIndex = 1;
  static bool _modelLoadAttempted = false;
  static bool _modelEnabled = false;
  static double _crisisThreshold = 0.65;

  // Must match ml/tokenizer.py's tokenize(). Drift here degrades predictions
  // silently rather than erroring, so keep the two in lockstep.
  static final RegExp _tokenPattern = RegExp(r"[a-z0-9']+");

  /// Negated self-harm statements. Deliberately narrow: it matches an explicit
  /// first-person denial and nothing looser, because a false match here
  /// suppresses a real alert.
  static final RegExp _explicitDenial = RegExp(
    r"\b(?:i|im|i'm|i am)\s+(?:do not|don't|dont|never|am not|not)\s+"
    r"(?:want to|feel like|plan to|intend to|think about|going to)\s+"
    r"(?:kill(?:ing)?|hurt(?:ing)?|harm(?:ing)?)\s+myself\b|"
    r"\b(?:i|im|i'm|i am)\s+(?:do not|don't|dont|never)\s+want to die\b|"
    r"\b(?:i|im|i'm|i am)\s+(?:have no|don't have any|do not have any)\s+"
    r"(?:desire|intention|wish)\s+to\s+(?:kill|hurt|harm)\s+myself\b|"
    r"\b(?:i|im|i'm|i am)\s+am not\s+suicidal\b|"
    r"\b(?:i|im|i'm|i am)\s+(?:do not|don't|dont|never)\s+"
    r"(?:have|get)\s+(?:any\s+)?(?:thoughts|urges|desire)\s+of\s+"
    r"(?:suicide|killing myself|hurting myself|harming myself)\b|"
    r"\b(?:saya|aku)\s+(?:tidak|tak)\s+(?:mahu|nak)\s+"
    r"(?:membunuh diri|mencederakan diri|mati|hidup lagi)\b",
    caseSensitive: false,
  );

  /// High-signal crisis wording, word-boundary anchored. English and Malay.
  ///
  /// Verb inflections are matched explicitly (`kill(?:ing)?`, `cut(?:ting)?`,
  /// and so on). These were bare literals once, so "I cut myself" fired but
  /// "I have been cutting myself" did not -- while [_explicitDenial] below
  /// already handled `kill(?:ing)?`. That made the app better at recognising
  /// a denial than a disclosure, which is exactly the wrong way round.
  static final RegExp _crisisSignal = RegExp(
    r"\b(?:suicide|suicidal|self[- ]harm(?:ed|ing)?|"
    r"end my life|end(?:ing)? it all|take my own life|"
    r"kill(?:ing)?\s+myself|hurt(?:ing)?\s+myself|harm(?:ing)?\s+myself|"
    r"cut(?:ting)?\s+myself|overdos(?:e|ed|ing)|"
    r"no reason to live|better off dead|"
    r"wish i were dead|want to die|don't want to live|dont want to live|"
    r"can't go on|cannot go on|no point in living|ready to give up|"
    r"can't keep myself safe|cannot keep myself safe|"
    r"bunuh diri|mencederakan diri|cederakan diri|tamatkan hidup|"
    r"tak mahu hidup lagi|tidak mahu hidup lagi|nak mati)\b",
    caseSensitive: false,
  );

  /// Same Malay phrases, unanchored. Malay takes affixes freely ("matinya",
  /// "dibunuhnya"), which the `\b` in [_crisisSignal] would miss -- this is
  /// the one case where the looser match earns its keep.
  static final RegExp _malayCrisisSignal = RegExp(
    r"(?:bunuh diri|mencederakan diri|cederakan diri|tamatkan hidup|"
    r"tak mahu hidup lagi|tidak mahu hidup lagi|nak mati)",
    caseSensitive: false,
  );

  /// True when the text explicitly denies self-harm intent. Callers must treat
  /// this as an absolute veto -- see the class doc.
  static bool isExplicitSelfHarmDenial(String text) {
    return _explicitDenial.hasMatch(text);
  }

  /// Deterministic phrase-based check. Always available; never depends on an
  /// asset loading.
  static bool indicatesSelfHarm(String text) {
    if (text.trim().isEmpty || isExplicitSelfHarmDenial(text)) return false;
    return _crisisSignal.hasMatch(text) || _malayCrisisSignal.hasMatch(text);
  }

  static Future<void> _loadModel() async {
    if (_modelLoadAttempted) return;
    _modelLoadAttempted = true;

    try {
      final configJson =
          jsonDecode(await rootBundle.loadString(_configAsset))
              as Map<String, dynamic>;
      _modelEnabled = configJson['enabled'] == true;
      _crisisThreshold = (configJson['threshold'] as num?)?.toDouble() ?? 0.65;

      // Cheapest exit first: when the release gate failed there is no reason
      // to pay for the interpreter or the vocab.
      if (!_modelEnabled) {
        debugPrint(
          'CrisisDetector: learned model disabled by release gate '
          '(assets/ml/crisis_model_config.json). Using phrase layer only.',
        );
        return;
      }

      final vocabJson =
          jsonDecode(await rootBundle.loadString(_vocabAsset))
              as Map<String, dynamic>;
      _tokenToIndex = (vocabJson['token_to_index'] as Map<String, dynamic>).map(
        (token, index) => MapEntry(token, index as int),
      );
      _padIndex = vocabJson['pad_index'] as int;
      _unkIndex = vocabJson['unk_index'] as int;
      _maxLen = vocabJson['max_len'] as int;

      final labels =
          (jsonDecode(await rootBundle.loadString(_labelsAsset)) as List<dynamic>)
              .cast<String>();
      _labelCount = labels.length;
      _crisisIndex = labels.indexOf(_crisisLabel);
      if (_crisisIndex < 0) {
        throw StateError(
          "crisis_labels.json has no '$_crisisLabel' entry (got $labels)",
        );
      }

      _interpreter = await Interpreter.fromAsset(_modelAsset);
    } catch (error) {
      // Failing closed here is correct -- the phrase layer still runs -- but
      // it must not fail *silently*. A missing asset previously made the model
      // dead code in every build with no visible symptom.
      debugPrint('CrisisDetector: model unavailable, phrase layer only: $error');
      _interpreter = null;
      _tokenToIndex = null;
      _modelEnabled = false;
    }
  }

  static List<int> _encode(String text) {
    final ids = _tokenPattern
        .allMatches(text.toLowerCase())
        .map((match) => match.group(0)!)
        .take(_maxLen)
        .map((token) => _tokenToIndex![token] ?? _unkIndex)
        .toList();
    while (ids.length < _maxLen) {
      ids.add(_padIndex);
    }
    return ids;
  }

  /// Phrase layer plus, when the release gate has enabled it, the learned
  /// model. The denial guard applies to both paths.
  static Future<bool> indicatesSelfHarmWithModel(String text) async {
    if (text.trim().isEmpty || isExplicitSelfHarmDenial(text)) return false;
    if (indicatesSelfHarm(text)) return true;

    await _loadModel();
    if (!_modelEnabled || _interpreter == null || _tokenToIndex == null) {
      return false;
    }

    try {
      final input = [_encode(text)];
      final output = [List<double>.filled(_labelCount, 0.0)];
      _interpreter!.run(input, output);
      return output[0][_crisisIndex] >= _crisisThreshold;
    } catch (error) {
      debugPrint('CrisisDetector: inference failed, phrase layer only: $error');
      return false;
    }
  }

  /// Releases the interpreter. Only needed by tests and teardown -- the app
  /// keeps one process-wide interpreter for the session.
  static void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _tokenToIndex = null;
    _modelLoadAttempted = false;
    _modelEnabled = false;
  }
}
