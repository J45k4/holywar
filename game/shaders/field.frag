in vec3 pos;
in vec3 fieldNormal;
in float angle;
out vec4 color;
void main(){
    float rim=1.-abs(dot(normalize(fieldNormal),normalize(eye-pos)));
    vec2 cell=vec2(angle*8.,pos.y*1.07-seconds*.3);
    vec4 texel=texture(storm,cell*vec2(.045,.03)+vec2(.0,seconds*.014));
    float grain=smoothstep(.53,.87,texel.a);
    float intensity=.003+.027*pow(rim,3.)+.162*pow(rim,16.);
    float lines=pow(abs(cos(angle*48.)),36.);
    intensity*=.51+.74*texel.r;
    intensity+=(lines*.025+smoothstep(.72,.80,texel.b)*.15)*(.19+pow(rim,4.));
    intensity+=grain*(.008+.6*pow(rim,8.));
    intensity+=.14*exp(-pos.y*1.24);
    float wave=fract((pos.y+seconds*5.)*.044);
    intensity+=.013*exp(-wave*21.);
    if(u[7].w<=0.)intensity*=exp(-u[5].z*2.7);
    color=vec4(vec3(.32,.615,1.)*intensity,0.);
}
