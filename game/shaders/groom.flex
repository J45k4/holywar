// Head-local hair stores a tangent instead of a colour. Carry that tangent
// to the lighting pass even when a lock bends or the whole head rolls.
import "../../flexscript/libs/cad/groom-shader.flex";

struct LockPose {
    offset: vec3f,
    n: vec3f,
    along: vec3f,
    // UV, lock seed and physical radius in mm. A projected strand
    // expands from its centreline after the head enters camera space.
    fibre: vec4f
}
// Continuous colour down each ribbon. Filter the finest streaks by their
// projected width so a moving head doesn't sparkle when it gets smaller.
fn lockShade(uv: vec3f, footprint: f32) -> vec3f {
    let a=uv.z*3.761;
    if uv.z>64.0 {
        let tone=0.86+0.40*sin(a)+0.12*cos(15.1*uv.y+a);
        return vec3f(tone*(0.76+0.34*uv.y),0.0,tone*0.72);
    }
    let bend=0.054*sin(uv.y*8.74+a+uv.x*2.7)+0.017*cos(uv.y*19.0-2.0*a);
    let x=uv.x+bend+0.015*sin(uv.x*13.0+uv.y*9.24-a);
    let k=1.0-smoothstep(0.06,0.20,footprint);
    let fine=1.0-smoothstep(0.016,0.102,footprint);
    let cluster=sin(x*28.91+a)+0.59*sin(x*17.3-2.4*a+uv.y*3.4);
    let strand=sin(x*74.5-3.1*a)+0.74*cos(x*43.2+uv.y*5.2);
    let fibres=0.25*k*cluster+0.24*fine*strand;
    let pigment=0.90+0.118*sin(a*4.12)+fibres+0.091*cos(x*9.73+uv.y*3.8+a);
    let light=0.55+0.45*smoothstep(0.02,0.5,uv.y);
    let edge=abs(2.0*uv.x-1.0);
    let split=edge*(0.92+k*0.22)+uv.y*uv.y*0.082-0.8*fibres;
    return vec3f(pigment*light,split,clamp(0.52+fibres,0.1,1.3));
}
// Quarter-millimetre guide displacements in the head's rest frame.
// The same cubic as strand_sample. It goes through the simulated nodes
// and gives the intervening rings a continuous tangent as the lock bends.
fn lockPoint(word: f32) -> vec3f {
    let v=i32(word);
    if v==0 {return vec3f(0.0);}
    return (vec3f(f32(v&255),f32((v>>8)&255),f32((v>>16)&255))-vec3f(128.0))*0.25;
}
fn lockOffset(guide: vec4f, ring: f32) -> vec3f {
    return groom_sample5(lockPoint(guide.x),lockPoint(guide.y),lockPoint(guide.z),lockPoint(guide.w),ring/12.0);
}

// Two edges per ribbon. X runs across a tuft, Y along it, Z identifies
// the guide. Keep the original material coordinates on the underlying scalp.
fn combLock(p: vec3f, n: vec3f, tag: vec3f, guide: vec4f, mirror: f32, fullness: f32, wet: f32, detail: vec4f, projected: bool) -> LockPose {
    let up=vec3f(0.0,1.0,0.0);
    let red=i32(tag.r*255.0+0.5);
    let scale=(0.23+fullness)*(1.0-0.39*wet);
    if red<64 {
        let radial=normalize(p-vec3f(0.0,24.0,9.0*mirror));
        let axis=normalize(cross(up,radial)+vec3f(0.0001,0.0,0.0));
        // The dense undercoat follows the curl height near the whorl.
        let undercoat=radial*(11.0*scale*smoothstep(56.0,119.0,p.y));
        return LockPose(undercoat,n,normalize(cross(axis,radial)+0.26*axis),vec4f(0.0));
    }
    let green=i32(tag.g*255.0+0.5);
    if red<192 {
        let blue=i32(tag.b*255.0+0.5);
        let unitN=normalize(n);
        let ref=select(up,vec3f(mirror,0.0,0.0),blue>=128);
        let u=normalize(cross(ref,unitN));
        let angle=f32(blue&127)*0.049087385;
        let direction=u*cos(angle)+cross(unitN,u)*sin(angle);
        let along=f32(green&15)/15.0;
        let h=f32(green>>4)*2.5;
        let signEdge=select(-1.0,1.0,red>=128);
        let span=normalize(cross(direction,unitN)+unitN*(signEdge*0.39));
        // Evaluate both sides of each thin strand from the same centre.
        // Otherwise compression in the rain widens the tip of a flyaway.
        let center=p-span*(signEdge*detail.x);
        let radial=normalize(center-vec3f(0.0,23.0,8.0*mirror));
        let shape=groom_lift(unitN,direction,radial,h,scale);
        // The soft tips follow the nearest dynamic lock. Stiffer hair by
        // the whorl bends less than the fringe and the back of the head.
        let motion=0.76-0.41*smoothstep(42.0,140.0,center.y);
        let travel=lockOffset(guide,along*11.0)*motion;
        let uv=vec3f(select(0.0,1.0,red>=128),along,f32((red&63)+1));
        if detail.z>0.0 {
            // Recover the centre of the cambered ribbon from either edge.
            // The camber agrees with the normal baked by the CAD importer.
            let crest=cross(span,direction);
            let spread=(2.3+2.65*fullness)*(1.0-0.64*wet);
            let child=groom_follower(detail.y,detail.z,along,spread);
            let taper=(1.0-0.94*along*along)*smoothstep(0.0,0.16,along);
            let radius=(0.12+0.074*fract(detail.y*0.79+detail.z*0.38))*taper*detail.w;
            let across=detail.x*(child.x-signEdge)+child.y+select(radius*signEdge,0.0,projected);
            let delta=span*across+crest*child.z;
            let faceN=normalize(crest+span*(0.35*child.x+0.4*signEdge));
            uv.z=65.0+detail.y+detail.z*7.467;
            return LockPose(shape.offset+travel+delta,faceN,shape.along,vec4f(uv,radius));
        }
        return LockPose(shape.offset+travel,shape.n,shape.along,vec4f(uv,0.0));
    }
    let code=(green>>4)+16*(i32(tag.b*255.0+0.5)&127);
    let a=f32(code&63)*0.09817477;
    let b=f32(code>>6)*0.1013417;
    let axis=vec3f(cos(a)*sin(b)*mirror,-cos(b),sin(a)*sin(b)*mirror);
    let ring=f32(green&15);
    let delta=lockOffset(guide,ring);
    // Measure the change in slope across one ring on each side. The
    // cross-section rotates by the shortest arc between the two tangents.
    let lo=max(ring-1.0,0.0);
    let hi=min(ring+1.0,12.0);
    let stepMM=mix(7.7,4.7,smoothstep(12.0,72.0,-mirror*p.z));
    let slope=(lockOffset(guide,hi)-lockOffset(guide,lo))/((hi-lo)*stepMM);
    let along=normalize(axis+slope);
    let turned=groom_turn(n,axis,along);
    return LockPose(delta,turned,along,vec4f(0.0));
}

