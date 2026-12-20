"""A realistic toilet flush: lever, rushing bowl water with swirl, siphon gulp, tank refill."""
import sys, wave
import numpy as np
from scipy.signal import butter, sosfilt, lfilter

SR = 22050
rng = np.random.default_rng(11)
DUR = 3.8
n = int(SR * DUR)
t = np.arange(n) / SR


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], btype='band', fs=SR, output='sos'), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, btype='low', fs=SR, output='sos'), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, btype='high', fs=SR, output='sos'), x)


def seg(a, b, att, rel):
    """Envelope that is 1 between a and b with smooth attack/release."""
    e = np.clip((t - a) / att, 0, 1) * np.clip((b - t) / rel, 0, 1)
    return e ** 1.5


def smooth_noise(rate, depth):
    """Slow random wobble around 1 (for the swirling vortex)."""
    k = int(SR / rate)
    pts = rng.standard_normal(n // k + 3)
    w = np.interp(np.arange(n) / k, np.arange(len(pts)), pts)
    return 1 + depth * w


def resonator(x, f_track, q):
    """Time-varying 2-pole resonance (the bowl's 'whoosh' pitch)."""
    y = np.zeros_like(x)
    y1 = y2 = 0.0
    for i in range(len(x)):
        w = 2 * np.pi * f_track[i] / SR
        r = np.exp(-w / (2 * q))
        a1, a2 = -2 * r * np.cos(w), r * r
        yi = (1 - r) * x[i] - a1 * y1 - a2 * y2
        y[i] = yi
        y2, y1 = y1, yi
    return y


def bubbles(a, b, rate, f_lo, f_hi, amp, tau=(0.006, 0.02), rise=(2.0, 6.0)):
    """Poisson bubble pops: damped sines whose pitch rises (Minnaert bubbles)."""
    out = np.zeros(n)
    k = int((b - a) * rate)
    for start in np.sort(rng.uniform(a, b, k)):
        s = int(start * SR)
        ta = rng.uniform(*tau)
        m = min(int(ta * 6 * SR), n - s)
        if m <= 0:
            continue
        tt = np.arange(m) / SR
        f0 = np.exp(rng.uniform(np.log(f_lo), np.log(f_hi)))
        f = f0 * (1 + rng.uniform(*rise) * tt / ta * 0.1)
        out[s:s + m] += rng.uniform(0.4, 1) * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / ta)
    return amp * out


white = rng.standard_normal(n)
brown = lfilter([1], [1, -0.985], white)
brown /= np.max(np.abs(brown))

# 1) Lever: plastic clack, then the flapper lifting with a hollow thunk.
lever = np.zeros(n)
m = int(0.05 * SR)
tt = np.arange(m) / SR
lever[:m] += hp(rng.standard_normal(m), 1500) * np.exp(-tt / 0.004) * 0.9
lever[:m] += np.sin(2 * np.pi * 260 * tt) * np.exp(-tt / 0.012) * 0.5
s = int(0.09 * SR)
m = int(0.12 * SR)
tt = np.arange(m) / SR
lever[s:s + m] += np.sin(2 * np.pi * (110 - 200 * tt) * tt) * np.exp(-tt / 0.03) * 0.9

# 2) The rush: tank water dumping into the bowl. Broadband, low-heavy, with a
#    swirling vortex (wobbling level + a resonance that sinks as the bowl drains).
rush_env = seg(0.12, 2.25, 0.18, 0.55)
swirl = smooth_noise(7, 0.28) * (1 + 0.18 * np.sin(2 * np.pi * 5.3 * t + 2 * np.sin(2 * np.pi * 0.7 * t)))
body = bp(brown, 90, 1800) * 1.4 + bp(white, 400, 4200) * 0.35
pitch = 950 * np.exp(-1.1 * np.clip(t - 0.2, 0, None)) + 260
whoosh = resonator(bp(white, 150, 3000), pitch, 3.0) * 2.2
rush = (body + whoosh) * rush_env * swirl
rush += bubbles(0.25, 2.1, 30, 350, 1400, 0.22) * rush_env

# 3) Siphon gulp: the bowl empties all at once. Choppy low gurgles and sputter.
gulp_env = seg(1.75, 2.6, 0.12, 0.25)
chop = (smooth_noise(22, 0.9) > 1.0).astype(float)
chop = lp(chop, 40, 1)
gulp = bp(brown, 70, 700) * 1.6 * (0.35 + chop) * gulp_env
gulp += bubbles(1.75, 2.55, 34, 140, 520, 0.9, tau=(0.012, 0.035), rise=(3, 9)) * gulp_env
# one last big "glug" as air breaks the siphon
s = int(2.42 * SR)
m = int(0.16 * SR)
tt = np.arange(m) / SR
gulp[s:s + m] += np.sin(2 * np.pi * np.cumsum(120 + 900 * tt) / SR) * np.exp(-tt / 0.05) * 0.8

# 4) Refill: the tank's fill valve hissing and the bowl trickling back up.
fill_env = seg(2.25, DUR, 0.35, 1.0)
hiss = bp(white, 1800, 6500) * 0.22 * smooth_noise(3, 0.12)
trickle = bp(white, 500, 2200) * 0.12 * smooth_noise(14, 0.6).clip(0)
fill = (hiss + trickle) * fill_env + bubbles(2.4, DUR - 0.4, 14, 900, 2600, 0.08) * fill_env

mix = lever * 0.8 + rush * 0.9 + gulp * 1.0 + fill
mix = lp(hp(mix, 45), 8500)
mix /= np.max(np.abs(mix))
mix = np.tanh(mix * 1.6) / np.tanh(1.6)  # soft limit
fade = np.clip((DUR - t) / 0.3, 0, 1)
mix *= fade * 0.9

out = sys.argv[1] if len(sys.argv) > 1 else '/tmp/flush.wav'
with wave.open(out, 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype('<i2').tobytes())
print('wrote', out, f'{DUR}s')
