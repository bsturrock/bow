"""Game sound effects from ElevenLabs Sound Effects, ready for Sfx (scripts/sfx.gd).

For each cue below it asks for a few takes, trims the silence off both ends, fades the tail, peak-
normalises to -1 dBFS and writes them as WAV (or the MP3 as it came, if raw PCM isn't offered) to
assets/audio/sfx/<folder>/<name>_NN. Takes that already exist are skipped, so a re-run only fills gaps.

The API key comes from ELEVENLABS_API_KEY in the environment or, on Windows, the user environment
(`setx ELEVENLABS_API_KEY ...` in your own terminal), so it never goes through a chat or the repo.

  python tools/sfx/elevenlabs_sfx.py [cue ...]      (no cues: all of them)
"""
from __future__ import annotations

import json
import os
import sys
import urllib.error
import urllib.request
import wave

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
API = "https://api.elevenlabs.io/v1/sound-generation"
MODEL = "eleven_text_to_sound_v3"   # what the first batch used (assets/audio/CREDITS.md)
RATE = 44100

# cue: (folder/name, prompt, seconds, takes)
CUES = {
    "ignite": ("perks/ignite", "a body catching fire: a quick whoomp of flame igniting, then a short crackle, "
               "no voice, close and dry", 1.2, 3),
    "freeze": ("perks/freeze", "ice freezing fast over a body: sharp crackling frost spreading, a glassy creak "
               "as it locks solid, short", 1.2, 3),
    "shatter": ("perks/shatter", "a frozen body shattering: a hard glassy ice crunch breaking into pieces, "
                "tinkling shards falling, short", 1.2, 3),
    "zap": ("perks/zap", "an electric arc jumping between bodies: a sharp crackling lightning zap with a "
            "short buzz, no thunder", 0.7, 3),
}


def api_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    if not key and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
                key = winreg.QueryValueEx(k, "ELEVENLABS_API_KEY")[0]
        except OSError:
            pass
    if not key:
        sys.exit("No ELEVENLABS_API_KEY: run `setx ELEVENLABS_API_KEY <key>` in your own terminal first.")
    return key


def request(key: str, text: str, seconds: float, fmt: str, model: str | None) -> bytes:
    body = {"text": text, "duration_seconds": seconds, "prompt_influence": 0.5}
    if model:
        body["model_id"] = model
    req = urllib.request.Request(f"{API}?output_format={fmt}", data=json.dumps(body).encode(),
                                 headers={"xi-api-key": key, "Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def generate(key: str, text: str, seconds: float) -> tuple[bytes, str]:
    """Raw 16-bit PCM if the account offers it, else MP3; the first batch's model, else the default."""
    last = None
    for fmt in ("pcm_44100", "mp3_44100_128"):
        for model in (MODEL, None):
            try:
                return request(key, text, seconds, fmt, model), fmt
            except urllib.error.HTTPError as e:
                last = f"{fmt} / {model}: HTTP {e.code} {e.read()[:300]!r}"
                if e.code in (401, 429):
                    sys.exit(last)
    sys.exit(f"every request failed; last: {last}")


def tidy(pcm: bytes) -> np.ndarray:
    """Trim the silence (40 dB under the peak) off both ends, fade the tail, peak at -1 dBFS."""
    x = np.frombuffer(pcm, dtype="<i2").astype(np.float32) / 32768.0
    peak = float(np.max(np.abs(x))) if x.size else 0.0
    if peak <= 0.0:
        return x
    loud = np.nonzero(np.abs(x) > peak * 0.01)[0]
    a = max(0, int(loud[0]) - int(0.01 * RATE))
    b = min(x.size, int(loud[-1]) + int(0.05 * RATE))
    x = x[a:b]
    fade = min(x.size, int(0.04 * RATE))
    x[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return x * (0.891 / peak)


def write_wav(path: str, x: np.ndarray) -> None:
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2").tobytes())


def main() -> None:
    names = sys.argv[1:] or list(CUES)
    key = api_key()
    for cue in names:
        stem, text, seconds, takes = CUES[cue]
        folder = os.path.join(OUT, os.path.dirname(stem))
        os.makedirs(folder, exist_ok=True)
        for n in range(1, takes + 1):
            base = os.path.join(OUT, f"{stem}_{n:02d}")
            if os.path.exists(base + ".wav") or os.path.exists(base + ".mp3"):
                print(f"{cue} {n}: there already")
                continue
            data, fmt = generate(key, text, seconds)
            if fmt.startswith("pcm"):
                x = tidy(data)
                write_wav(base + ".wav", x)
                print(f"{cue} {n}: {base}.wav, {x.size / RATE:.2f} s")
            else:
                with open(base + ".mp3", "wb") as f:
                    f.write(data)
                print(f"{cue} {n}: {base}.mp3 (as it came: no PCM on this plan)")


if __name__ == "__main__":
    main()
