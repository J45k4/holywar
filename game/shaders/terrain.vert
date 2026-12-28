layout(location=0) in vec3 tile;
out vec3 surface;
out vec3 soilNormal;
out vec2 churn;
out float verticalSpeed;
void main(){
    // Undamaged tiles need four cells across while the ground is moving.
    int stepSize=int(tile.z);
    if(u[367].x>0.)stepSize=min(8,stepSize);
    ivec2 offset=ivec2(gl_VertexID%33,gl_VertexID/33);
    ivec2 ij=ivec2(tile.xy)*32+offset*stepSize;
    vec2 xz=vec2(ij-ivec2(512,462))*.2;
    // The undisturbed perimeter spans the last few metres to the fog plane.
    if(ij.x==0)xz.x=-375.;
    if(ij.x==1024)xz.x=375.;
    if(ij.y==0)xz.y=-375.;
    if(ij.y==1024)xz.y=375.;
    float h=0.;
    soilNormal=vec3(0.,1.,0.);churn=vec2(0.);
    verticalSpeed=0.;
    if(tile.z<2. || u[367].x>0.){
        vec4 cellData=texelFetch(heights,ij,0);
        vec4 motion=motionAt(vec2(ij));
        h=elevation(cellData)+motion.x;
        verticalSpeed=motion.y;
        churn=cellData.ba;
        if(ij.x>0&&ij.y>0&&ij.x<1024&&ij.y<1024){
            float dx=heightNode(ij+ivec2(1,0))-heightNode(ij-ivec2(1,0));
            float dz=heightNode(ij+ivec2(0,1))-heightNode(ij-ivec2(0,1));
            // Convert the 1.6 m wave slopes to the same 40 cm span.
            soilNormal=normalize(vec3(-dx-motion.z*.25,.4,-dz-motion.w*.25));
        }
    }
    surface=vec3(xz.x,h,xz.y);
    gl_Position=clipPoint(surface);
}
