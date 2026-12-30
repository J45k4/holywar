"""Prepare the close mic and squad leader takes for the 24 kHz helmet bus."""
from pathlib import Path
import subprocess
import sys
import wave

import numpy as np
from spire_sound import RATE, fade, shape


def source(path, seconds):
    pcm = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', path,
                                   '-ar', str(RATE), '-ac', '1', '-f', 's16le', '-'])
    y = np.frombuffer(pcm, '<i2').astype(float) / 32768
    if len(y) != round(seconds * RATE):
        raise ValueError(f'Expected the original {seconds} second take')
    return y


def segment(y, start, end):
    return fade(y[round(start * RATE):round(end * RATE)].copy())


def fit(y, duration):
    return np.pad(y, (0, round(duration * RATE) - len(y)))


def radio(y, duration, *parts):
    # Leave space for the receiver opening. Actual signal loss and static
    # depend on contact with the moving field and are applied during play.
    words = [np.zeros(1800)]
    for start, end in parts:
        word = segment(y, start, end)
        words.append(word * (.45 / np.max(np.abs(word))))
    voice = fit(np.concatenate(words), duration)
    f = np.fft.rfftfreq(len(voice), 1 / RATE)
    band = (1 - np.exp(-(f / 365)**4)) * np.exp(-(f / 3370)**8)
    band *= 1 + .83 * np.exp(-.5 * ((f-1770)/690)**2)
    tx = np.fft.irfft(np.fft.rfft(voice) * band)
    return fade(.67 * np.tanh(tx * 7.4))


def lungs(y, start, end, size, peak):
    raw = segment(y, start, end)
    # A quiet, short reflection off the faceplate.
    raw[101:] += raw[:-101] * .18
    eq = [(205, 146, 1.3), (582, 260, .52), (6200, 3300, -.54)]
    return fit(fade(shape(raw / np.max(np.abs(raw)), eq, 2.2, peak)), size)


def build(speech, breath):
    v = source(speech, 10.8)
    b = source(breath, 10.4)
    # Two distinct intakes and releases. There is deliberately no idle
    # loop. The length of the breath hold belongs to the player.
    clips = [
        radio(v, 2.25, (.16, .69), (1.01, 1.80), (2.08, 2.86)),
        radio(v, 1.50, (3.97, 4.52), (5.02, 5.85)),
        radio(v, 2.75, (7.30, 8.27), (8.40, 9.10), (9.17, 10.16)),
        lungs(b, 1.92, 2.37, .5, .61),
        lungs(b, 6.66, 7.07, .5, .65),
        lungs(b, 7.52, 8.50, 1., .69),
        lungs(b, 5.37, 6.34, 1., .71),
    ]
    bank = np.concatenate(clips)
    assert len(bank) == 228000
    with wave.open(str(Path('assets/helmet.wav')), 'wb') as f:
        f.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        f.writeframes(np.rint(bank * 32767).astype('<i2').tobytes())


if __name__ == '__main__':
    build(*sys.argv[1:])
