"""How loud every sound of the game is, on a television and on a tablet.

Renders each entry of Sfx the way the game plays it (recording, start, speed, volume, layers,
delays, the cut at the end) and measures the loudest 0.4 seconds of it in LUFS (ITU-R BS.1770;
the average for what goes on and on). `tablet` is the same through what stands in for a small
loudspeaker, which plays next to nothing below 250 Hz.

Writes both into src/shared/SoundLevels.luau, where `wanted` is set by hand.

    tools/sound/measure.sh            measure, write, and print a table
    tools/sound/measure.sh --check    only say what is out of date

Needs ffmpeg and numpy. Recordings are fetched by their public asset ID into the cache folder
(SOUND_CACHE, or build/sound) and are not to be committed.
"""

import json
import os
import re
import subprocess
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

import numpy as np

RATE = 32000
LEVELS = "src/shared/SoundLevels.luau"
CACHE = os.environ.get("SOUND_CACHE", "build/sound")
STUDIO = "/Applications/RobloxStudio.app/Contents/Resources/content/"
# SoundRules.KaijuLouder and SoundRules.Loudest.
KAIJU_LOUDER, LOUDEST = 1.25, 10
LOOP_SECONDS = 16


def key(asset):
    return asset.split("/")[-1]


def fetch(asset):
    raw, pcm = f"{CACHE}/{key(asset)}", f"{CACHE}/{key(asset)}.f32"
    if os.path.exists(pcm):
        return
    if asset.startswith("rbxasset://"):
        raw = STUDIO + asset[len("rbxasset://") :]
    elif not os.path.exists(raw):
        url = f"https://assetdelivery.roblox.com/v1/asset/?id={key(asset)}"
        with urllib.request.urlopen(url, timeout=60) as answer, open(raw, "wb") as out:
            out.write(answer.read())
    line = ["ffmpeg", "-v", "error", "-nostdin", "-y", "-t", "60", "-i", raw]
    subprocess.run(line + ["-ac", "1", "-ar", str(RATE), "-f", "f32le", pcm], check=True)


def samples(asset, known={}):
    if asset not in known:
        known[asset] = np.fromfile(f"{CACHE}/{key(asset)}.f32", dtype=np.float32)
    return known[asset]


def biquad(f, b, a):
    z = np.exp(-2j * np.pi * f / RATE)
    return (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)


def ear(f):
    """The K weighting of BS.1770, for this sample rate."""
    q, k = 0.7071752369554196, np.tan(np.pi * 1681.974450955533 / RATE)
    high = 10 ** (3.999843853973347 / 20)
    band, a0 = high**0.4996667741545416, 1 + k / q + k * k
    b = [(high + band * k / q + k * k) / a0, 2 * (k * k - high) / a0]
    b.append((high - band * k / q + k * k) / a0)
    shelf = biquad(f, b, [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0])
    q, k = 0.5003270373238773, np.tan(np.pi * 38.13547087602444 / RATE)
    a0 = 1 + k / q + k * k
    return shelf * biquad(f, [1, -2, 1], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0])


def tablet(f):
    s = 1j * np.maximum(f, 1e-3) / 250
    return (s * s / (s * s + 1.414 * s + 1)) ** 2


