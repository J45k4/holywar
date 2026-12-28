in vec2 uv;
flat in vec4 surface;
flat in float jet;
out vec4 color;
void main(){
    float key=surface.x;
    float age=surface.y;
    float alpha=surface.z;
    vec3 clay=mix(vec3(.073,.051,.041),vec3(.247,.197,.159),key);
    bool wreck=jet>1.5 || jet<0.;
    float glint;
    if(jet>.5){
        // Stretched striations become separate rivulets, then perforate as
        // the jet thins. Noise is anchored to the water instead of the screen.
        vec2 st=uv*vec2(.085,.18)+vec2(key,key*.41);
        vec4 n=texture(storm,st);
        vec4 grit=texture(storm,st*vec2(2.2,.72));
        float edge=abs(uv.x+.51*(n.g-.5))+.79*sq(uv.y);
        float mask=.97-edge+1.12*(n.b-.5)+.73*(grit.b-.5)-age*(wreck?.73:1.21);
        alpha*=smoothstep(-.052,.13,mask)*smoothstep(0.,.09,uv.y)*(1.-smoothstep(.86,1.,uv.y));
        clay*=.43+.75*n.g+.42*grit.b;
        glint=smoothstep(.59,.95,grit.b+.14*n.a)*(.14+.97*edge);
    }else{
        float rim=length(vec2(uv.x,2.*uv.y-1.));
        alpha*=1.-smoothstep(.52,1.,rim);
        glint=(.13+.54*step(.68,key))*smoothstep(-.01,1.,uv.x+uv.y);
    }
    if(wreck){
        clay*=vec3(.82,.76,.70);
        glint*=jet>1.5?.7:1.19;
    }
    vec3 wet=clay+vec3(.71,.81,.94)*glint+hot*exp(-age*15.)*(.19+glint*1.35);
    color=vec4(mix(wet,fogTint,surface.w),alpha);
}
