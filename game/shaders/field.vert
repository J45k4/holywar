out vec3 pos;
out vec3 fieldNormal;
out float angle;
void main(){
    // Vertically extruded curtain with a smoothly rounded crown and open foot.
    int ring=gl_VertexID/6;
    int k=gl_VertexID%6;
    int side=ring%144+((k==1||k==2||k==4)?1:0);
    int level=ring/144+((k==2||k==4||k==5)?1:0);
    angle=float(side)*(2.*PI/144.);
    float crown=max(0.,float(level-1))*(PI*.5/24.);
    float base=u[8].x+u[8].y*.78;
    float h=(level==0)?0.:base+sin(crown)*(u[8].y*.22+4.);
    vec2 a=vec2(sin(angle),cos(angle));
    pos=vec3(a.x*fieldRadius(h),h,a.y*fieldRadius(h));
    fieldNormal=normalize(vec3(a.x*cos(crown),sin(crown)*.61,a.y*cos(crown)));
    gl_Position=clipPoint(pos);
}
