in vec2 uv;
flat in vec4 tint;
flat in vec2 seed;
out vec4 color;
void main(){
    if(seed.x<0.){
        color=vec4(tint.rgb,tint.a*(1.-smoothstep(.07,1.,dot(uv,uv))));
        return;
    }
    vec4 n=texture(storm,uv*.19+seed);
    float edge=1.-smoothstep(.12,1.,length(uv)+(n.r-.43)*.67);
    color=vec4(tint.rgb*(.82+.39*n.g),tint.a*edge*edge*(.47+n.b*.89));
}
