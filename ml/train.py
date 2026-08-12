"""Train the Mindly emotion classifier (BiLSTM) on the processed GoEmotions data.

Reads artifacts/processed/{train,validation}.csv (from prepare_dataset.py),
builds a word-level vocab from the training split only, addresses class
imbalance (see below), trains a small BiLSTM classifier, and writes:

  artifacts/model.keras        - trained Keras model
  artifacts/vocab.json         - tokenizer vocab (also copied to Flutter assets later)
  artifacts/labels.json        - ordered Mindly label list (model output index order)
  artifacts/reports/train_report.json - training history + summary

The GoEmotions *test* split is intentionally never touched here -- it is
reserved entirely for evaluate.py so training/model-selection decisions
cannot leak into the held-out metric.

=== Round 2 changes (after Checkpoint C) ===
The first trained model scored macro F1 0.48 on the GoEmotions test split
but only 0.30 on the hand-written journal eval set (eval_set/, held out,
never trained on) -- a clear domain-gap problem: GoEmotions is short,
reactive, informal Reddit comments, while journal entries are first-person,
reflective diary prose. The model had learned Reddit-comment surface
patterns (profanity, aggressive/exclamatory phrasing) for angry/anxious/
stressed that calm journal prose simply doesn't use even when describing
the same underlying emotion, and it was also visibly overfitting (train
accuracy 0.74+ vs. validation accuracy 0.58 by epoch 5). Two changes:

  1. A *training-only* journal-style augmentation set
     (augmentation/journal_train_augment.csv, 245 hand-written examples,
     35/class) is merged into the training data before vocab-building and
     oversampling. This is a *different, disjoint* set of examples from
     eval_set/journal_examples.csv (verified: zero exact-text overlap) --
     it exists purely to expose the model to in-domain journal phrasing
     during training; the held-out eval set remains untouched.
  2. Regularization increased (dropout 0.3 -> 0.5, added recurrent_dropout
     0.2) and the oversampling cap changed from "up to the class median"
     (which was up to ~4.3x duplication for `anxious`) to "at most 3x each
     class's own count", to reduce how much the model can simply memorize
     duplicated minority-class examples.

Class imbalance strategy (train split, see prepare_dataset.py's Checkpoint B
report for the GoEmotions-only source numbers; augmentation rows shift
these -- final combined counts are printed at runtime):
    neutral 15788, happy 12526, stressed 3893, sad 2320, calm 1964,
    angry 1557, anxious 539 (+245 total augmentation rows, 35 per class)
`anxious` is the true bottleneck (29x rarer than neutral in GoEmotions
alone), not `calm`/`stressed` as originally anticipated in the plan. We
address this in two layers rather than one, since relying on extreme class
weights alone tends to destabilize training on so few examples:
  1. Bounded oversampling (random duplication, seeded), capped at 3x a
     class's own (post-augmentation) count.
  2. `class_weight='balanced'` (sklearn) computed on top of the
     already-oversampled distribution, to handle the remaining gap to
     happy/neutral.
Early stopping and model selection are driven by validation macro-F1 (not
accuracy), since accuracy on this distribution is dominated by the
neutral/happy majority and would reward ignoring `anxious` entirely.

Run: python train.py
"""

from __future__ import annotations

import json
import random
from pathlib import Path

import numpy as np
import pandas as pd
import tensorflow as tf
from sklearn.metrics import f1_score
from sklearn.utils.class_weight import compute_class_weight

from label_mapping import MINDLY_LABELS
from tokenizer import MAX_LEN, Vocab

SEED = 42
VOCAB_SIZE = 12000
VOCAB_MIN_FREQ = 2
EMBED_DIM = 64
LSTM_UNITS = 64
DENSE_UNITS = 64
DROPOUT = 0.5
RECURRENT_DROPOUT = 0.2
BATCH_SIZE = 64
MAX_EPOCHS = 40
EARLY_STOP_PATIENCE = 6
MAX_OVERSAMPLE_RATIO = 3.0

ML_DIR = Path(__file__).parent
PROCESSED_DIR = ML_DIR / "artifacts" / "processed"
AUGMENT_PATH = ML_DIR / "augmentation" / "journal_train_augment.csv"
EVAL_SET_PATH = ML_DIR / "eval_set" / "journal_examples.csv"
ARTIFACTS_DIR = ML_DIR / "artifacts"
REPORTS_DIR = ARTIFACTS_DIR / "reports"

LABEL_TO_INDEX = {label: i for i, label in enumerate(MINDLY_LABELS)}


def set_seeds(seed: int) -> None:
    random.seed(seed)
    np.random.seed(seed)
    tf.random.set_seed(seed)


