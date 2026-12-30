// Scattered low clods break the grazing-angle reflection at puddle edges.
// Snap the placement grid to the world, so individual rocks never slide.
out vec3 p;
flat out float tone;
void main(){
    gl_Position=vec4(0.,0.,2.,1.);p=vec3(0.);tone=0.;
    ivec2 id=ivec2((gl_VertexID/18)%152,(gl_VertexID/18)/152);
    vec2 grid=floor(eye.xz/.215)+vec2(id-76);
    float k=hash2(grid);
    float m=hash2(grid+47.);
    vec2 xz=(grid+vec2(k,m))*.215;
    if((fuseSeconds>0. || planting>.6) && distance(xz,chargePos.xz)<.38)return;
    float d=distance(eye.xz,xz);
    if(d>16.)return;
    vec4 lo=textureLod(storm,xz*.055,0.);
    vec4 wr=textureLod(storm,xz*.171+lo.gg*.033,0.);
    float level=lo.g*.33+wr.g*.23+.215;
    float dirt=smoothstep(.419,.539,level);
    float size=(.018+.093*k*k)*dirt*(1.-calm*.63);
    if(size<.012)return;
    size*=1.-smoothstep(10.,16.,d);
    int triangle=(gl_VertexID%18)/3;
    int corner=gl_VertexID%3;
    int i=(triangle+(corner==1?1:0))%6;
    float angle=float(i)*PI/3.+m*6.28;
    float n=hash2(grid+17.+float(i)*.721);
    float high=hash2(grid+146.);
    vec2 offset=vec2(cos(angle),sin(angle)*(.61+high*.41))*size*(.84+.77*n);
    vec2 node=xz+offset;
    if(corner==2)node=xz+vec2(k-.5,m-.5)*size;
    float dy=corner==2 ? size*(.17+high*.54) : -.014;
    p=vec3(node.x,groundAt(node)+dy,node.y);
    tone=high;
    gl_Position=clipPoint(p);
}
