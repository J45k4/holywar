"""Rasterize the characters used in the in-game display. Runtime needs no font library."""
from pathlib import Path
from PIL import ImageFont
import numpy as np
import sys


def build(base):
    atlas=np.zeros((512,1024),np.uint8)
    advances=[]
    for block,flavor in enumerate(['SemiCondensedBold','CondensedBlack']):
        font=ImageFont.truetype(str(base/('NotoSans-'+flavor+'.ttf')),58)
        for i in range(64):
            ch=chr(i+32)
            x=(i%16)*64+4
            y=(block*4+i//16)*64+49
            data,offset=font.getmask2(ch,mode='L',anchor='ls')
            x+=offset[0]
            y+=offset[1]
            w,h=data.size
            assert 0<=(x%64)<64 and x%64+w<=64 and y%64+h<=64, (ch,x%64,y%64,w,h)
            atlas[y:y+h,x:x+w]=np.array(data).reshape(h,w)
            advances.append(round(font.getlength(ch)))
    Path('assets/type.r8').write_bytes(atlas.tobytes())
    lines=['// Generated from tools/type.py. Values are advances at 58 px per em.',
           'fn glyphAdvance(idx) {']
    for i,advance in enumerate(advances):
        lines.append('    if idx==%s {return %s;}'%(i,advance))
    lines+=['    return 32;','}']
    Path('game/type.flex').write_text(chr(10).join(lines)+chr(10))


if __name__=='__main__':
    build(Path(sys.argv[1] if len(sys.argv)>1 else '/usr/share/fonts/noto'))
