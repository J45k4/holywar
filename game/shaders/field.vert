out vec3 pos;
out vec3 fieldNormal;
out float angle;
flat out float shellSide;
void main(){
    // Vertically extruded curtain with a smoothly rounded crown and open foot.
    int ring=gl_VertexID/6;
    int k=gl_VertexID%6;
    int side=ring%144+((k==1||k==2||k==4)?1:0);
    int top=(k==2||k==4||k==5)?1:0;
    int level=ring/144+top;
    angle=float(side)*(2.*PI/144.);
    vec2 a=vec2(sin(angle),cos(angle));
    shellSide=0.;
    if(ring/144>=25){
        shellSide=(ring/144==25)?-1.:1.;
        vec2 xz=spire.xz+a*(u[8].w+shellSide*fieldContact.w);
        pos=vec3(xz.x,fieldContact.y+(top==1?7.:-4.),xz.y);
        fieldNormal=vec3(a.x,0.,a.y);
        gl_Position=clipPoint(pos);
        return;
    }
    float crown=max(0.,float(level-1))*(PI*.5/24.);
    float base=u[8].x+u[8].y*.78;
    float cap=u[8].y*.22+4.;
    float h=(level==0)?-3.:base+sin(crown)*cap;
    pos=vec3(spire.x+a.x*fieldRadius(h),h,spire.z+a.y*fieldRadius(h));
    fieldNormal=normalize(vec3(a.x*cos(crown),sin(crown)*u[8].w/cap,a.y*cos(crown)));
    gl_Position=clipPoint(pos);
}
