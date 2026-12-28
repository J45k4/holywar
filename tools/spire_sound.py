"""Turn an original 18-second Sound effects take into the spire's mono bank."""
import subprocess
import sys
import wave
from pathlib import Path
import numpy as np


RATE = 24000


def shape(y, bands, drive, peak):
    # Bring the vibrating upper housing out above the turbine sub-bass.
    freq = np.fft.rfftfreq(len(y), 1 / RATE)
    eq = np.ones_like(freq)
    for center, width, gain in bands:
        eq += gain * np.exp(-.5 * ((freq - center) / width)**2)
    eq *= (1 - np.exp(-(freq / 36)**4)) * np.exp(-(freq / 8600)**6)
    out = np.tanh(np.fft.irfft(np.fft.rfft(y) * eq, len(y)) * drive)
    return out * (peak / np.max(np.abs(out)))


def fade(y):
    ramp = np.sin(np.linspace(0, np.pi / 2, 720))**2
    y[:720] *= ramp
    y[-720:] *= ramp[::-1]
    return y


def layer(y, rates, start):
    # A second shaft slips in pitch as the motor engages.
    pos = np.arange(len(y))
    at = np.cumsum(np.interp(pos, np.linspace(0, len(y), len(rates)), rates))
    return np.interp(at + start*RATE, pos, y, left=0, right=0)


def build(src, target):
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(src),
                                   '-ar', str(RATE), '-ac', '1', '-f', 's16le', '-'])
    x = np.frombuffer(raw, '<i2').astype(float) / 32768
    if len(x) != 18 * RATE:
        raise ValueError('Expected the original 18 s mechanical effects take')
    roar = x[9600:81600]
    moving = layer(roar, [.75, 1.16, 1.43, 1.08, .68], .03)
    # Modulate the metal rasp at the changing rate of the gear teeth.
    t = np.arange(len(roar)) / RATE
    rpm = np.interp(t, [0, .56, .94, 1.39, 1.85, 2.8], [28, 54, 91, 94, 58, 25])
    phase = np.cumsum(rpm + 1.8*np.sin(29*t)) * (2*np.pi/RATE)
    teeth = np.tanh(np.sin(phase)*5) + .28*np.sin(phase*4)
    strain = np.sqrt(np.convolve(roar**2, np.ones(720)/720, mode='same'))
    bellow = shape(roar + moving*.64 + strain*teeth*1.03,
                   [(182, 59, .8), (365, 81, 2.1), (830, 190, 1.7)], 3.15, .91)
    servo = x[96000:132000]
    servo = shape(servo + .58*layer(servo, [.86, .71, 1.1], .05), [(470, 240, 1.)], 4., .79)
    # Overlap the end with the beginning so the loop wraps in continuous PCM.
    motor = x[168000:276000].copy()
    cross = np.linspace(0, np.pi / 2, 12000)
    motor[:12000] = motor[:12000]*np.sin(cross) + motor[-12000:]*np.cos(cross)
    motor = shape(motor[:96000], [(113, 44, 1.), (218, 66, 2.), (487, 100, 1.3)], 2.3, .71)
    failure = x[321600:405600]
    failure = shape(failure + .62*layer(failure, [1.32, 1., .57], -.1),
                    [(131, 43, .95), (369, 157, 1.1), (1560, 330, .5)], 3., .91)
    bank = np.concatenate((fade(bellow), fade(servo), motor, fade(failure)))
    assert len(bank) == 288000
    with wave.open(str(target), 'wb') as f:
        f.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        f.writeframes(np.rint(bank * 32767).astype('<i2').tobytes())


if __name__ == '__main__':
    build(Path(sys.argv[1]), Path('assets/spire.wav'))
