in vec2 uv;
flat in vec3 glow;
out vec4 color;
void main() {
    float fade=max(0.,1.-uv.x*uv.x);
    color=vec4(glow*exp(-4.*uv.y*uv.y)*fade,0.);
}
