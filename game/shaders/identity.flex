// Rest space is in millimetres. All identities and both eyelids use the same
// anatomical coordinates so fixed textures and the expression can coexist.
fn falloff(x: f32, y: f32) -> f32 {return exp(-x*x-y*y);}
fn sculptPoint(p: vec3f, dims: vec4f, brow: f32, id: i32) -> vec3f {
    let a = abs(p.x);
    let front = smoothstep(13.0,65.0,p.z);
    let base = p;
    let jaw = falloff((a-51.0)/36.0,(p.y+79.0)/31.0)*smoothstep(0.0,39.0,a);
    let cheek = falloff((a-52.0)/26.0,(p.y+23.0)/22.0);
    let nose = falloff(p.x/14.0,(p.y+34.0)/22.0);
    let inner = smoothstep(5.0,18.0,a)*(1.0-smoothstep(48.5,72.0,a));
    let orbit = inner*(1.0-smoothstep(10.0,32.0,abs(p.y-2.0)));
    let s = sign(p.x);
    let b = falloff((a-27.0)/20.0,(p.y-16.0)/9.0);
    base.x += s*(dims.x*jaw*0.5 + dims.y*cheek*0.46 + dims.w*orbit*0.5)*front;
    base.z += (dims.z*nose + dims.y*cheek*0.19 + dims.x*jaw*0.04 + b*brow*0.19)*front;
    base.y += (brow*b + 0.075*dims.z*nose)*front;
    // Break the straight run from the bridge to the tip, and round the
    // hard angle of the CAD mandible into the underside of the chin.
    let bridge=falloff(a/11.0,(p.y+11.0)/26.0);
    let lips=falloff(p.x/24.0,(p.y+68.0)/8.5);
    let lower=falloff(p.x/47.0,(p.y+92.0)/28.0);
    base.z-=front*(4.7*nose+2.6*bridge+2.4*lower);
    base.y+=jaw*(1.0-smoothstep(56.0,98.0,p.z))*6.0;
    // Give the beard a chin and a jawline in profile. The mapping remains
    // on the unexpanded face, including when the jaw hinge moves.
    if id==1 or id==4 or id==5 {
        let thick=select(select(0.47,1.0,id==4),0.14,id==5);
        let edge=1.0-smoothstep(-96.0,-52.0,p.y+0.38*a);
        let chin=thick*edge*smoothstep(-7.0,66.0,p.z);
        base.y-=chin*(22.0-0.18*a);
        base.z+=chin*10.0;
        base.x+=thick*smoothstep(0.0,35.0,a)*s*8.0*falloff((a-43.0)/34.0,(p.y+96.0)/25.0);
    }
    if id==0 or id==3 {
        let soft=select(0.78,1.0,id==0);
        let malar=falloff((a-44.0)/22.0,(p.y+24.0)/15.0);
        let temple=falloff((a-57.0)/30.0,(p.y+54.0)/51.0);
        // The officer and the medic have a shorter chin and a shallower
        // orbit. Carry both lid margins and the cornea through the same map.
        let pad=falloff((a-34.0)/25.0,(p.y+48.0)/25.0);
        let chin=falloff(a/40.0,(p.y+95.0)/18.0);
        let aperture=(p.y-2.0)*falloff((a-33.0)/18.0,(p.y-2.0)/12.0);
        let tip=falloff(a/11.0,(p.y+40.0)/8.0);
        base.x-=s*smoothstep(4.0,39.0,a)*(temple*(8.1*soft+1.5*jaw)+malar*2.7+lower*3.1*soft);
        base.z+=front*(1.9*temple-2.4*nose-1.2*bridge-2.7*b-2.5*malar+1.0*lips-2.3*lower
                       +3.8*pad*soft-2.5*chin-1.35*tip+1.8*orbit);
        base.y+=lower*7.0*soft+front*(2.3*tip+0.29*aperture+1.3*b);
    }
    if id==2 {
        base.z+=front*(1.9*lips+2.4*cheek-1.4*bridge);
        base.y+=2.5*lower;
    }
    if id==5 {
        base.y-=2.7*lower;
        base.z+=front*(2.5*bridge+1.7*lower);
    }
    if id==4 {
        // Lift the top rings over the skull on the shaved head.
        base.y+=smoothstep(42.0,115.0,p.y)*(12.0-0.0014*dot(p.xz,p.xz));
    }
    return base;
}
// Apply the same local deformation to a tangent frame. The cross product
// gives the new surface normal even for asymmetric changes of scale.
fn portraitNormal(p: vec3f,n: vec3f,dims: vec4f,brow: f32,point: vec3f,id: i32) -> vec3f {
    let axis=select(vec3f(0.0,1.0,0.0),vec3f(1.0,0.0,0.0),abs(n.y)>0.88);
    let tangent=normalize(cross(axis,n));
    let a=sculptPoint(p+0.38*tangent,dims,brow,id);
    let b=sculptPoint(p+0.38*cross(n,tangent),dims,brow,id);
    return normalize(cross(a-point,b-point));
}

