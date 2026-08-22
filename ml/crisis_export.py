"""Export crisis_model.keras to builtin-only TFLite and stage every runtime asset.

Mirrors export_model.py's contract for the emotion model: the app must be able
to run this model with the stock `tflite_flutter` package, with no Select TF
Ops / Flex delegate and no internet.

Ships THREE files, not one. lib/services/crisis_detector.dart needs the model,
the vocabulary it was trained with, and the release-gate config -- and it
degrades to its deterministic phrase layer if ANY of them is missing. An
earlier version of this script wrote only the .tflite, so crisis_vocab.json
never reached assets/ml/, the interpreter load failed silently, and the learned
model was dead code in every build. Keep all three writes together.

Run: python crisis_export.py   (after crisis_train.py)
"""

from __future__ import annotations

import shutil
import sys
from pathlib import Path

import numpy as np
import tensorflow as tf

ML_DIR = Path(__file__).parent
ARTIFACTS_DIR = ML_DIR / "artifacts"
SAVED_MODEL_DIR = ARTIFACTS_DIR / "_crisis_saved_model_tmp"
ASSETS_DIR = ML_DIR.parent / "assets" / "ml"


def verify_flutter_compatibility(model_bytes: bytes) -> None:
    """Fail loudly if the model can't run under stock tflite_flutter."""
    interpreter = tf.lite.Interpreter(model_content=model_bytes)
    interpreter.allocate_tensors()

    input_detail = interpreter.get_input_details()[0]
    output_detail = interpreter.get_output_details()[0]
    print(f"  input : shape={input_detail['shape']} dtype={input_detail['dtype'].__name__}")
    print(f"  output: shape={output_detail['shape']} dtype={output_detail['dtype'].__name__}")

    # Select TF Ops surface as op names prefixed with "Flex". Their presence
    # would mean the app needs the (much larger) select-ops runtime, which we
    # are deliberately not shipping.
    flex_ops = [
        op for op in interpreter._get_ops_details()  # noqa: SLF001 - no public API
        if op["op_name"].startswith("Flex")
    ]
    if flex_ops:
        raise SystemExit(
            "Model requires Select TF Ops: "
            f"{sorted({op['op_name'] for op in flex_ops})}. "
            "stock tflite_flutter cannot execute this -- do not ship it."
        )
    print("  ops   : builtins only (no Flex/Select TF Ops)")


def check_prediction_parity(keras_model: tf.keras.Model, model_bytes: bytes) -> None:
    """Confirm the quantized TFLite model still agrees with Keras."""
    rng = np.random.default_rng(42)
    vocab_size = keras_model.layers[0].input_dim
    max_len = keras_model.input_shape[1]
    samples = rng.integers(0, vocab_size, size=(64, max_len), dtype=np.int32)

    keras_pred = np.argmax(keras_model.predict(samples, verbose=0), axis=1)

    interpreter = tf.lite.Interpreter(model_content=model_bytes)
    interpreter.allocate_tensors()
    in_index = interpreter.get_input_details()[0]["index"]
    out_index = interpreter.get_output_details()[0]["index"]

    tflite_pred = []
    for sample in samples:
        interpreter.set_tensor(in_index, sample[None, :])
        interpreter.invoke()
        tflite_pred.append(int(np.argmax(interpreter.get_tensor(out_index)[0])))

    agree = int((keras_pred == np.array(tflite_pred)).sum())
    print(f"  parity: {agree}/{len(samples)} argmax agreement with Keras")
    if agree != len(samples):
        print("  WARNING: fp16 quantization changed some predictions.", file=sys.stderr)


def main() -> None:
    model = tf.keras.models.load_model(ARTIFACTS_DIR / "crisis_model.keras")

    if SAVED_MODEL_DIR.exists():
        shutil.rmtree(SAVED_MODEL_DIR)
    try:
        # Keras 3 models cannot be converted via from_keras_model /
        # from_concrete_functions under TF 2.16 (see export_model.py's
        # docstring for the full diagnosis); export to SavedModel first.
        model.export(str(SAVED_MODEL_DIR))
        converter = tf.lite.TFLiteConverter.from_saved_model(str(SAVED_MODEL_DIR))
        converter.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS]
        converter.optimizations = [tf.lite.Optimize.DEFAULT]
        converter.target_spec.supported_types = [tf.float16]
        model_bytes = converter.convert()
    finally:
        shutil.rmtree(SAVED_MODEL_DIR, ignore_errors=True)

    print("Verifying Flutter/TFLite compatibility:")
    verify_flutter_compatibility(model_bytes)
    check_prediction_parity(model, model_bytes)

    ASSETS_DIR.mkdir(parents=True, exist_ok=True)
    (ASSETS_DIR / "crisis_model.tflite").write_bytes(model_bytes)
    # crisis_model_config.json is written by crisis_train.py (it is the output
    # of the release gate, not of conversion) and is intentionally not touched.
    for name in ("crisis_vocab.json", "crisis_labels.json"):
        shutil.copyfile(ARTIFACTS_DIR / name, ASSETS_DIR / name)

    print(f"\nStaged to {ASSETS_DIR}:")
    for name in ("crisis_model.tflite", "crisis_vocab.json", "crisis_labels.json"):
        print(f"  {name} ({(ASSETS_DIR / name).stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
