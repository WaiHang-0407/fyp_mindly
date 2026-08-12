"""Single source of truth for GoEmotions (28 labels) -> Mindly (7 labels) mapping.

Every one of GoEmotions' 27 emotion labels + "neutral" is assigned to exactly
one Mindly class below. Nothing is silently dropped at the mapping-table
level (rows can still be dropped later during multi-label resolution -- see
prepare_dataset.py -- but that is a per-example decision, not a per-label
one).

Rationale for the non-obvious placements (see plan doc / README.md for the
full discussion):
  - disgust -> angry: no separate "disgust" class in Mindly's taxonomy;
    closest in valence/arousal to anger.
  - annoyance, disapproval, confusion -> stressed: GoEmotions has no direct
    "stress" analogue. Irritation-under-pressure / overwhelm reads closer to
    "stressed" than to full-blown "angry". This is the weakest-grounded
    mapping and the one most worth scrutinizing against real data.
  - relief, approval -> calm: GoEmotions has no direct "calm" analogue
    either; these are the closest low-arousal positive labels available.
  - surprise, curiosity, realization -> neutral: ambiguous valence, treated
    as low-affect/cognitive rather than forced into a felt-emotion bucket.

MINDLY_LABELS order is the canonical class index order used everywhere
downstream (model output layer, labels.json shipped to Flutter, confusion
matrix axes). Do not reorder without retraining and re-exporting.
"""

MINDLY_LABELS = [
    "angry",
    "anxious",
    "calm",
    "happy",
    "neutral",
    "sad",
    "stressed",
]

# All 28 GoEmotions labels (27 emotions + neutral), each mapped to exactly
# one Mindly class.
GOEMOTIONS_TO_MINDLY = {
    # angry
    "anger": "angry",
    "disgust": "angry",
    # anxious
    "fear": "anxious",
    "nervousness": "anxious",
    # stressed
    "annoyance": "stressed",
    "disapproval": "stressed",
    "confusion": "stressed",
    # calm
    "relief": "calm",
    "approval": "calm",
    # happy
    "admiration": "happy",
    "amusement": "happy",
    "caring": "happy",
    "desire": "happy",
    "excitement": "happy",
    "gratitude": "happy",
    "joy": "happy",
    "love": "happy",
    "optimism": "happy",
    "pride": "happy",
    # sad
    "disappointment": "sad",
    "embarrassment": "sad",
    "grief": "sad",
    "remorse": "sad",
    "sadness": "sad",
    # neutral
    "neutral": "neutral",
    "curiosity": "neutral",
    "realization": "neutral",
    "surprise": "neutral",
}


def _validate() -> None:
    """Sanity check the mapping table is complete and internally consistent."""
    from collections import Counter

    if set(GOEMOTIONS_TO_MINDLY.values()) != set(MINDLY_LABELS):
        raise ValueError(
            "GOEMOTIONS_TO_MINDLY targets do not exactly match MINDLY_LABELS: "
            f"targets={sorted(set(GOEMOTIONS_TO_MINDLY.values()))} "
            f"labels={sorted(MINDLY_LABELS)}"
        )

    counts = Counter(GOEMOTIONS_TO_MINDLY.values())
    for label in MINDLY_LABELS:
        if counts[label] == 0:
            raise ValueError(f"Mindly label '{label}' has no source GoEmotions labels mapped to it")


_validate()


if __name__ == "__main__":
    from collections import defaultdict

    by_target = defaultdict(list)
    for src, tgt in GOEMOTIONS_TO_MINDLY.items():
        by_target[tgt].append(src)

    print(f"{len(GOEMOTIONS_TO_MINDLY)} GoEmotions labels -> {len(MINDLY_LABELS)} Mindly labels\n")
    for label in MINDLY_LABELS:
        sources = ", ".join(sorted(by_target[label]))
        print(f"  {label:10s} <- {sources}")
