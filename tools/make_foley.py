"""Generate the game's original mono task Foley. Requires NumPy and SciPy."""

from pathlib import Path
import wave

import numpy as np
from scipy.signal import butter, sosfilt

RATE = 24000
DESTINATION = Path(__file__).resolve().parents[1] / "assets" / "foley"
random = np.random.default_rng(2918)


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def noise(samples, low, high):
    signal = random.standard_normal(samples)
    band = butter(2, (low, high), fs=RATE, btype="bandpass", output="sos")
    return sosfilt(band, signal)


def tap(seconds, pitch, decay, grain):
    t = time(seconds)
    sound = np.sin(2 * np.pi * pitch * t) + .24 * np.sin(2 * np.pi * pitch * 1.73 * t)
    sound += grain * noise(t.size, 350, 4500)
    return sound * (1 - np.exp(-t * 650)) * np.exp(-t * decay)


def swish(seconds, low, high, strokes):
    t = time(seconds)
    movement = np.zeros_like(t)
    for center, spread, strength in strokes:
        movement += strength * np.exp(-((t - center) / spread)**2)
    return noise(t.size, low, high) * movement


def write(name, signal):
    normalized = signal * (.65 / np.max(np.abs(signal)))
    samples = (normalized * 32767).astype("<i2")
    with wave.open(str(DESTINATION / f"{name}.wav"), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        file.writeframes(samples.tobytes())


def water():
    # Broadband splash plus droplets with descending pitches. Extend past the cut
    # to crossfade identical-length slices into a seamless loop.
    seconds, overlap = 2.8, .22
    t = time(seconds + overlap)
    current = noise(t.size, 590, 7000) * .28
    current *= .8 + .13 * np.sin(t * 2 * np.pi * 4.7) + .07 * np.sin(t * 2 * np.pi * 12)
    for start in random.integers(0, len(current) - 1500, 126):
        bubble = time(random.uniform(.014, .058))
        pitch = random.uniform(270, 990)
        phase = 2 * np.pi * pitch * (bubble - 4.4 * bubble**2)
        envelope = (1 - np.exp(-bubble * 260)) * np.exp(-bubble * random.uniform(52, 144))
        current[start:start + bubble.size] += random.uniform(.04, .26) * envelope * np.sin(phase)
    n = round(overlap * RATE)
    mix = np.linspace(0, 1, n, endpoint=False)
    current[-n:] = current[-n:] * (1 - mix) + current[:n] * mix
    return current[n:]


def interaction_sounds():
    paw = tap(.13, 165, 52, .46) * .46
    paw[160:160 + 1440] += tap(.06, 940, 123, .85) * .73
    write("paw_step", paw)
    write("claw_scrub", swish(.36, 530, 7200,
        [(.056, .022, .75), (.121, .039, 1), (.206, .040, .82), (.283, .026, .52)]))

    shimmer = np.zeros(round(1.42 * RATE))
    for onset, hz in [(.00, 740), (.07, 987.8), (.13, 1318.5), (.20, 1760), (.29, 1975.5)]:
        t = time(.88)
        ring = (np.sin(2*np.pi*hz*t) + .22*np.sin(2*np.pi*hz*2.76*t))
        ring *= (1-np.exp(-t*290)) * np.exp(-t*6.1) * np.clip((.88-t)*25, 0, 1)
        first = round(onset * RATE)
        shimmer[first:first+len(t)] += ring
    write("star_shimmer", shimmer)

    t = time(.31)
    rollers = .44*np.sin(2*np.pi*(218*t+65*t*t)) + .20*np.sin(2*np.pi*102*t)
    rollers += .3*noise(t.size, 180, 2300)
    pull = np.sin(np.pi * t / .31)**1.1
    write("printer_feed", rollers * pull * (.76 + .24*np.sin(2*np.pi*32*t)))
    jam = np.zeros(round(.46 * RATE))
    for onset, pitch in [(.012, 207), (.089, 176), (.169, 136)]:
        first = round(onset * RATE)
        strike = tap(.10, pitch, 53, .83)
        jam[first:first+len(strike)] += strike
    jam += swish(.46, 650, 4800, [(.17,.042,.38), (.24,.04,.3)])
    write("printer_jam", jam)
    eject = swish(.36, 560, 5100, [(.09,.045,.90), (.154,.032,.62), (.23,.028,.44)])
    eject[4200:6600] += tap(.10,288,53,.44)*.49
    write("printer_eject", eject)


def main():
    DESTINATION.mkdir(parents=True, exist_ok=True)
    write("pour", water())
    write("brush", swish(.32, 850, 4500, [(.091, .037, 1), (.167, .048, .63), (.235, .025, .37)]))
    write("cloth", swish(.28, 260, 2800, [(.09, .045, .8), (.14, .024, .5), (.20, .036, .6)]))
    write("pencil", swish(.18, 1600, 6000, [(.034, .012, 1), (.075, .019, .7), (.116, .016, .9)]))
    write("paper", swish(.32, 580, 5800,
        [(.061, .025, .5), (.115, .014, 1), (.153, .018, .65), (.215, .042, .47)]))
    write("peel", swish(.28, 1100, 6900,
        [(t, .005, random.uniform(.4, 1)) for t in np.arange(.03, .24, .017)]))
    write("thud", tap(.20, 114, 29, .48))
    write("click", tap(.09, 440, 92, 1.7))
    write("ceramic", tap(.24, 1190, 27, .73) + .8 * tap(.24, 1637, 33, .06))
    strike = tap(.19, 242, 62, 1.4)
    strike[420:420+960] += .58 * tap(.04, 720, 130, 1.2)
    write("staple", strike)
    interaction_sounds()


if __name__ == "__main__":
    main()
