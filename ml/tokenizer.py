"""Canonical tokenizer + encoding logic.

This is intentionally the *only* place text preprocessing is defined on the
Python side. `emotion_detector.dart` must replicate this exact logic
(lowercase -> extract `[a-z0-9']+` runs -> map through vocab -> pad/truncate
to MAX_LEN with trailing zeros) so that a piece of text tokenizes identically
on both sides. Drifting the two implementations apart is the single easiest
way to silently degrade the on-device model versus what was evaluated here.

PAD index is always 0, UNK ("out of vocabulary") index is always 1. Padding
and truncation are both "post" (i.e. pad by appending zeros at the end;
truncate by dropping tokens off the end) -- again, chosen because it's the
simplest possible rule to reproduce exactly in Dart.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

PAD_TOKEN = "<pad>"
UNK_TOKEN = "<unk>"
PAD_INDEX = 0
UNK_INDEX = 1

MAX_LEN = 64

_TOKEN_RE = re.compile(r"[a-z0-9']+")


def tokenize(text: str) -> list[str]:
    """Lowercase, then extract runs of [a-z0-9']. No stemming/stopwords."""
    return _TOKEN_RE.findall(text.lower())


class Vocab:
    def __init__(self, token_to_index: dict[str, int], max_len: int = MAX_LEN):
        self.token_to_index = token_to_index
        self.max_len = max_len

    @property
    def size(self) -> int:
        return len(self.token_to_index) + 2  # + PAD + UNK

    def encode(self, text: str) -> list[int]:
        tokens = tokenize(text)[: self.max_len]
        ids = [self.token_to_index.get(t, UNK_INDEX) for t in tokens]
        ids += [PAD_INDEX] * (self.max_len - len(ids))
        return ids

    def to_json(self) -> dict:
        return {
            "pad_token": PAD_TOKEN,
            "unk_token": UNK_TOKEN,
            "pad_index": PAD_INDEX,
            "unk_index": UNK_INDEX,
            "max_len": self.max_len,
            "vocab_size": self.size,
            "token_to_index": self.token_to_index,
        }

    def save(self, path: Path) -> None:
        path.write_text(json.dumps(self.to_json(), ensure_ascii=False, indent=2), encoding="utf-8")

    @classmethod
    def load(cls, path: Path) -> "Vocab":
        data = json.loads(path.read_text(encoding="utf-8"))
        return cls(token_to_index=data["token_to_index"], max_len=data["max_len"])

    @classmethod
    def build(cls, texts: list[str], vocab_size: int, min_freq: int = 2, max_len: int = MAX_LEN) -> "Vocab":
        from collections import Counter

        counts = Counter()
        for text in texts:
            counts.update(tokenize(text))

        eligible = [(tok, c) for tok, c in counts.items() if c >= min_freq]
        eligible.sort(key=lambda kv: (-kv[1], kv[0]))
        # Reserve indices 0 (PAD) and 1 (UNK); real tokens start at 2.
        kept = eligible[: max(0, vocab_size - 2)]
        token_to_index = {tok: i + 2 for i, (tok, _c) in enumerate(kept)}
        return cls(token_to_index=token_to_index, max_len=max_len)
