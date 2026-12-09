from __future__ import annotations

import os
import threading
from pathlib import Path
from typing import Any

import torch
from transformers import AutoModel, AutoTokenizer

MODEL_ID = os.getenv("MODEL_ID", "abacusai/Smaug-AI-Text-Detector-E4B")
MODEL_DIR = Path(os.getenv("MODEL_DIR", "./models")).resolve()

_model: Any | None = None
_tokenizer: Any | None = None
_load_lock = threading.Lock()
_inference_lock = threading.Lock()
_load_error: str | None = None


def is_loaded() -> bool:
    return _model is not None and _tokenizer is not None


def load_error() -> str | None:
    return _load_error


def load_model() -> None:
    """Download (on first run) and load Smaug onto the local CUDA GPU."""
    global _model, _tokenizer, _load_error

    if is_loaded():
        return

    with _load_lock:
        if is_loaded():
            return

        try:
            if not torch.cuda.is_available():
                raise RuntimeError(
                    "CUDA is not available. Install the NVIDIA driver and the CUDA-enabled "
                    "PyTorch build using scripts\\install.ps1."
                )

            MODEL_DIR.mkdir(parents=True, exist_ok=True)
            print(f"Loading {MODEL_ID}; Hugging Face cache: {MODEL_DIR}", flush=True)
            print(f"GPU: {torch.cuda.get_device_name(0)}", flush=True)

            # RTX 4090 supports BF16. FP16 is retained as a fallback for other GPUs.
            dtype = torch.bfloat16 if torch.cuda.is_bf16_supported() else torch.float16
            tokenizer = AutoTokenizer.from_pretrained(
                MODEL_ID,
                trust_remote_code=True,
                cache_dir=str(MODEL_DIR),
            )
            model = AutoModel.from_pretrained(
                MODEL_ID,
                trust_remote_code=True,
                cache_dir=str(MODEL_DIR),
                torch_dtype=dtype,
                low_cpu_mem_usage=True,
            )
            model = model.to("cuda").eval()

            _tokenizer = tokenizer
            _model = model
            _load_error = None
            print(f"Smaug loaded successfully using {dtype}.", flush=True)
        except Exception as exc:
            _load_error = f"{type(exc).__name__}: {exc}"
            raise


def analyse_text(text: str) -> dict[str, Any]:
    if not is_loaded():
        raise RuntimeError("Smaug model is not loaded")

    # The model implementation performs its own 12,000-token windowing,
    # calibration, sentence voting and document-level aggregation.
    with _inference_lock, torch.inference_mode():
        result = _model.analyze(text, _tokenizer)

    required = {"verdict", "share", "short", "text_scored", "segments"}
    missing = required.difference(result.keys())
    if missing:
        raise RuntimeError(f"Unexpected model output; missing keys: {sorted(missing)}")

    return {
        "verdict": result["verdict"],
        "share": result["share"],
        "short": bool(result["short"]),
        "text_scored": result["text_scored"],
        "segments": result["segments"],
    }
