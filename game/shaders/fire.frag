in vec2 uv;
flat in vec3 glow;
flat in int style;
out vec4 color;
void main(){
    float power;
    if(style==0 || style==2) {
        float r=length(uv);
        float bell=max(0.,exp(-3.55*r*r)-.029);
        power=style==2?bell*exp(-1.78*r):bell*(.24*exp(-3.8*r)+exp(-11.*r));
    }else{
        power=exp(-uv.y*uv.y*(style==1?4.:6.));
        if(style==1)power*=1.-pow(abs(uv.x),5.);
        else power*=1.-smoothstep(.38,1.,abs(uv.x));
    }
    color=vec4(glow*power,0.);
}
