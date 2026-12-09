from __future__ import annotations

import asyncio
from contextlib import asynccontextmanager
from typing import Any

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
import torch

from app.engine import smaug

from datetime import datetime




@asynccontextmanager
async def lifespan(app: FastAPI):
    # Download/load once before the API starts accepting traffic.
    await asyncio.to_thread(smaug.load_model)
    yield


app = FastAPI(
    title="Smaug Local AI Text Detector",
    description=(
        "Local Windows/CUDA API for abacusai/Smaug-AI-Text-Detector-E4B. "
        "The model labels text as human, AI-assisted or AI-generated."
    ),
    version="1.0.0",
    lifespan=lifespan,
)


class AnalysisRequest(BaseModel):
    text: str = Field(min_length=1, max_length=2_000_000)


@app.get("/", tags=["Status"])
async def root() -> dict[str, str]:
    return {"name": "Smaug Local AI Text Detector", "docs": "/docs", "health": "/health"}


@app.get("/health", tags=["Status"])
async def health() -> dict[str, Any]:
    return {
        "status": "ready" if smaug.is_loaded() else "not_ready",
        "model": smaug.MODEL_ID,
        "loaded": smaug.is_loaded(),
        "device": "cuda" if torch.cuda.is_available() else "cpu_unavailable",
        "gpu": torch.cuda.get_device_name(0) if torch.cuda.is_available() else None,
        "load_error": smaug.load_error(),
    }


@app.post("/api/analyze", tags=["Analysis"])
async def analyze(request: AnalysisRequest) -> dict[str, Any]:
    text = request.text.strip()
    if not text:
        raise HTTPException(status_code=422, detail="Text cannot be blank")
    if not smaug.is_loaded():
        raise HTTPException(status_code=503, detail={"message": "Model is not loaded", "load_error": smaug.load_error()})

    try:
        result = await asyncio.to_thread(smaug.analyse_text, text)
        now = datetime.now()
        print(now.strftime("%H:%M:%S"))
        return {
            "success": True,
            "model": smaug.MODEL_ID,
            **result,
        }
    except torch.cuda.OutOfMemoryError as exc:
        if torch.cuda.is_available():
            torch.cuda.empty_cache()
        raise HTTPException(
            status_code=503,
            detail="GPU ran out of memory; close other GPU applications or retry with a shorter input.",
        ) from exc
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Analysis failed: {type(exc).__name__}: {exc}") from exc