def load_split(name: str) -> pd.DataFrame:
    df = pd.read_csv(PROCESSED_DIR / f"{name}.csv")
    if df["label"].isna().any() or (df["text"].astype(str).str.len() == 0).any():
        raise ValueError(f"{name}.csv contains empty text/label rows -- check prepare_dataset.py output")
    return df


def load_augmentation_set() -> pd.DataFrame:
    """Training-only journal-style examples (see module docstring, Round 2).

    Asserts zero exact-text overlap with the held-out eval set -- this data
    exists to teach in-domain phrasing, not to pad out the thing we later
    grade ourselves against.
    """
    aug_df = pd.read_csv(AUGMENT_PATH)
    eval_df = pd.read_csv(EVAL_SET_PATH)

    aug_norm = set(aug_df["text"].str.strip().str.lower())
    eval_norm = set(eval_df["text"].str.strip().str.lower())
    overlap = aug_norm & eval_norm
    if overlap:
        raise ValueError(
            f"augmentation/journal_train_augment.csv overlaps with the held-out "
            f"eval set on {len(overlap)} example(s) -- this would leak eval "
            f"examples into training: {sorted(overlap)[:5]}"
        )

    print(f"Loaded {len(aug_df)} training-only journal augmentation examples (0 overlap with held-out eval set)")
    return aug_df


def oversample_minority_classes(df: pd.DataFrame, seed: int, max_ratio: float) -> pd.DataFrame:
    """Oversample each class below the median up to the median, capped at
    max_ratio times that class's own count -- avoids pure duplication doing
    all the work for the rarest classes (e.g. anxious)."""
    counts = df["label"].value_counts()
    median = int(counts.median())
    print(f"Oversampling target (median class count): {median}, capped at {max_ratio}x each class's own count")

    parts = [df]
    for label, count in counts.items():
        target = min(median, int(count * max_ratio))
        if count < target:
            extra = df[df["label"] == label].sample(n=target - count, replace=True, random_state=seed)
            parts.append(extra)
            print(f"  {label:10s} {count:6d} -> {target:6d} (+{target - count} duplicated)")
        else:
            print(f"  {label:10s} {count:6d} (unchanged, already >= target)")

    out = pd.concat(parts, ignore_index=True)
    out = out.sample(frac=1.0, random_state=seed).reset_index(drop=True)  # shuffle
    return out


def encode_dataset(df: pd.DataFrame, vocab: Vocab) -> tuple[np.ndarray, np.ndarray]:
    X = np.array([vocab.encode(t) for t in df["text"].astype(str)], dtype=np.int32)
    y = np.array([LABEL_TO_INDEX[label] for label in df["label"]], dtype=np.int32)
    return X, y


def build_model(vocab_size: int) -> tf.keras.Model:
    model = tf.keras.Sequential(
        [
            tf.keras.layers.Input(shape=(MAX_LEN,), dtype="int32"),
            # mask_zero=False deliberately: masking pulls in dynamic-shape
            # ops during LSTM execution that are more likely to require
            # Select TF Ops at TFLite conversion time (see export_model.py).
            # The model instead just learns PAD (index 0) is a
            # near-meaningless token.
            tf.keras.layers.Embedding(vocab_size, EMBED_DIM),
            # unroll=True expands the recurrence into MAX_LEN fixed steps at
            # graph-build time instead of a tf.while_loop -- this is what
            # lets a Keras LSTM convert to *builtin* TFLite ops. Feasible
            # here because MAX_LEN=64 is small. Verified programmatically in
            # export_model.py, not assumed.
            tf.keras.layers.Bidirectional(
                tf.keras.layers.LSTM(LSTM_UNITS, unroll=True, recurrent_dropout=RECURRENT_DROPOUT)
            ),
            tf.keras.layers.Dropout(DROPOUT),
            tf.keras.layers.Dense(DENSE_UNITS, activation="relu"),
            tf.keras.layers.Dropout(DROPOUT),
            tf.keras.layers.Dense(len(MINDLY_LABELS), activation="softmax"),
        ]
    )
    model.compile(
        optimizer="adam",
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )
    return model


