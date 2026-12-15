"""Generate two short, low-volume, original scanner signals with a soft envelope."""
import math
import struct
import wave
from pathlib import Path

rate = 44100
for name, notes in [('Granted', (660, 990)), ('Denied', (440, 294))]:
    samples = []
    for frequency in notes:
        for index in range(round(0.115 * rate)):
            t = index / rate
            envelope = min(t / 0.009, 1) * (1 - t / 0.115) ** 2
            samples.append(round(6700 * envelope * math.sin(2 * math.pi * frequency * t)))
    with wave.open(str(Path('apps/ios/Sources') / (name + '.wav')), 'wb') as sound:
        sound.setparams((1, 2, rate, len(samples), 'NONE', 'not compressed'))
        sound.writeframes(struct.pack(f'<{len(samples)}h', *samples))
