"""Cut the original 18-second Sound take into the interior effects bank."""
from pathlib import Path
import subprocess
import sys
import wave
import numpy as np
from spire_sound import RATE, shape


def build(src, target):
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(src),
                                   '-ar', str(RATE), '-ac', '1', '-f', 's16le', '-'])
    sound = np.frombuffer(raw, '<i2').astype(float) / 32768
    if len(sound) != 18 * RATE:
        raise ValueError('Expected the original 18 second transport recording')

    # Cross the ends before wrapping. Keep the two layers in continuous
    # motion as thrust changes, without introducing a second loop seam.
    engine = sound[6000:150000].copy()
    engine = shape(engine, [(118, 52, .4), (1030, 900, .78)], 1.4, .81)
    blend = np.linspace(0, np.pi / 2, RATE)
    engine[:RATE] = engine[:RATE]*np.sin(blend) + engine[-RATE:]*np.cos(blend)

    def cut(at, bands):
        start = round(at * RATE)
        y = shape(sound[start:start+RATE*2], bands, 1.5, .91)
        y[:96] *= np.linspace(0, 1, 96)
        y[-1440:] *= np.linspace(1, 0, 1440)
        return y

    first = cut(7.483, [(72, 32, .45), (780, 330, .4)])
    second = cut(10.378, [(111, 63, .49), (1560, 760, .62)])
    # Leave the initial pressure thump intact. Let the metal resonance
    # fall away before the reply on the other side of the cabin at +550 ms.
    tail = np.maximum(0, np.arange(len(second))/RATE - .245)
    second *= .3 + .7*np.exp(-(tail/.20)**2)
    hatch = cut(14.448, [(1050, 760, .77)])
    bank = np.concatenate((engine[:-RATE], first, second, hatch))
    assert len(bank) == 264000
    with wave.open(str(target), 'wb') as f:
        f.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        f.writeframes(np.rint(bank * 32767).astype('<i2').tobytes())


if __name__ == '__main__':
    build(Path(sys.argv[1]), Path('assets/transport.wav'))
