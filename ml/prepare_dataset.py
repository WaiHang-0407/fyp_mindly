"""Load GoEmotions, apply the Mindly label mapping, clean, and split.

Pipeline (see README.md for the full write-up):
  1. Load the "simplified" GoEmotions release via HuggingFace `datasets`.
     This release is the dataset authors' own majority-vote aggregation
     across multiple raters, with low-agreement / marked-unclear examples
     already excluded upstream and the original paper's official
     train/validation/test split preserved. We build directly on top of
     that rather than re-deriving rater agreement from the "raw" config
     ourselves, since re-implementing an already-official, already-
     documented aggregation would be redundant and more error-prone, not
     more rigorous.
  2. Inspect raw (28-label) class distribution per split.
  3. Map each example's GoEmotions label set to Mindly label(s) via
     label_mapping.GOEMOTIONS_TO_MINDLY.
  4. Resolve multi-label examples:
       - all mapped labels agree on one Mindly class -> keep, single label
       - mapped labels disagree across Mindly classes -> DROP (ambiguous)
       - example has zero labels -> DROP
     Every drop is counted and reported, never silent.
  5. Inspect post-mapping class distribution per split.
  6. Remove cross-split text duplicates (exact, case/whitespace-normalized)
     so no example's text appears in more than one split -- this is the
     no-data-leakage guarantee. Priority: keep in validation/test over
     train (protecting eval integrity), and keep in test over validation.
  7. Print sample sentences per Mindly class for manual sanity-checking.
  8. Write processed CSVs to artifacts/processed/{train,validation,test}.csv.

Run: python prepare_dataset.py
"""

from __future__ import annotations

import json
import re
import sys
from collections import Counter
from pathlib import Path

# GoEmotions source text includes emoji/unicode punctuation; Windows consoles
# often default to a non-UTF-8 codepage (cp1252) that can't print it.
for _stream in (sys.stdout, sys.stderr):
    if hasattr(_stream, "reconfigure"):
        _stream.reconfigure(encoding="utf-8", errors="replace")

import pandas as pd
from datasets import load_dataset

from label_mapping import GOEMOTIONS_TO_MINDLY, MINDLY_LABELS

ARTIFACTS_DIR = Path(__file__).parent / "artifacts"
PROCESSED_DIR = ARTIFACTS_DIR / "processed"
REPORTS_DIR = ARTIFACTS_DIR / "reports"

SPLIT_NAMES = ["train", "validation", "test"]
SAMPLES_PER_CLASS_TO_PRINT = 3


def _normalize_text(text: str) -> str:
    """Normalize text for cross-split duplicate detection (not for training)."""
    return re.sub(r"\s+", " ", text.strip().lower())


def load_goemotions():
    print("Loading GoEmotions ('simplified' config) via HuggingFace datasets...")
    # The unnamespaced "go_emotions" repo id is the old canonical-dataset
    # script location; newer huggingface_hub versions require the
    # namespaced Hub path the dataset was migrated to.
    ds = load_dataset("google-research-datasets/go_emotions", "simplified")
    label_names = ds["train"].features["labels"].feature.names
    print(f"Loaded splits: { {k: len(v) for k, v in ds.items()} }")
    print(f"Raw label set ({len(label_names)}): {label_names}\n")

    missing = set(label_names) - set(GOEMOTIONS_TO_MINDLY)
    if missing:
        raise ValueError(
            f"label_mapping.py is missing a mapping for GoEmotions labels: {sorted(missing)}"
        )
    return ds, label_names


def report_raw_distribution(ds, label_names) -> None:
    print("=== Raw (28-label) distribution per split ===")
    for split in SPLIT_NAMES:
        counts = Counter()
        for labels in ds[split]["labels"]:
            for lid in labels:
                counts[label_names[lid]] += 1
        total = len(ds[split])
        print(f"\n[{split}] {total} examples")
        for name in sorted(counts, key=lambda n: -counts[n]):
            print(f"  {name:15s} {counts[name]:6d}  ({100 * counts[name] / total:5.1f}% of examples)")
    print()


