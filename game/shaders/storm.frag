in vec2 screen;
out vec4 color;

vec3 cloudscape(vec3 ray) {
    // Layer low banks over a slower, darker cloud ceiling. Project on a tilted
    // dome, so turning a full circle has no texture seam at the horizon.
    vec2 p=ray.xz/(.41+abs(ray.y)*.86);
    p+=ray.xy*vec2(.043,.061)+eye.xz*.001;
    vec2 wind=vec2(seconds*.0064,seconds*.0016);
    vec2 uv=vec2(.335,.665)*p+vec2(.3,.4);
    vec2 scroll=texture(storm,uv*.5+wind).rg-.5;
    float soft=texture(storm,uv+wind+scroll*.062).r;
    float curl=texture(storm,uv*1.9+wind*2.+scroll*.095).r;
    float wisps=texture(storm,vec2(.47,1.5)*uv+wind*1.5).g;
    float turbulence=texture(storm,uv*vec2(1.7,3.8)+wind*1.7).r;
    float clouds=soft*.46+curl*.20+wisps*.27+turbulence*.07;
    float high=smoothstep(.03,.93,ray.y);
    vec3 grey=mix(vec3(.335,.347,.382),vec3(.128,.152,.192),high);
    grey+=vec3(.41,.389,.362)*(clouds-.44);
    grey+=vec3(.098,.076,.064)*pow(sat(dot(ray,sun)),6.);
    float bank=exp(-max(0.,ray.y)*(4.6+2.7*(wisps-.5)));
    vec3 low=fogTint+(soft-.5)*.153+(turbulence-.5)*.052;
    vec3 sky=mix(grey,low,bank);
    if(blasting && blastTime<2.){
        // The vent lights the cloud bank above the old roof line.
        float vent=smoothstep(u[8].x+u[8].y,u[8].x+u[8].y+22.,plumeTop);
        vec3 head=vec3(spire.x,plumeTop-10.,spire.z)-eye;
        float angle=max(0.,1.-dot(ray,normalize(head)));
        float scatter=vent*exp(-angle*18.)*(1.-smoothstep(.85,1.88,blastTime));
        sky+=vec3(.39,.119,.039)*scatter*(.14+clouds*.65+turbulence*.42);
    }
    if(calm>0.)sky=mix(sky,rainBank(ray),calm);
    return sky;
}

void main(){
    gl_FragDepth=1.;
    color=vec4(cloudscape(worldRay(screen)),1.);
}
