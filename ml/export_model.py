"""Convert the trained model to TFLite and verify it is actually usable from
Flutter via `tflite_flutter` -- per the project requirement, we do not just
emit a .tflite file and assume it works.

=== Conversion-path note (found during this script's development) ===
TensorFlow 2.16 bundles Keras 3 by default. Two "obvious" conversion paths
both fail on this model with an internal error (NOT a Select-TF-Ops issue --
identical failure with or without SELECT_TF_OPS allowed):
    tf.lite.TFLiteConverter.from_keras_model(model)                    # fails: 'NoneType' object is not callable
    TFLiteConverter.from_concrete_functions([tf.function(model)...])   # fails: AssignVariableOp int64/resource mismatch
This is a known Keras-3/TFLiteConverter interoperability issue (Keras 3's
resource-variable tracing for RNN layers doesn't match what the graph-based
TFLite converter expects when driven through those two APIs). The working
path -- used below -- is to first call Keras 3's own `model.export()` to
produce a proper inference-only SavedModel, then convert *that* via
`TFLiteConverter.from_saved_model()`. This is a standard TensorFlow API
sequence (not a third-party workaround), so it doesn't conflict with the
"don't add random packages" constraint.

This script:
  1. Exports the Keras model to a temporary SavedModel, then converts to
     TFLite via `from_saved_model` with `target_spec.supported_ops`
     restricted to `[TFLITE_BUILTINS]` ONLY (no SELECT_TF_OPS permitted).
     If this succeeds, we have a hard guarantee the model runs on stock
     `tflite_flutter` with no Flex delegate. If it FAILS, that failure is
     the actual answer to "does this need Select TF Ops" -- reported
     honestly, not worked around by silently allowing Flex ops.
  2. (Only attempted if (1) fails) retries with BUILTINS + SELECT_TF_OPS,
     purely so the failure is reported with the specific offending op(s)
     rather than a bare stack trace.
  3. Inspects the resulting model's input/output tensor shape + dtype via
     `tf.lite.Interpreter` -- not assumed from the Keras model, read back
     from the actual converted artifact.
  4. Runs the TFLite interpreter over the journal eval set and compares its
     predictions to the original Keras model's predictions on the same
     inputs, to catch conversion-time numerical drift (e.g. a botched
     quantization) rather than just checking that conversion didn't throw.
  5. Also produces a float16-quantized variant (smaller on-disk size) and
     repeats steps 3-4 for it, so we can make an informed size-vs-fidelity
     choice for what ships in assets/ml/.

Run: python export_model.py
"""

from __future__ import annotations

import json
import shutil
from pathlib import Path

import numpy as np
import pandas as pd
import tensorflow as tf

from tokenizer import MAX_LEN, Vocab

ML_DIR = Path(__file__).parent
ARTIFACTS_DIR = ML_DIR / "artifacts"
REPORTS_DIR = ARTIFACTS_DIR / "reports"
EVAL_SET_PATH = ML_DIR / "eval_set" / "journal_examples.csv"
SAVED_MODEL_DIR = ARTIFACTS_DIR / "_saved_model_tmp"  # intermediate only, not a shipped artifact

BATCH_SIZE = 1  # emotion_detector.dart calls the interpreter one journal entry at a time


def export_saved_model(model: tf.keras.Model) -> Path:
    """Keras 3's own export path -- see module docstring for why this is
    the conversion route that actually works, unlike from_keras_model /
    from_concrete_functions."""
    if SAVED_MODEL_DIR.exists():
        shutil.rmtree(SAVED_MODEL_DIR)
    model.export(str(SAVED_MODEL_DIR))
    return SAVED_MODEL_DIR


def try_convert(saved_model_dir: Path, allow_select_ops: bool, quantize_fp16: bool) -> tuple[bytes | None, str | None]:
    """Attempt a TFLite conversion. Returns (tflite_bytes, error_message) --
    exactly one of the two is non-None."""
    converter = tf.lite.TFLiteConverter.from_saved_model(str(saved_model_dir))

    if allow_select_ops:
        converter.target_spec.supported_ops = [
            tf.lite.OpsSet.TFLITE_BUILTINS,
            tf.lite.OpsSet.SELECT_TF_OPS,
        ]
    else:
        converter.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS]

    if quantize_fp16:
        converter.optimizations = [tf.lite.Optimize.DEFAULT]
        converter.target_spec.supported_types = [tf.float16]

    try:
        tflite_model = converter.convert()
        return tflite_model, None
    except Exception as e:  # noqa: BLE001 -- we want to report *any* conversion failure, not swallow it
        return None, str(e)


def inspect_tensors(tflite_bytes: bytes) -> dict:
    interpreter = tf.lite.Interpreter(model_content=tflite_bytes)
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()
    output_details = interpreter.get_output_details()

    def describe(details_list):
        return [
            {
                "name": d["name"],
                "shape": d["shape"].tolist(),
                "dtype": str(np.dtype(d["dtype"])),
            }
            for d in details_list
        ]

    return {"inputs": describe(input_details), "outputs": describe(output_details)}


def run_tflite_predictions(tflite_bytes: bytes, X: np.ndarray) -> np.ndarray:
    interpreter = tf.lite.Interpreter(model_content=tflite_bytes)
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()[0]
    output_details = interpreter.get_output_details()[0]

    preds = []
    for i in range(len(X)):
        interpreter.set_tensor(input_details["index"], X[i : i + 1].astype(input_details["dtype"]))
        interpreter.invoke()
        out = interpreter.get_tensor(output_details["index"])
        preds.append(out[0])
    return np.array(preds)


