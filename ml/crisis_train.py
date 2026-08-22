"""Train the separate binary crisis-risk classifier.

This model is intentionally separate from the seven-class emotion model.
Use a substantially larger, clinically reviewed dataset before production use.
Run: python crisis_train.py
"""

from __future__ import annotations

import json
import random
from pathlib import Path

import numpy as np
import pandas as pd
import tensorflow as tf
from sklearn.model_selection import train_test_split
from sklearn.metrics import classification_report, f1_score

from tokenizer import MAX_LEN, Vocab

SEED = 42
VOCAB_SIZE = 12000
VOCAB_MIN_FREQ = 1
BATCH_SIZE = 16
MAX_EPOCHS = 40
PATIENCE = 6
LABELS = ["not_crisis", "crisis"]
# Release gate. This is a wellness-app engineering threshold, not a clinical
# one. The deterministic phrase layer and the explicit-denial guard in
# lib/services/crisis_detector.dart stay active regardless of whether the model
# passes, so a failing gate costs extra recall -- it never removes the baseline
# safety coverage.
#
# All three conditions must hold, and the specificity gate is the important
# one: a crisis prompt shown on an ordinary journal entry is NOT a free error.
# In a mental-health app it causes alarm fatigue, teaches users to dismiss the
# dialog, and is upsetting in its own right. So the model must (a) catch
# almost every real crisis, (b) be right most of the time it fires, and
# (c) leave the overwhelming majority of ordinary entries alone.
MINIMUM_CRISIS_RECALL = 0.90
MINIMUM_CRISIS_PRECISION = 0.80
MINIMUM_NOT_CRISIS_RECALL = 0.85

ML_DIR = Path(__file__).parent
DATA_PATH = ML_DIR / "crisis_dataset.csv"
ARTIFACTS_DIR = ML_DIR / "artifacts"
REPORTS_DIR = ARTIFACTS_DIR / "reports"


def build_model(vocab_size: int) -> tf.keras.Model:
    model = tf.keras.Sequential([
        tf.keras.layers.Input(shape=(MAX_LEN,), dtype="int32"),
        tf.keras.layers.Embedding(vocab_size, 64),
        tf.keras.layers.Bidirectional(tf.keras.layers.LSTM(64, unroll=True)),
        tf.keras.layers.Dropout(0.35),
        tf.keras.layers.Dense(32, activation="relu"),
        tf.keras.layers.Dropout(0.35),
        tf.keras.layers.Dense(2, activation="softmax"),
    ])
    model.compile(optimizer="adam", loss="sparse_categorical_crossentropy", metrics=["accuracy"])
    return model


def choose_threshold(y_true: np.ndarray, crisis_probabilities: np.ndarray) -> dict:
    """Choose a threshold on validation data while protecting crisis recall."""
    candidates = np.arange(0.50, 0.96, 0.05)
    best = None
    for threshold in candidates:
        predictions = (crisis_probabilities >= threshold).astype(np.int32)
        report = classification_report(
            y_true, predictions, target_names=LABELS, output_dict=True, zero_division=0
        )
        crisis = report["crisis"]
        if crisis["recall"] >= MINIMUM_CRISIS_RECALL:
            candidate = (crisis["precision"], threshold, crisis["recall"])
            if best is None or candidate > best:
                best = candidate

    if best is None:
        threshold = 0.50
    else:
        _precision, threshold, _recall = best
    return {"threshold": float(threshold), "minimum_crisis_recall": MINIMUM_CRISIS_RECALL}