def map_and_resolve(ds, label_names) -> dict[str, pd.DataFrame]:
    """Apply the 28->7 mapping and drop ambiguous / label-less examples."""
    drop_reasons = {split: Counter() for split in SPLIT_NAMES}
    mapped: dict[str, pd.DataFrame] = {}

    for split in SPLIT_NAMES:
        rows = []
        for text, label_ids in zip(ds[split]["text"], ds[split]["labels"]):
            if not label_ids:
                drop_reasons[split]["no_labels"] += 1
                continue

            mindly_targets = {GOEMOTIONS_TO_MINDLY[label_names[lid]] for lid in label_ids}

            if len(mindly_targets) > 1:
                drop_reasons[split]["ambiguous_multi_label"] += 1
                continue

            rows.append({"text": text, "label": next(iter(mindly_targets))})

        mapped[split] = pd.DataFrame(rows)

    print("=== Multi-label resolution: drop counts ===")
    for split in SPLIT_NAMES:
        kept = len(mapped[split])
        dropped = sum(drop_reasons[split].values())
        total = kept + dropped
        print(f"[{split}] kept {kept}/{total}, dropped {dropped}:")
        for reason, count in drop_reasons[split].items():
            print(f"    {reason}: {count}")
    print()

    return mapped


def report_mindly_distribution(mapped: dict[str, pd.DataFrame], stage: str) -> None:
    print(f"=== Mindly (7-label) distribution per split [{stage}] ===")
    for split in SPLIT_NAMES:
        df = mapped[split]
        counts = df["label"].value_counts()
        total = len(df)
        print(f"\n[{split}] {total} examples")
        for label in MINDLY_LABELS:
            c = int(counts.get(label, 0))
            pct = 100 * c / total if total else 0.0
            print(f"  {label:10s} {c:6d}  ({pct:5.1f}%)")
    print()


def dedupe_across_splits(mapped: dict[str, pd.DataFrame]) -> dict[str, pd.DataFrame]:
    """Guarantee no example text appears in more than one split.

    Priority: test > validation > train. If the same normalized text shows
    up in a higher-priority split, it is removed from the lower-priority
    one(s). This protects the integrity of the held-out metrics over
    maximizing training set size.
    """
    priority = ["test", "validation", "train"]
    seen: set[str] = set()
    removed_counts: dict[str, int] = {}

    result: dict[str, pd.DataFrame] = {}
    for split in priority:
        df = mapped[split].copy()
        norm = df["text"].map(_normalize_text)
        keep_mask = ~norm.isin(seen)
        removed_counts[split] = int((~keep_mask).sum())
        seen.update(norm[keep_mask])
        result[split] = df[keep_mask].reset_index(drop=True)

    print("=== Cross-split de-duplication (leakage prevention) ===")
    for split in SPLIT_NAMES:
        print(f"  {split:12s} removed {removed_counts[split]} example(s) also seen in a higher-priority split")
    print()

    return result


def print_sample_sentences(mapped: dict[str, pd.DataFrame]) -> None:
    print("=== Sample sentences per Mindly class (train split) for mapping sanity-check ===")
    train_df = mapped["train"]
    for label in MINDLY_LABELS:
        examples = train_df[train_df["label"] == label]["text"].head(SAMPLES_PER_CLASS_TO_PRINT).tolist()
        print(f"\n[{label}]")
        for ex in examples:
            print(f"  - {ex!r}")
    print()


def save_processed(mapped: dict[str, pd.DataFrame]) -> None:
    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
    for split in SPLIT_NAMES:
        out_path = PROCESSED_DIR / f"{split}.csv"
        mapped[split].to_csv(out_path, index=False)
        print(f"Wrote {len(mapped[split])} rows -> {out_path}")


def main() -> None:
    ds, label_names = load_goemotions()
    report_raw_distribution(ds, label_names)

    mapped = map_and_resolve(ds, label_names)
    report_mindly_distribution(mapped, stage="post-mapping, pre-dedupe")

    mapped = dedupe_across_splits(mapped)
    report_mindly_distribution(mapped, stage="final, post-dedupe")

    print_sample_sentences(mapped)
    save_processed(mapped)


if __name__ == "__main__":
    main()
