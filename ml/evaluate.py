"""Evaluate the trained model on two held-out sets:

  1. The GoEmotions-derived test split (artifacts/processed/test.csv) --
     never seen during training or model selection (see train.py).
  2. The hand-written, balanced journal-style eval set
     (eval_set/journal_examples.csv) -- not derived from GoEmotions at all.
     This is the number that actually matters for Mindly's use case, since
     journal entries look nothing like single out-of-context Reddit
     comments.

Reports, for both: accuracy, macro precision/recall/F1, per-class
precision/recall/F1, and a confusion matrix (printed + saved as PNG).

Run: python evaluate.py
"""

from __future__ import annotations

import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import tensorflow as tf
from sklearn.metrics import (
    ConfusionMatrixDisplay,
    classification_report,
    confusion_matrix,
)

from label_mapping import MINDLY_LABELS
from tokenizer import Vocab

ML_DIR = Path(__file__).parent
ARTIFACTS_DIR = ML_DIR / "artifacts"
PROCESSED_DIR = ARTIFACTS_DIR / "processed"
REPORTS_DIR = ARTIFACTS_DIR / "reports"
EVAL_SET_PATH = ML_DIR / "eval_set" / "journal_examples.csv"

LABEL_TO_INDEX = {label: i for i, label in enumerate(MINDLY_LABELS)}


def load_artifacts() -> tuple[tf.keras.Model, Vocab]:
    model = tf.keras.models.load_model(ARTIFACTS_DIR / "model.keras")
    vocab = Vocab.load(ARTIFACTS_DIR / "vocab.json")
    return model, vocab


def evaluate_on(df: pd.DataFrame, model: tf.keras.Model, vocab: Vocab, name: str) -> dict:
    X = np.array([vocab.encode(t) for t in df["text"].astype(str)], dtype=np.int32)
    y_true = np.array([LABEL_TO_INDEX[label] for label in df["label"]], dtype=np.int32)

    probs = model.predict(X, verbose=0)
    y_pred = np.argmax(probs, axis=1)

    report = classification_report(
        y_true,
        y_pred,
        labels=list(range(len(MINDLY_LABELS))),
        target_names=MINDLY_LABELS,
        output_dict=True,
        zero_division=0,
    )

    print(f"\n{'=' * 70}\nEvaluation: {name} (n={len(df)})\n{'=' * 70}")
    print(
        classification_report(
            y_true,
            y_pred,
            labels=list(range(len(MINDLY_LABELS))),
            target_names=MINDLY_LABELS,
            zero_division=0,
        )
    )
    print(f"Accuracy: {report['accuracy']:.4f}")
    print(f"Macro precision: {report['macro avg']['precision']:.4f}")
    print(f"Macro recall:    {report['macro avg']['recall']:.4f}")
    print(f"Macro F1:        {report['macro avg']['f1-score']:.4f}")

    cm = confusion_matrix(y_true, y_pred, labels=list(range(len(MINDLY_LABELS))))
    print("\nConfusion matrix (rows=true, cols=predicted):")
    header = "            " + " ".join(f"{l[:6]:>6s}" for l in MINDLY_LABELS)
    print(header)
    for i, label in enumerate(MINDLY_LABELS):
        row = " ".join(f"{v:6d}" for v in cm[i])
        print(f"{label:12s}{row}")

    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    fig, ax = plt.subplots(figsize=(7, 6))
    ConfusionMatrixDisplay(cm, display_labels=MINDLY_LABELS).plot(ax=ax, cmap="Blues", colorbar=False)
    ax.set_title(f"Confusion matrix: {name}")
    plt.tight_layout()
    fig_path = REPORTS_DIR / f"confusion_matrix_{name}.png"
    fig.savefig(fig_path, dpi=150)
    plt.close(fig)
    print(f"Saved confusion matrix plot -> {fig_path}")

    return {
        "name": name,
        "n": len(df),
        "accuracy": report["accuracy"],
        "macro_precision": report["macro avg"]["precision"],
        "macro_recall": report["macro avg"]["recall"],
        "macro_f1": report["macro avg"]["f1-score"],
        "per_class": {
            label: {
                "precision": report[label]["precision"],
                "recall": report[label]["recall"],
                "f1": report[label]["f1-score"],
                "support": report[label]["support"],
            }
            for label in MINDLY_LABELS
        },
        "confusion_matrix": cm.tolist(),
    }


def main() -> None:
    model, vocab = load_artifacts()

    test_df = pd.read_csv(PROCESSED_DIR / "test.csv")
    journal_df = pd.read_csv(EVAL_SET_PATH)

    results = {
        "goemotions_test": evaluate_on(test_df, model, vocab, "goemotions_test"),
        "journal_eval_set": evaluate_on(journal_df, model, vocab, "journal_eval_set"),
    }

    report_path = REPORTS_DIR / "evaluate_report.json"
    report_path.write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(f"\nSaved full evaluation report -> {report_path}")


if __name__ == "__main__":
    main()