def report_conversion(name: str, saved_model_dir: Path, quantize_fp16: bool) -> dict:
    print(f"\n{'=' * 70}\n{name}\n{'=' * 70}")

    tflite_bytes, error = try_convert(saved_model_dir, allow_select_ops=False, quantize_fp16=quantize_fp16)

    if tflite_bytes is None:
        print("BUILTINS-ONLY conversion FAILED:")
        print(error)
        print("\nRetrying with SELECT_TF_OPS allowed, purely to identify the offending op(s)...")
        tflite_bytes_flex, error_flex = try_convert(saved_model_dir, allow_select_ops=True, quantize_fp16=quantize_fp16)
        if tflite_bytes_flex is None:
            print("Even the Select-TF-Ops conversion failed:")
            print(error_flex)
            return {
                "name": name,
                "builtins_only_ok": False,
                "builtins_only_error": error,
                "select_ops_fallback_ok": False,
                "select_ops_fallback_error": error_flex,
            }
        else:
            print("Conversion succeeded WITH Select TF Ops -- this model REQUIRES the Flex delegate.")
            print("Per the project requirement, we do not silently ship a model that needs Select TF Ops.")
            return {
                "name": name,
                "builtins_only_ok": False,
                "builtins_only_error": error,
                "select_ops_fallback_ok": True,
                "requires_select_tf_ops": True,
            }

    print("BUILTINS-ONLY conversion SUCCEEDED -- no Select TF Ops / Flex delegate required.")
    tensors = inspect_tensors(tflite_bytes)
    print(f"Input tensors:  {tensors['inputs']}")
    print(f"Output tensors: {tensors['outputs']}")

    size_bytes = len(tflite_bytes)
    print(f"Model size: {size_bytes / 1024:.1f} KB ({size_bytes / (1024 * 1024):.2f} MB)")

    return {
        "name": name,
        "builtins_only_ok": True,
        "requires_select_tf_ops": False,
        "tensors": tensors,
        "size_bytes": size_bytes,
        "_tflite_bytes": tflite_bytes,
    }


def check_prediction_parity(keras_model: tf.keras.Model, tflite_bytes: bytes, vocab: Vocab, eval_df: pd.DataFrame) -> dict:
    X = np.array([vocab.encode(t) for t in eval_df["text"].astype(str)], dtype=np.int32)

    keras_probs = keras_model.predict(X, verbose=0)
    keras_preds = np.argmax(keras_probs, axis=1)

    tflite_probs = run_tflite_predictions(tflite_bytes, X)
    tflite_preds = np.argmax(tflite_probs, axis=1)

    agreement = float(np.mean(keras_preds == tflite_preds))
    max_prob_diff = float(np.max(np.abs(keras_probs - tflite_probs)))

    print(f"Keras vs TFLite argmax agreement on journal eval set: {agreement:.4f} ({int(agreement * len(X))}/{len(X)})")
    print(f"Max absolute probability difference: {max_prob_diff:.6f}")

    return {"argmax_agreement": agreement, "max_prob_diff": max_prob_diff, "n": len(X)}


def main() -> None:
    model = tf.keras.models.load_model(ARTIFACTS_DIR / "model.keras")
    vocab = Vocab.load(ARTIFACTS_DIR / "vocab.json")
    eval_df = pd.read_csv(EVAL_SET_PATH)

    print("Exporting Keras model to an intermediate SavedModel (see module docstring for why)...")
    saved_model_dir = export_saved_model(model)

    report: dict = {}

    try:
        fp32_result = report_conversion("Float32 TFLite conversion", saved_model_dir, quantize_fp16=False)
        report["fp32"] = {k: v for k, v in fp32_result.items() if k != "_tflite_bytes"}
        if fp32_result.get("builtins_only_ok"):
            fp32_bytes = fp32_result["_tflite_bytes"]
            parity = check_prediction_parity(model, fp32_bytes, vocab, eval_df)
            report["fp32"]["parity_vs_keras"] = parity
            (ARTIFACTS_DIR / "model_fp32.tflite").write_bytes(fp32_bytes)
            print(f"Saved -> {ARTIFACTS_DIR / 'model_fp32.tflite'}")

        fp16_result = report_conversion("Float16-quantized TFLite conversion", saved_model_dir, quantize_fp16=True)
        report["fp16"] = {k: v for k, v in fp16_result.items() if k != "_tflite_bytes"}
        if fp16_result.get("builtins_only_ok"):
            fp16_bytes = fp16_result["_tflite_bytes"]
            parity = check_prediction_parity(model, fp16_bytes, vocab, eval_df)
            report["fp16"]["parity_vs_keras"] = parity
            (ARTIFACTS_DIR / "model_fp16.tflite").write_bytes(fp16_bytes)
            print(f"Saved -> {ARTIFACTS_DIR / 'model_fp16.tflite'}")
    finally:
        if saved_model_dir.exists():
            shutil.rmtree(saved_model_dir)

    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    report_path = REPORTS_DIR / "export_report.json"
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"\nSaved export report -> {report_path}")

    print(f"\n{'=' * 70}\nSummary\n{'=' * 70}")
    print(f"fp32 builtins-only compatible: {report['fp32'].get('builtins_only_ok')}")
    print(f"fp16 builtins-only compatible: {report['fp16'].get('builtins_only_ok')}")


if __name__ == "__main__":
    main()
