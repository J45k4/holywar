"""Tileable procedural textures for the storm, mire and surface shading."""
from pathlib import Path
import numpy as np


def field(slope, seed, n=512, floor=4):
    rng=np.random.default_rng(seed)
    y,x=np.ogrid[:n,:n//2+1]
    power=(x*x+np.minimum(y,n-y)**2+floor*floor)**(-slope/2)
    a=np.fft.irfft2(np.fft.rfft2(rng.normal(size=(n,n)))*power)
    return (a-a.mean())/a.std()


def grain():
    # Soft rolling stratus, underlying earth, granular ridges, white noise.
    rng=np.random.default_rng(35)
    a=field(1.7,1,floor=3)
    b=field(1.45,62,floor=5)
    c=field(.75,82,floor=24)
    d=rng.uniform(-2.75,2.75,(512,512))
    m=np.stack([a,b,c,d],-1)
    return np.uint8(np.clip(m*46+128,0,255))


def dirt():
    n=1024
    rock=field(1.08,14,n,17)
    ridges=field(1.27,123,n,11)
    gravel=field(.92,54,n,68)
    height=.27*rock-.69*abs(ridges)+gravel*.11
    slope=[np.roll(height,1,k)-np.roll(height,-1,k) for k in (1,0)]
    m=np.stack([slope[0]*2.7,slope[1]*2.7,height+.5,gravel],-1)
    return np.uint8(np.clip(m*44+128,0,255))


if __name__=='__main__':
    Path('assets/storm.rgba').write_bytes(grain().tobytes())
    Path('assets/mud.rgba').write_bytes(dirt().tobytes())
