// A world-aligned volume follows the player. Wrap individual drops behind
// the fog, so looking around reveals continuous parallax and falling wind.
out vec2 uv;
flat out vec3 glow;
void main(){
    int k=gl_VertexID%6;
    uv=vec2((k==1||k==2||k==4)?1.:-1.,(k==2||k==4||k==5)?1.:-1.);
    float j=float((gl_VertexID/6));
    float h=hash(j*.71+202.);
    vec3 fall=vec3(-5.4+1.93*sin(seconds*.68),-18.7,-1.7);
    vec3 origin=vec3(hash(j+419.),hash(2.59*j),hash(j+9217.))*28.;
    float depth=(gl_VertexID/6)<8500?10.:31.;
    vec3 vel=fall*(.87+.34*h);
    vec3 offset=origin+vel*seconds-eye;
    vec3 p=mod(offset+depth*.5,depth)-depth*.5;
    // Wind-blown drops collect on the outer skin. Use a slow, wall-
    // anchored slide there and keep fast rain out of the protected air.
    float film=0.;
    gl_Position=vec4(0.,0.,2.,1.);glow=vec3(0.);
    if(!collapsed && !aboard && length(eye.xz-spire.xz)<u[8].w+24.){
        vec2 radial=p.xz+eye.xz-spire.xz;
        float gap=length(radial)-u[8].w;
        if(gap<-.15)return;
        if(gap<fieldContact.w){
            film=1.-smoothstep(0.,fieldContact.w,gap);
            vel*=mix(1.,.13,film);
            p.xz+=normalize(radial)*max(0.,.03-gap);
            p.y=mod(origin.y-2.12*seconds-eye.y+depth*.5,depth)-depth*.5;
        }
    }
    float d=length(p);
    vec4 a=project(camera(p));
    if(aboard && p.z+eye.z>60.3)return;
    if(a.w<.55 || p.y+eye.y< -2.42 || d>depth*.539 || abs(a.x)>a.w*1.1 || abs(a.y)>a.w*1.17)return;
    int bayId=int(hulls[727].x);
    if(bayId>=0){
        vec3 at=deckPoint(bayId,p+eye);
        if(abs(at.x)<2.06 && at.y<3.12 && at.z> -3.72 && at.z<4.2)return;
    }
    vec4 b=project(camera(p+vel*.011));
    vec2 delta=(b.xy/b.w-a.xy/a.w)*viewport;
    vec2 side=vec2(-delta.y,delta.x)/max(.01,length(delta));
    vec4 c=mix(a,b,uv.x*.5+.5);
    float fade=smoothstep(.86,2.1,d)*(1.-smoothstep(.41,.545,d/depth));
    c.xy+=side*uv.y*mix(1.3,2.4,h*h)/viewport*c.w;
    gl_Position=c;
    glow=(1.+calm*.47)*mix(vec3(.815,.893,1.),vec3(1.,.55,.47),film*fieldLoad)*fade*(.025+hash(561.+j)*.059)*(.6+.61*h);
}
