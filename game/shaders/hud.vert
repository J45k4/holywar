layout(location=0) in vec2 vertex;
layout(location=1) in vec2 texel;
layout(location=2) in vec4 tint;
out vec4 ink;
out vec2 st;
void main(){
    gl_Position=vec4((vertex/u[32].xy*2.-1.)*vec2(1.,-1.),0.,1.);
    ink=tint;st=texel/vec2(1024.,512.);
}
