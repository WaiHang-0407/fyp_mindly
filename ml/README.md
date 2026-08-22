# Mindly emotion-detection ML pipeline

Trains a small, on-device text classifier that maps journal text to one of
Mindly's 7 emotions: `angry, anxious, calm, happy, neutral, sad, stressed`.
Training data is derived from [GoEmotions](https://github.com/google-research/google-research/tree/master/goemotions)
(28 labels), remapped to the 7 Mindly classes.

This pipeline is deliberately **not** a transformer fine-tune. The model is
a lightweight BiLSTM (842K params, 2.14MB as fp16 TFLite) that runs fully
offline inside the Flutter app via `tflite_flutter`. It converts to
standard TFLite builtin ops only — no Select TF Ops / Flex delegate
required (verified in `export_model.py`).

## Status — pipeline complete

- [x] `label_mapping.py` — 28 -> 7 label mapping (source of truth)
- [x] `prepare_dataset.py` — load, map, clean, split GoEmotions
- [x] `train.py` — vocab + BiLSTM, trained with journal-style augmentation
      data (`augmentation/journal_train_augment.csv`, train-only, disjoint
      from the eval set) to close the GoEmotions-vs-journal-prose domain
      gap; see the module docstring's "Round 2" section for what changed
      and why.
- [x] `eval_set/journal_examples.csv` — 105 hand-written, balanced (15/class)
      journal-style examples, held out, never trained on
- [x] `evaluate.py` — metrics on GoEmotions test split + journal eval set
- [x] `export_model.py` — TFLite conversion + Flutter-compatibility check
      (fp32 and fp16 variants, both builtins-only, both 100% argmax
      parity with the Keras model on the journal eval set)

## Final results (journal eval set — the metric that matters for this use case)

Accuracy 0.55, macro precision 0.58, macro recall 0.55, macro F1 0.545.
Per-class F1: stressed 0.69, sad 0.60, happy 0.61, angry 0.52, calm 0.52,
neutral 0.50, anxious 0.38 (weakest — structurally the smallest class in
GoEmotions itself, see Checkpoint B numbers below). Full per-class
precision/recall/F1 and confusion matrices: `artifacts/reports/evaluate_report.json`
and `artifacts/reports/confusion_matrix_*.png`.

Shipped model: `assets/ml/emotion_model.tflite` (fp16-quantized, 2.14MB).

## Label mapping (GoEmotions 28 -> Mindly 7)

Every GoEmotions label is assigned to exactly one Mindly class. See
`label_mapping.py` for the authoritative table (run
`python label_mapping.py` to print it) and inline rationale comments.

| Mindly class | GoEmotions source labels |
|---|---|
| angry | anger, disgust |
| anxious | fear, nervousness |
| stressed | annoyance, disapproval, confusion |
| calm | relief, approval |
| happy | admiration, amusement, caring, desire, excitement, gratitude, joy, love, optimism, pride |
| sad | disappointment, embarrassment, grief, remorse, sadness |
| neutral | neutral, curiosity, realization, surprise |

`calm` and `stressed` have no direct GoEmotions analogue and are the
weakest-grounded, lowest-count mappings — expect these to need the most
attention during class-imbalance handling and evaluation. This is checked
explicitly in `prepare_dataset.py`'s distribution reports and in
`evaluate.py`'s per-class metrics, not assumed away.

## Dataset source

We use the HuggingFace `datasets` "simplified" config of GoEmotions
(`load_dataset("go_emotions", "simplified")`). This is the dataset
authors' own majority-vote aggregation across multiple human raters, with
low-agreement / marked-"very unclear" examples already excluded as part of
that official release, and it preserves the original paper's train /
validation / test split. We build directly on top of that release rather
than re-deriving rater agreement from the "raw" per-rater config — doing
so would just re-implement (with more chances for bugs) a process the
dataset's own authors already did and documented.

## Multi-label handling

GoEmotions examples can carry more than one label. `prepare_dataset.py`
resolves this per example:

- If every one of an example's GoEmotions labels maps to the **same**
  Mindly class, the example is kept with that single Mindly label.
- If an example's labels map to **different** Mindly classes (e.g. one
  label -> `angry`, another -> `sad`), the example is **dropped** as
  genuinely ambiguous rather than guessed at.