// An edited cheek carries a rest-UV offset in otherwise unused key bytes.
fn portraitAnchor(p: vec3f, dye: vec3f) -> vec3f {
    if dye.x>0.95 {return p+vec3f((dye.yz*255.0-vec2f(128.0))*0.25,0.0);}
    return p;
}
// The six 512px plates have their own eye lines, pupil distances and
// mouth heights. The last two components are pixels per millimetre.
fn portraitPlate(id: i32) -> vec4f {
    if id==1 {return vec4f(770.0,189.0,1.703,1.730);}
    if id==2 {return vec4f(1283.0,190.0,1.718,1.702);}
    if id==3 {return vec4f(278.0,724.0,1.810,1.787);}
    if id==4 {return vec4f(765.0,695.0,1.764,1.674);}
    if id==5 {return vec4f(1291.0,711.0,1.641,1.773);}
    return vec4f(265.5,202.0,1.733,1.745);
}
// Eyelids take skin from around the margin, never the iris embedded in
// the portrait. The distant surface keeps the original painted eyes.
fn portraitMap(p: vec3f, id: i32, eyelids: bool) -> vec2f {
    let plate=portraitPlate(id);
    let a=abs(p.x);
    let jaw=(1.0-smoothstep(-111.0,-59.0,p.y))*smoothstep(19.0,52.0,a);
    let x=p.x*(1.0-0.084*smoothstep(48.0,84.0,a)-0.125*jaw);
    let pix=vec2f(x,2.0-p.y)*plate.zw;
    if eyelids {
        let lid=vec2f((a-32.6)/14.15,p.y-2.0);
        let inside=1.0-smoothstep(0.52,1.32,abs(lid.x));
        let dir=select(1.0,-1.0,lid.y>0.0);
        pix.y+=inside*dir*max(0.0,11.8-abs(pix.y))*0.96;
    }
    let tile=vec2f(f32(id%3),f32(id/3))*512.0;
    return clamp(plate.xy+pix,tile+vec2f(8.0),tile+vec2f(504.0))/vec2f(1536.0,1024.0);
}
fn portraitUV(p: vec3f,id: i32) -> vec2f {return portraitMap(p,id,true);}
fn portraitTint(id: i32) -> vec3f {
    if id==1 {return vec3f(0.505,0.333,0.246);}
    if id==2 {return vec3f(0.545,0.361,0.273);}
    if id==3 {return vec3f(0.556,0.371,0.276);}
    if id==4 {return vec3f(0.402,0.258,0.207);}
    if id==5 {return vec3f(0.512,0.339,0.255);}
    return vec3f(0.566,0.381,0.294);
}
// Keep detail at grazing angles without stretching a painted mark over the
// side of the head. All of the texture variation is fixed in rest space.
fn portraitNoise(p: vec2f) -> f32 {
    let v=fract(vec3f(p.x,p.y,p.x)*vec3f(0.1031,0.1030,0.0973));
    v+=vec3f(dot(v,v.yzx+vec3f(33.33)));
    return fract((v.x+v.y)*v.z);
}
fn portraitSkin(img: vec3f, id: i32, p: vec3f) -> vec3f {
    let a=abs(p.x);
    let uv=p.zy+vec2f(0.3,0.12)*a;
    let pore=portraitNoise(floor(uv*1.9));
    let mottling=0.5*sin(uv.y*0.52+sin(uv.x*0.65))*cos(uv.x*0.46)+0.5*sin(uv.y*0.25+uv.x*0.14);
    let tint=portraitTint(id)*(0.94+0.125*(pore-0.5)+0.065*mottling);
    tint*=1.0-0.22*falloff((p.z-14.0)/13.0,(p.y+8.0)/22.0);
    if id==1 or id==4 or id==5 {
        let hair=portraitNoise(floor(vec2f(uv.x*2.7+uv.y*0.54+1.6*mottling,uv.y*0.62)));
        let edge=p.y+0.63*p.z+select(select(6.0,0.0,id==4),35.0,id==5)+4.0*hair+2.6*mottling;
        let beard=(1.0-smoothstep(-9.0,12.0,edge))*smoothstep(-16.0,15.0,p.z);
        tint=mix(tint,select(vec3f(0.113,0.098,0.092),vec3f(0.164,0.146,0.141),id==1)*(0.48+0.95*hair+0.24*pore+0.9*pow(hair,17.0)),beard);
    }
    let scalp=smoothstep(53.0,79.0,p.y);
    let jaw=1.0-smoothstep(-105.0,-43.0,p.y);
    let temple=1.0-smoothstep(51.0-25.0*jaw,78.0-26.0*jaw,a);
    let chin=smoothstep(-116.0,-96.0,p.y);
    let cheek=smoothstep(21.0+38.0*jaw,72.0+22.0*jaw,p.z)*temple*(1.0-scalp)*chin;
    if id==5 {
        let stubble=smoothstep(-1.0,20.0,p.y-0.79*p.z+23.0)*(1.0-smoothstep(25.0,58.0,p.z));
        tint*=1.0-0.51*stubble;
    }
    let lid=vec2f((a-32.6)/14.15,p.y-2.0);
    let upper=2.24*lid.x+4.12*pow(max(0.0,1.0-lid.x*lid.x),0.65);
    let line=(1.0-smoothstep(0.0,1.3,abs(lid.y-upper)))*(1.0-smoothstep(0.88,1.0,abs(lid.x)));
    // Even out the studio shadow already in the plate. The game and
    // the editor light the face again in their respective environments.
    let lift=0.10*falloff((a-33.0)/20.0,(p.y+4.0)/12.0)+0.045*falloff(p.x/33.0,(p.y+54.0)/36.0);
    let albedo=mix(tint,img+vec3f(lift),cheek)*(1.0-0.42*line*smoothstep(54.0,64.0,p.z));
    if id==0 or id==3 {
        let lip=falloff(a/21.0,(p.y+68.5)/9.3);
        albedo+=cheek*(vec3f(0.036,0.023,0.015)+lip*vec3f(0.076,0.021,0.019));
    }
    // The compressed lip fold becomes visible as the jaw opens. The
    // mouth interior is part of the continuous cage.
    let gap=p.y+68.5+2.0*p.x*p.x/625.0;
    let mouth=(1.0-smoothstep(0.20,0.67,abs(gap)))*(1.0-smoothstep(19.0,25.0,a))*smoothstep(80.0,94.0,p.z);
    return mix(albedo,vec3f(0.084,0.032,0.029),mouth);
}
fn portraitEar(dye: vec3f,id: i32) -> vec3f {
    return dye*mix(vec3f(1.0),portraitTint(id)/vec3f(0.55,0.34,0.26),0.84);
}
fn portraitEye(p: vec3f, dir: f32, id: i32) -> vec4f {
    let x=p.x-sign(p.x)*32.6;
    let d=vec2f(x-dir*4.4,p.y-2.6);
    // Measure the iris on the sculpted eye so opening the lids doesn't
    // stretch a round pupil into an oval.
    if id==0 or id==3 {d.y*=1.0+0.29*falloff(x/18.0,(p.y-2.0)/12.0);}
    let r=length(d);
    let a=normalize(d+vec2f(0.00001));
    let fiber=sin(a.x*38.0+a.y*19.0)*cos(a.x*53.0-a.y*19.0);
    let iris=vec3f(0.079,0.282,0.473)*(1.02+0.24*fiber-0.061*d.y);
    iris*=1.0-0.60*smoothstep(4.9,6.12,r);
    iris=mix(vec3f(0.017,0.031,0.045),iris,smoothstep(2.34,2.95,r));
    let sclera=vec3f(0.571,0.548,0.538)*(1.0-0.47*smoothstep(4.0,14.4,abs(x)));
    let ring=1.0-smoothstep(5.94,6.43,r);
    let shine=falloff((d.x+2.5)/0.69,(d.y-2.45)/0.52)+0.55*falloff((d.x+1.0)/0.42,(d.y-2.2)/0.42);
    let margin=(abs(p.x)-32.6)/14.15;
    let curve=pow(max(0.0,1.0-margin*margin),0.65);
    let lower=2.0+2.24*margin-3.11*curve;
    let rim=falloff((p.y-lower-0.41)/0.31,x/10.3);
    let light=1.0-0.53*smoothstep(1.6,6.0,p.y-1.6*margin);
    let wet=vec3f(0.81,0.905,1.0)*(shine+0.21*rim);
    return vec4f(mix(sclera,iris,ring)*light+wet,ring*smoothstep(1.9,2.55,r)*light);
}