fn groomTint(id: i32) -> vec3f {
    if id==1 {return vec3f(0.181,0.159,0.143);}
    if id==3 {return vec3f(0.804,0.776,0.739);}
    if id==2 {return vec3f(0.123,0.104,0.091);}
    return vec3f(0.139,0.113,0.103);
}

fn poseLock(p: vec3f, n: vec3f, tag: vec3f, guide: vec4f, mirror: f32, fullness: f32, wet: f32, detail: vec4f, projected: bool, id: i32) -> LockPose {
    let swept=id==0 or id==5;
    let lock=combLock(p,n,tag,guide,mirror,fullness,wet,detail,projected);
    let at=p+lock.offset;
    let front=-mirror*at.z;
    let red=i32(tag.x*255.0+0.5);
    if swept {
        // Sweep around the forehead rather than flattening every tip to
        // one height. Follow the curved hairline down at both temples.
        let x=abs(at.x);
        let hairline=66.0+5.0*sin(0.078*x)-35.0*smoothstep(49.0,87.0,x);
        let side=smoothstep(20.0,73.0,front);
        let rise=side*(1.0-smoothstep(62.0,121.0,at.y));
        let height=max(0.0,hairline+7.0-at.y)*rise;
        let seed=f32(red&63);
        let ring=f32(i32(tag.g*255.0+0.5)&15);
        let crest=smoothstep(34.0,101.0,at.y);
        let push=smoothstep(58.0,85.0,front)*(1.0-0.64*crest);
        lock.offset.y+=height*0.67+rise*(4.8*sin(at.x*0.114+at.y*0.095)+1.4*cos(seed));
        lock.offset.z+=mirror*(height*0.49+push*(13.0+3.6*sin(0.075*at.x)));
        lock.offset.x-=at.x*(0.012+0.033*side);
        if id==5 {
            // Compress the sides to expose the close crop below the knot.
            let band=1.0-smoothstep(39.0,97.0,at.y);
            lock.offset.x-=at.x*(0.28*band+0.052);
            lock.offset.z-=at.z*(0.18*band+0.044);
            lock.offset.y-=crest*6.0;
        } else if red>=64 {
            let wave=sin(0.73*ring+seed*3.49);
            lock.offset+=lock.n*(3.25*wave);
            lock.offset.x+=3.8*cos(ring*0.77+seed)*rise;
            lock.offset.y+=crest*(5.2+2.7*sin(seed));
        }
    } else if red>=64 {
        // Angular phase is seed- and length-dependent. All four vertices
        // of a primary ring have to turn together to avoid a jagged fringe.
        let seed=f32(red&63)*4.713;
        let ring=f32(i32(tag.g*255.0+0.5)&15);
        let curl=select(3.3,7.99,id!=1)*(1.0-0.17*wet);
        let twist=seed+ring*select(1.11,1.32,id==2);
        let radial=normalize(at-vec3f(0.0,23.0,9.0*mirror));
        let bend=normalize(cross(lock.along,radial)+vec3f(0.0001));
        let high=smoothstep(-21.0,74.0,at.y);
        let weight=(0.45+0.55*high)*smoothstep(0.0,2.0,ring);
        lock.offset+=curl*weight*(cos(twist)*radial+sin(twist)*bend);
        lock.n=normalize(lock.n+bend*(0.37*sin(twist)*weight));
        if id==2 or id==3 {
            lock.offset.y+=max(0.0,55.0-at.y)*smoothstep(23.0,91.0,front)*0.54;
            lock.offset.x-=at.x*select(0.064,0.045,id==3);
            lock.offset.y+=high*4.5*sin(seed+0.6*ring);
        }
    }
    // The ear projects beyond the spherical scalp used by the solver.
    // Tuck the side hair behind its tilted rim, including loose followers.
    let q=p+lock.offset;
    let y=q.y+12.0;
    let ear=vec2f(y/33.0,(mirror*q.z-3.8-y*0.22)/20.0);
    let tuck=1.0-smoothstep(0.71,1.86,dot(ear,ear));
    lock.offset.x-=sign(q.x)*max(0.0,abs(q.x)-76.0)*tuck;
    return lock;
}