- Examples with zero labels are dropped.

All drops are counted and printed per split — see the
"Multi-label resolution: drop counts" section of `prepare_dataset.py`'s
output.

## No data leakage

- Splits follow GoEmotions' **official** train/validation/test assignment
  (not a random re-split), so the split boundary the dataset authors
  validated against is preserved.
- A cross-split exact-text de-duplication pass then removes any example
  whose (normalized) text appears in more than one split, with priority
  `test > validation > train` — i.e. duplicates are removed from the
  lower-priority split so the held-out sets stay clean even at the cost of
  a slightly smaller training set.
- A separate, hand-written, journal-style evaluation set (`eval_set/`,
  not derived from GoEmotions at all) is used as the second, arguably more
  important, evaluation signal — see `evaluate.py`.

## Class imbalance

Handled in `train.py` via class-weighted loss (and/or oversampling of the
smallest classes, `calm`/`stressed`) computed from the post-mapping
training distribution — not naively optimizing raw accuracy on an
imbalanced set.

## Reproducing so far

```bash
cd ml
pip install -r requirements.txt

# emotion model (7 classes)
python label_mapping.py       # print the 28 -> 7 mapping table
python prepare_dataset.py     # download GoEmotions, map, clean, split -> artifacts/processed/*.csv
python train.py               # vocab + BiLSTM -> artifacts/emotion_model.keras
python evaluate.py            # metrics on GoEmotions test + the journal eval set
python export_model.py        # -> assets/ml/{emotion_model.tflite,vocab.json,labels.json}

# crisis model (binary, currently gated OFF -- see below)
python crisis_train.py        # -> artifacts/crisis_* and assets/ml/crisis_model_config.json
python crisis_export.py       # -> assets/ml/{crisis_model.tflite,crisis_vocab.json,crisis_labels.json}
```

`prepare_dataset.py` downloads GoEmotions and needs network access; every
other step is offline. Inference in the app is offline in all cases.

## Crisis-risk model

A **separate** binary classifier (`crisis` / `not_crisis`) that decides whether
a journal entry suggests risk of self-harm, so the app can surface Malaysian
crisis support. Trained by `crisis_train.py` from `crisis_dataset.csv`,
exported by `crisis_export.py`. It shares the tokenizer with the emotion model
but has its own vocabulary; the two models are never mixed.

### The app does not rely on this model

`lib/services/crisis_detector.dart` applies three layers in order:

1. **Denial guard** -- an explicit first-person denial ("I don't want to kill
   myself", "saya tidak mahu membunuh diri") vetoes the alert before anything
   else runs. Negation is handled with a deterministic rule, not learned,
   because a small BiLSTM has no reliable grasp of negation scope: the denial
   and the disclosure share every keyword.
2. **Phrase layer** -- high-signal English and Malay wording. Deterministic and
   always available; this is the baseline coverage and it survives any asset
   failing to load.
3. **Learned model** -- consulted only for text layer 2 did not already flag,
   so it can add recall but never override the denial guard.

### Release gate -- the model is currently DISABLED

`crisis_train.py` writes `assets/ml/crisis_model_config.json`, and its
`enabled` flag is computed, not hand-set. All three conditions must hold:

| gate | required | measured |
|---|---|---|
| crisis recall | >= 0.90 | 1.00 |
| crisis precision | >= 0.80 | **0.56** |
| not_crisis recall (specificity) | >= 0.85 | **0.20** |

So `enabled` is `false` and the shipped app runs on layers 1-2 only. The
specificity number is why: at 0.20, roughly four in five ordinary journal
entries would raise a crisis dialog. In a mental-health app a false alarm is
not a cheap error -- it causes alarm fatigue, trains users to dismiss the
dialog, and is distressing on its own. Recall alone does not justify shipping.

The honest reason the numbers are poor is the dataset: `crisis_dataset.csv` has
**135 hand-written rows** (70 crisis / 65 not_crisis), which leaves 20
validation and 21 test examples. That is far too small to either train or
trust. The gate stays; the fix is a substantially larger, clinically reviewed
dataset, after which the model activates on its own with no code change.

This is a supportive wellness feature, not a diagnosis, clinical assessment, or
emergency service. Users at immediate risk should always be directed to
professional or emergency support.
