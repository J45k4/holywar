layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec4 paint;
layout(location=3) in float part;
uniform int model;
out vec3 localPos;
out vec3 worldPos;
out vec3 surfaceNormal;
flat out vec3 pigment;
flat out int kind;
flat out int ship;
void main(){
    ship=gl_InstanceID;
    kind=int(paint.w*255.+.5);
    pigment=paint.rgb;
    localPos=position;
    if(model==0){
        if(traffic[1+2*ship].y>144.){gl_Position=vec4(0.,0.,2.,1.);return;}
        if(lostShip(ship)){
            int id=int(part+.5);
            int k=jointSlot(ship,id);
            vec4 q=hulls[k+1];
            worldPos=hulls[k].xyz+jointTurn(q,position-hulls[1+id].xyz);
            surfaceNormal=jointTurn(q,normal);
        }else{
            worldPos=shipPoint(ship,position);
            surfaceNormal=shipTurn(ship,normal);
        }
    }else{
        int k=flightSlot(ship);
        if(traffic[k].w>2.5){gl_Position=vec4(0.,0.,2.,1.);return;}
        vec3 axis=-normalize(traffic[k].w>1.5?traffic[k+38].xyz:traffic[k+1].xyz);
        vec3 side=normalize(cross(abs(axis.y)<.98?vec3(0.,1.,0.):vec3(0.,0.,1.),axis));
        mat3 basis=mat3(side,cross(axis,side),axis);
        float size=traffic[k+36].w>=8.?.45:1.;
        vec3 p=position,n=normal;
        if(traffic[k].w>1.5){
            mat2 roll=rot(traffic[k+37].w);
            p.xy=roll*p.xy;n.xy=roll*n.xy;
        }
        worldPos=traffic[k].xyz+basis*p*size;
        surfaceNormal=basis*n;
    }
    gl_Position=clipPoint(worldPos);
}
