"""Little-endian geometry shared by desktop GL and WebGL2."""
import struct
from math import sqrt


def add(a,b):
    return tuple(x+y for x,y in zip(a,b))


def sub(a,b):
    return tuple(x-y for x,y in zip(a,b))


def mul(a,k):
    return tuple(x*k for x in a)


def dot(a,b):
    return sum(x*y for x,y in zip(a,b))


def cross(a,b):
    x,y,z=a
    u,v,w=b
    return y*w-z*v,z*u-x*w,x*v-y*u


def unit(a):
    s=sqrt(dot(a,a))
    if s<1e-10:
        raise ValueError(f'zero-length normal {a}')
    return mul(a,1/s)


def rgb(c):
    if isinstance(c,str):
        return tuple(bytes.fromhex(c.lstrip('#')))
    if isinstance(c,int):
        return c>>16,(c>>8)&255,c&255
    return c


class Mesh:
    # Each vertex is XYZ, normal, sRGB, surface type, transform index.
    def __init__(self):
        self.vertices={}
        self.indices=[]
        self.header=bytearray(256)

    def vertex(self, p, n, color, surface=0, joint=0):
        record=struct.pack('<6f4Bf',*p,*n,*rgb(color),surface,joint)
        return self.vertices.setdefault(record,len(self.vertices))

    def solid(self,verts,faces,col,mat=0,joint=0,cosine=.8):
        """Keep hard edges on chamfers but smooth coplanar faces and curved walls."""
        normals=[]
        adj=[[] for v in verts]
        for face in faces:
            a,b,c=(verts[j] for j in face)
            n=unit(cross(sub(b,a),sub(c,a)))
            for j in face:
                adj[j].append(n)
            normals.append(n)
        for face,n in zip(faces,normals):
            for i in face:
                smooth=unit(tuple(map(sum,zip(*(q for q in adj[i] if dot(n,q)>=cosine)))))
                self.indices.append(self.vertex(verts[i], tuple(round(x,5) for x in smooth),col,mat,joint))

    def write(self,path):
        struct.pack_into('<4sIII',self.header,0,b'MESH',len(self.vertices),len(self.indices),32)
        path.write_bytes(self.header+b''.join(self.vertices)+struct.pack(f'<{len(self.indices)}I',*self.indices))
        print(f'{path.name}: {len(self.vertices):,} vertices / {len(self.indices)//3:,} triangles')
