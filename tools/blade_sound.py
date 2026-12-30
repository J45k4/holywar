"""Cut the squad order, scabbard, steel and wet footfalls for the second encounter."""
import sys
import wave

import numpy as np
from helmet_sound import RATE, fit, radio, segment, source
from spire_sound import shape


def build(speech, props, boots):
    orders = source(speech, 7.6)
    takes = source(props, 10.4)
    water = source(boots, 8.4)

    def step(t):
        # Preserve the slosh as the boot lifts off, and reduce the sharp
        # edge of droplets when the leading file walks past the listener.
        y = segment(water, t, t + .5)
        return shape(y / np.max(np.abs(y)), [(176, 138, .78), (5100, 2800, -.54)], 1.65, .71)

    def cut(start, end, size):
        clip = segment(takes, start, end)
        return fit(clip * (.86 / np.max(np.abs(clip))), size)

    # Start on “Knives out”. Preserve the pause before the instruction
    # about the slow blade as the squad turns toward the line.
    bank = np.concatenate([
        radio(orders, 7, (.26, 6.99))[RATE * 9 // 4:],
        cut(.21, 1.70, 1.5), cut(2.06, 3.55, 1.5), cut(4.09, 4.57, .5),
        cut(5.04, 6.03, 1), cut(6.56, 7.55, 1),
        *(step(t) for t in (.075, 1.1, 2.15, 3.13, 4.15, 5.13)),
    ])
    assert len(bank) == RATE * 53 // 4
    with wave.open('assets/blades.wav', 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        out.writeframes(np.rint(bank * 32767).astype('<i2').tobytes())


if __name__ == '__main__':
    build(*sys.argv[1:])