def loudness(x, is_loop, is_tablet):
    window = int(RATE * 0.4)
    x = np.pad(x, (0, max(0, window - len(x))))
    size = 1 << int(np.ceil(np.log2(len(x) + RATE // 4)))
    f = np.fft.rfftfreq(size, 1 / RATE)
    shape = ear(f) * tablet(f) if is_tablet else ear(f)
    y = np.fft.irfft(np.fft.rfft(x, size) * shape, size)[: len(x)].astype(np.float64)
    if is_loop:
        power = np.mean(y**2)
    else:
        sums = np.concatenate([[0], np.cumsum(y**2)])
        starts = np.arange(0, max(1, len(x) - window + 1), RATE // 20)
        power = np.max((sums[starts + window] - sums[starts]) / window)
    return -0.691 + 10 * np.log10(max(power, 1e-12))


def play(layer, which, louder, is_loop):
    clip = layer["assets"][which % len(layer["assets"])]
    if isinstance(clip, str):
        clip = {"asset": clip, "from": 0, "gain": 1}
    x = samples(clip["asset"])
    speed = (layer["speed"]["low"] + layer["speed"]["high"]) / 2
    seconds = LOOP_SECONDS if is_loop else layer.get("length", 5)
    at = clip["from"] * RATE + np.arange(int(seconds * RATE)) * speed
    around = clip.get("round")
    if is_loop and around:
        low, high = around["low"] * RATE, around["high"] * RATE
        at = np.where(at >= high, low + (at - low) % (high - low), at)
    elif is_loop:
        at = at % (len(x) - 1)
    at = at[at < len(x) - 1]
    y = np.interp(at, np.arange(len(x)), x)
    y *= min(layer["volume"] * louder * clip["gain"], LOUDEST)
    if not is_loop and len(y) >= seconds * RATE - 1:
        fade = min(RATE // 4, len(y))
        y[-fade:] *= np.linspace(1, 0, fade)
    return y


def render(sound, which, louder, is_loop):
    parts = [
        (int(layer.get("delay", 0) * RATE), play(layer, which, louder, is_loop))
        for layer in sound["layers"]
    ]
    out = np.zeros(max(at + len(y) for at, y in parts))
    for at, y in parts:
        out[at : at + len(y)] += y
    return out


def is_loop(sound):
    return all("length" not in layer for layer in sound["layers"]) and sound["gap"] == 0


def measure(name, sound, grows):
    louder = KAIJU_LOUDER if name in grows else 1
    looped = is_loop(sound)
    takes = 1 if looped else max(len(layer["assets"]) for layer in sound["layers"])
    takes = [render(sound, which, louder, looped) for which in range(takes)]
    big = [loudness(x, looped, False) for x in takes]
    small = [loudness(x, looped, True) for x in takes]
    peak = 20 * np.log10(max(np.abs(x).max() for x in takes) + 1e-9)
    return float(np.mean(big)), float(np.mean(small)), max(big) - min(big), peak


def heard(share):
    return np.interp(share, [0, 0.08, 0.3, 0.6, 1], [1, 0.82, 0.4, 0.13, 0])


def main():
    is_check = "--check" in sys.argv
    game = json.load(sys.stdin)
    sounds = game["sounds"]
    os.makedirs(CACHE, exist_ok=True)
    assets = {
        clip if isinstance(clip, str) else clip["asset"]
        for sound in sounds.values()
        for layer in sound["layers"]
        for clip in layer["assets"]
    }
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(fetch, sorted(assets)))
    text = open(LEVELS).read()
    lines = r"(\n\t%s = level\()(-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)"
    rows, stale = [], []
    for name, sound in sounds.items():
        big, small, spread, peak = measure(name, sound, game["grows"])
        found = re.search(lines % name, text)
        if not found:
            stale.append(f"{name} has no level: it measures {big:.1f}, {small:.1f}")
            continue
        was, _, wanted = (float(value) for value in found.groups()[1:])
        if abs(was - big) > 0.15:
            stale.append(f"{name} was {was}, is {big:.1f}")
        text = re.sub(lines % name, rf"\g<1>{big:.1f}, {small:.1f}, \g<4>)", text)
        rows.append((wanted, name, big, small, spread, peak + wanted - big, sound["range"]))
    for name in re.findall(r"\n\t(\w+) = level\(", text):
        if name not in sounds:
            stale.append(f"{name} is not in Sfx")
    print(f"{'':16}{'wanted':>7}{'trim':>6}{'tablet':>8}{'varies':>8}{'peak':>6}{'at 50':>7}{'at 150':>7}")
    for wanted, name, big, small, spread, peak, reach in sorted(rows, reverse=True):
        far = [
            wanted + 20 * np.log10(max(heard(d / reach), 1e-3)) if reach else wanted
            for d in (50, 150)
        ]
        print(
            f"{name:16}{wanted:7.1f}{wanted - big:+6.1f}{wanted + small - big:8.1f}"
            f"{spread:8.1f}{peak:6.1f}{far[0]:7.1f}{far[1]:7.1f}"
        )
    print("\n".join(stale))
    if is_check:
        sys.exit(1 if stale else 0)
    with open(LEVELS, "w") as out:
        out.write(text)


main()
