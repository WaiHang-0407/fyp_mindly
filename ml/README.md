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
python label_mapping.py       # print the mapping table
python prepare_dataset.py     # download GoEmotions, map, clean, split, write artifacts/processed/*.csv
```

Nothing here has been run yet as of this commit — `pip install` and
`python prepare_dataset.py` (which downloads GoEmotions) require your
go-ahead before executing.
