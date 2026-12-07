"""Edmund's boss voice (assets/audio/voice/edmund/{turn,nopain,pain,phase2,phase3,death}.wav): the take pitched down
(its length kept), a sub-octave under it, a detuned double, growl and saturation, a stone room. `light` for his dying
words: nearly himself again. numpy only. Feed it lines tidied by tidy_takes.gd (@-22.3).
usage: python tools/sfx/monster_voice.py in.wav out.wav [light]"""
import sys, wave
import numpy as np

SR = 44100


def load(p):
    w = wave.open(p)
    x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768.0
    if w.getnchannels() == 2:
        x = x.reshape(-1, 2).mean(1)
    return x


def save(p, x):
    w = wave.open(p, "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
    w.close()


def resample(x, factor):
    """Length x factor (linear interpolation)."""
    n = int(len(x) * factor)
    return np.interp(np.arange(n) / factor, np.arange(len(x)), x)


def wsola(x, rate, n=1764, hop=441, search=220):
    """Time-scale by 1/rate (rate < 1 longer), pitch kept: WSOLA, Hann frames."""
    win = np.hanning(n)
    out_len = int(len(x) / rate) + n
    y = np.zeros(out_len)
    norm = np.zeros(out_len)
    prev = None
    pos_out = 0
    k = 0
    while True:
        centre = int(k * hop * rate)
        if centre + n + search >= len(x):
            break
        best = centre
        if prev is not None:
            lo = max(0, centre - search)
            hi = min(len(x) - n, centre + search)
            seg = x[lo:hi + n]
            if len(seg) >= n:
                c = np.correlate(seg, prev, mode="valid")
                best = lo + int(np.argmax(c))
        frame = x[best:best + n]
        y[pos_out:pos_out + n] += frame * win
        norm[pos_out:pos_out + n] += win
        prev = x[best + hop:best + hop + n] if best + hop + n <= len(x) else frame
        pos_out += hop
        k += 1
    norm[norm < 1e-3] = 1.0
    return (y / norm)[:int(len(x) / rate)]


def pitch(x, p):
    """Pitch x p, the length kept."""
    slow = resample(x, 1.0 / p)          # longer, lower
    y = wsola(slow, 1.0 / p)[:len(x)]    # back to its length
    return np.pad(y, (0, len(x) - len(y)))


def lowpass(x, hz):
    a = np.exp(-2 * np.pi * hz / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def reverb(x, t60=1.6, wet=0.3, seed=7):
    rng = np.random.default_rng(seed)
    n = int(SR * t60)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-6.9 * t / t60)
    ir[: int(SR * 0.012)] = 0
    for d, g in [(0.017, 0.5), (0.031, 0.35), (0.047, 0.28)]:   # a few early reflections off the stone
        ir[int(SR * d)] += g * 20
    ir = lowpass(ir, 3500)
    ir /= np.sqrt(np.sum(ir ** 2))
    L = len(x) + n
    nfft = 1 << (L - 1).bit_length()
    w = np.fft.irfft(np.fft.rfft(x, nfft) * np.fft.rfft(ir, nfft), nfft)[:L]
    dry = np.concatenate([x, np.zeros(n)])
    return dry * (1 - wet * 0.5) + w * wet


def finish(y, rms_db=-22.3):
    # trim the tail where the room has died away
    env = np.abs(y)
    last = np.max(np.nonzero(env > 10 ** (-60 / 20))[0]) if np.any(env > 1e-3) else len(y)
    y = y[: last + int(SR * 0.05)]
    fade = int(SR * 0.08)
    y[-fade:] *= np.linspace(1, 0, fade)
    rms = np.sqrt(np.mean(y ** 2))
    y *= 10 ** (rms_db / 20) / max(rms, 1e-9)
    return np.tanh(y * 1.12) / np.tanh(1.12) * 0.891 if np.max(np.abs(y)) > 0.891 else y


def monster(x):
    t = np.arange(len(x)) / SR
    main = pitch(x, 0.79)
    sub = lowpass(pitch(x, 0.56), 900) * 0.45
    double = np.concatenate([np.zeros(int(SR * 0.021)), pitch(x, 0.75)])[: len(x)] * 0.4
    growl = main * (1.0 + 0.35 * np.sin(2 * np.pi * 31 * t))            # a rattle in the throat
    mix = 0.55 * main + 0.45 * growl + sub + double
    mix = np.tanh(mix * 3.0) / 3.0 * 1.4 + mix * 0.3                     # saturated
    return reverb(mix, 1.7, 0.32)


def light(x):
    main = pitch(x, 0.93)
    return reverb(0.8 * main + 0.2 * lowpass(pitch(x, 0.7), 800), 2.0, 0.38)


if __name__ == "__main__":
    x = load(sys.argv[1])
    y = light(x) if len(sys.argv) > 3 and sys.argv[3] == "light" else monster(x)
    save(sys.argv[2], finish(y))
    print("%s: %.2f s -> %.2f s" % (sys.argv[2], len(x) / SR, len(finish(y.copy())) / SR))