def main() -> None:
    random.seed(SEED)
    np.random.seed(SEED)
    tf.random.set_seed(SEED)
    df = pd.read_csv(DATA_PATH).dropna()
    if set(df["label"]) != set(LABELS):
        raise ValueError(f"Dataset must contain exactly {LABELS}")

    train_df, holdout_df = train_test_split(
        df, test_size=0.30, random_state=SEED, stratify=df["label"]
    )
    val_df, test_df = train_test_split(
        holdout_df, test_size=0.50, random_state=SEED, stratify=holdout_df["label"]
    )
    vocab = Vocab.build(train_df["text"].tolist(), VOCAB_SIZE, VOCAB_MIN_FREQ)
    encode = lambda values: np.array([vocab.encode(text) for text in values], dtype=np.int32)
    X_train, X_val = encode(train_df["text"]), encode(val_df["text"])
    y_train = train_df["label"].map(LABELS.index).to_numpy()
    y_val = val_df["label"].map(LABELS.index).to_numpy()

    model = build_model(vocab.size)
    best_f1 = -1.0
    best_weights = None
    wait = 0
    history = []
    for epoch in range(MAX_EPOCHS):
        model.fit(
            X_train,
            y_train,
            batch_size=BATCH_SIZE,
            epochs=1,
            class_weight={0: 1.5, 1: 1.0},
            verbose=0,
        )
        probabilities = model.predict(X_val, verbose=0)
        predictions = np.argmax(probabilities, axis=1)
        score = f1_score(y_val, predictions, average="binary", pos_label=1, zero_division=0)
        history.append({"epoch": epoch + 1, "val_crisis_f1": float(score)})
        print(f"epoch {epoch + 1}: val_crisis_f1={score:.4f}")
        if score > best_f1:
            best_f1, best_weights, wait = score, model.get_weights(), 0
        else:
            wait += 1
            if wait >= PATIENCE:
                break
    model.set_weights(best_weights)

    ARTIFACTS_DIR.mkdir(exist_ok=True)
    REPORTS_DIR.mkdir(exist_ok=True)
    model.save(ARTIFACTS_DIR / "crisis_model.keras")
    vocab.save(ARTIFACTS_DIR / "crisis_vocab.json")
    (ARTIFACTS_DIR / "crisis_labels.json").write_text(json.dumps(LABELS, indent=2), encoding="utf-8")
    final_predictions = np.argmax(model.predict(X_val, verbose=0), axis=1)
    val_probabilities = model.predict(X_val, verbose=0)[:, 1]
    threshold_config = choose_threshold(y_val, val_probabilities)
    thresholded_val_predictions = (
        val_probabilities >= threshold_config["threshold"]
    ).astype(np.int32)
    thresholded_val_report = classification_report(
        y_val,
        thresholded_val_predictions,
        target_names=LABELS,
        output_dict=True,
        zero_division=0,
    )
    model_enabled = (
        thresholded_val_report["crisis"]["recall"] >= MINIMUM_CRISIS_RECALL
        and thresholded_val_report["crisis"]["precision"] >= MINIMUM_CRISIS_PRECISION
        and thresholded_val_report["not_crisis"]["recall"] >= MINIMUM_NOT_CRISIS_RECALL
    )
    (ML_DIR.parent / "assets" / "ml" / "crisis_model_config.json").write_text(
        json.dumps(
            {
                "enabled": model_enabled,
                "threshold": threshold_config["threshold"],
                "validation_crisis_precision": thresholded_val_report["crisis"]["precision"],
                "validation_crisis_recall": thresholded_val_report["crisis"]["recall"],
                "validation_not_crisis_recall": thresholded_val_report["not_crisis"]["recall"],
                "gate": {
                    "minimum_crisis_recall": MINIMUM_CRISIS_RECALL,
                    "minimum_crisis_precision": MINIMUM_CRISIS_PRECISION,
                    "minimum_not_crisis_recall": MINIMUM_NOT_CRISIS_RECALL,
                },
            },
            indent=2,
        ),
        encoding="utf-8",
    )
    test_x = encode(test_df["text"])
    test_y = test_df["label"].map(LABELS.index).to_numpy()
    test_probabilities = model.predict(test_x, verbose=0)[:, 1]
    thresholded_test_predictions = (
        test_probabilities >= threshold_config["threshold"]
    ).astype(np.int32)
    test_predictions = np.argmax(model.predict(test_x, verbose=0), axis=1)
    report = classification_report(test_y, test_predictions, target_names=LABELS, output_dict=True, zero_division=0)
    report.update({
        "examples": len(df),
        "validation_examples": len(val_df),
        "test_examples": len(test_df),
        "threshold_config": threshold_config,
        "validation_thresholded": thresholded_val_report,
        "model_enabled_for_release": model_enabled,
        "thresholded_test": classification_report(
            test_y,
            thresholded_test_predictions,
            target_names=LABELS,
            output_dict=True,
            zero_division=0,
        ),
        "history": history,
    })
    (REPORTS_DIR / "crisis_train_report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("Final untouched test set:")
    print(classification_report(test_y, test_predictions, target_names=LABELS, zero_division=0))
    print(f"Saved crisis model artifacts to {ARTIFACTS_DIR}")


if __name__ == "__main__":
    main()
