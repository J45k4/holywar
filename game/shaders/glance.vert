// A conservative screen bound for one illuminated warrior. The actual
// surface and depth come from its moving joints in the fragment stage.
flat out vec3 eventData;
flat out int firstPart;
void main(){
    gl_Position=vec4(0.,0.,2.,1.);
    int j=gl_VertexID/6,k=gl_VertexID%6;
    eventData=line[877+j].xyz;firstPart=517+j*30;
    vec4 root=line[8+int(eventData.x)*2];
    vec2 corner=vec2((k==1||k==2||k==4)?1.:-1.,(k==2||k==4||k==5)?1.:-1.);
    vec3 c=camera(root.xyz+vec3(0.,root.w,0.)-eye);
    if(c.z< -1.32)return;
    vec2 centre=c.xy/max(.14,c.z);
    vec2 radius=(vec2(.81,1.19)+abs(centre)*1.32)*root.w/max(.1,c.z-1.11);
    gl_Position=vec4(clamp((centre+corner*radius)*focal*vec2(1./aspect,1.),vec2(-1.),vec2(1.)),0.,1.);
}