class MacroF1EarlyStopping(tf.keras.callbacks.Callback):
    """Computes validation macro-F1 each epoch and stops on a plateau.

    Keras' built-in EarlyStopping can't target macro-F1 directly since it
    isn't a metric Keras computes natively for multi-class heads without
    extra plumbing; this callback computes it via sklearn directly against
    the raw validation arrays, which is simpler and unambiguous.
    """

    def __init__(self, X_val: np.ndarray, y_val: np.ndarray, patience: int):
        super().__init__()
        self.X_val = X_val
        self.y_val = y_val
        self.patience = patience
        self.best_f1 = -1.0
        self.best_weights = None
        self.wait = 0
        self.history: list[dict] = []

    def on_epoch_end(self, epoch, logs=None):
        logs = logs or {}
        preds = np.argmax(self.model.predict(self.X_val, verbose=0), axis=1)
        macro_f1 = f1_score(self.y_val, preds, average="macro", zero_division=0)
        per_class_f1 = f1_score(self.y_val, preds, average=None, zero_division=0)
        logs["val_macro_f1"] = macro_f1
        self.history.append(
            {
                "epoch": epoch + 1,
                "val_loss": float(logs.get("val_loss", float("nan"))),
                "val_accuracy": float(logs.get("val_accuracy", float("nan"))),
                "val_macro_f1": float(macro_f1),
                "val_per_class_f1": {label: float(f) for label, f in zip(MINDLY_LABELS, per_class_f1)},
            }
        )
        print(f"  epoch {epoch + 1}: val_loss={logs.get('val_loss'):.4f} val_acc={logs.get('val_accuracy'):.4f} val_macro_f1={macro_f1:.4f}")

        if macro_f1 > self.best_f1:
            self.best_f1 = macro_f1
            self.best_weights = self.model.get_weights()
            self.wait = 0
        else:
            self.wait += 1
            if self.wait >= self.patience:
                print(f"Early stopping: no val_macro_f1 improvement for {self.patience} epochs (best={self.best_f1:.4f})")
                self.model.stop_training = True

    def on_train_end(self, logs=None):
        if self.best_weights is not None:
            self.model.set_weights(self.best_weights)
            print(f"Restored best weights (val_macro_f1={self.best_f1:.4f})")


def main() -> None:
    set_seeds(SEED)
    ARTIFACTS_DIR.mkdir(parents=True, exist_ok=True)
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)

    train_df = load_split("train")
    val_df = load_split("validation")
    aug_df = load_augmentation_set()

    train_df = pd.concat([train_df, aug_df], ignore_index=True)

    print(f"Loaded train={len(train_df)} (incl. {len(aug_df)} augmentation rows) validation={len(val_df)}")
    print("\nTrain class distribution (GoEmotions + augmentation, pre-oversample):")
    print(train_df["label"].value_counts())

    print("\nBuilding vocab from training text only (GoEmotions + augmentation)...")
    vocab = Vocab.build(train_df["text"].astype(str).tolist(), vocab_size=VOCAB_SIZE, min_freq=VOCAB_MIN_FREQ)
    print(f"Vocab size: {vocab.size} (incl. PAD/UNK)")
    vocab.save(ARTIFACTS_DIR / "vocab.json")

    print(f"\nOversampling minority classes (capped at {MAX_OVERSAMPLE_RATIO}x, train split only)...")
    train_bal = oversample_minority_classes(train_df, seed=SEED, max_ratio=MAX_OVERSAMPLE_RATIO)
    print("\nTrain class distribution (post-oversample):")
    print(train_bal["label"].value_counts())

    X_train, y_train = encode_dataset(train_bal, vocab)
    X_val, y_val = encode_dataset(val_df, vocab)

    class_weight_values = compute_class_weight(
        class_weight="balanced",
        classes=np.arange(len(MINDLY_LABELS)),
        y=y_train,
    )
    class_weight = {i: w for i, w in enumerate(class_weight_values)}
    print("\nClass weights (computed on post-oversample distribution):")
    for label, idx in LABEL_TO_INDEX.items():
        print(f"  {label:10s} {class_weight[idx]:.3f}")

    model = build_model(vocab.size)
    model.summary()

    f1_stopper = MacroF1EarlyStopping(X_val, y_val, patience=EARLY_STOP_PATIENCE)
    model.fit(
        X_train,
        y_train,
        validation_data=(X_val, y_val),
        batch_size=BATCH_SIZE,
        epochs=MAX_EPOCHS,
        class_weight=class_weight,
        callbacks=[f1_stopper],
        verbose=2,
    )

    model_path = ARTIFACTS_DIR / "model.keras"
    model.save(model_path)
    print(f"\nSaved model -> {model_path}")

    labels_path = ARTIFACTS_DIR / "labels.json"
    labels_path.write_text(json.dumps(MINDLY_LABELS, indent=2), encoding="utf-8")
    print(f"Saved labels -> {labels_path}")

    report = {
        "seed": SEED,
        "vocab_size": vocab.size,
        "max_len": MAX_LEN,
        "train_examples_augmentation": len(aug_df),
        "train_examples_pre_oversample": len(train_df),
        "train_examples_post_oversample": len(train_bal),
        "validation_examples": len(val_df),
        "best_val_macro_f1": f1_stopper.best_f1,
        "history": f1_stopper.history,
    }
    report_path = REPORTS_DIR / "train_report.json"
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"Saved training report -> {report_path}")


if __name__ == "__main__":
    main()
