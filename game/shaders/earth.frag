in vec3 p;
flat in float tone;
out vec4 color;
void main(){
    vec3 n=normalize(cross(dFdx(p),dFdy(p)));
    vec4 dirt=texture(mud,p.xz*.482);
    vec3 v=normalize(eye-p);
    n=normalize(n+(dirt.rgb-.5)*.49);
    vec3 r=reflect(-v,n);
    float l=sat(n.y)*.57+.43*sat(dot(n,sun));
    bool thrown=tone<0.;
    float shade=thrown?-1.-tone:tone;
    vec3 base=vec3(.103,.091,.087)*(.54+.34*shade+.58*l+.28*dirt.a);
    base+=.081*sat(r.y)*vec3(.88,.923,1.);
    base+=pow(sat(dot(normalize(r.xz),normalize(-eye.xz))),18.)*sat(r.y+.1)*hot*.11;
    base*=.53+.47*smoothstep(-.01,.024,p.y-groundAt(p.xz));
    if(thrown)base=base*vec3(1.,.82,.64)+vec3(.48,.57,.65)*pow(sat(r.y),20.);
    float d=distance(p,eye);
    vec3 soil=mix(base,fogTint,1.-exp(-d*(thrown?.015:.027)));
    if(calm>0.)soil=mix(soil,roadMist(p,d,base),calm);
    color=vec4(soil,1.);
}
