"""Fictional pulse charge prop and seven luminous countdown sectors."""
from math import cos, sin, pi
from pathlib import Path
from shapes import Shapes


def build():
    s=Shapes()
    dark,metal,amber,edge=0x20262d,0x535b63,0xe2923b,0x899096
    def shell(y,h,r,color,bevel=.004,mat=1):
        s.tube((0,y,0),(0,y+h,0),r,color,mat,40,edge=bevel)
    shell(-.01,.058,.324,dark,.012)
    shell(.042,.077,.30,amber,.013)
    shell(.113,.025,.291,metal)
    shell(.135,.017,.24,dark)
    shell(.149,.017,.159,edge)
    shell(.163,.029,.137,dark)
    shell(.19,.012,.09,0xff6031,.003,4)
    for i in range(10):
        a=i*pi/5
        x,z=sin(a),cos(a)
        s.box((.295*x,.081,.295*z),(.074,.131,.064),metal,.009,ry=a)
        s.box((.295*x,.139,.295*z),(.046,.021,.055),dark,.005,ry=a)
        s.tube((.265*x,.135,.265*z),(.265*x,.152,.265*z),.009,edge,count=6)
        for k in (-1,1):
            b=a+k*.132
            s.box((.303*sin(b),.072,.303*cos(b)),(.013,.036,.008),dark,.001,ry=b)
    # One group of four lights goes dark each second.
    for sector in range(7):
        s.joint=sector+1
        for n in range(4):
            a=sector*2*pi/7+(n-1.5)*.198
            s.box((.199*sin(a),.154,.199*cos(a)),(.034,.008,.031),amber,.002,mat=4,ry=a)
    s.write(Path('assets/charge.mesh'))


if __name__=='__main__':
    build()
