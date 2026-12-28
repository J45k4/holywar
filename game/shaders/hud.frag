in vec4 ink;
in vec2 st;
uniform sampler2D font;
out vec4 color;
void main(){
    float a=st.x<0.?1.:smoothstep(.10,.87,texture(font,st).r);
    color=vec4(ink.rgb,ink.a*a);
}
