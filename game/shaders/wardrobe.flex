// Enfeil equipment uses the low five bits of an infantry material for
// the finish and the high bits for its wearer (0 is shared). Helmets
// and the anatomical cage retain their original CAD layers.
fn issuedTo(id: i32, mat: i32, layer: i32, style: i32) -> bool {
    // Layer seven is the pair of mutually exclusive breastplate cuts.
    if layer==7 {return (mat!=30)==(id==0 or id==3);}
    if layer!=0 and (layer!=id+1 or style!=0) {return false;}
    if mat==30 and (id==2 or id==3 or id==5) {return false;}
    return true;
}
fn frameWidth(id: i32) -> f32 {
    if id==0 or id==3 {return 0.924;}
    if id==1 {return 1.046;}
    if id==4 {return 1.123;}
    return 0.967;
}
// Ease the sleeve into the shoulder socket under the outer leaves.
// The elbow is the original size so the wrist and weapon grips still line up.
fn shoulderFit(d: vec3f, side: f32, width: f32) -> vec3f {
    let blend=1.0-smoothstep(0.078,0.228,length(d));
    let inset=(width-1.0)*0.194*side;
    return d*(1.0-0.15*blend)+vec3f((inset-0.006*side)*blend,0.0,0.0);
}
// In joint-local metres. The workshop convention reverses X and Z.
// The plait and scarf start at fixed sockets, with freedom at the ends.
fn fitKit(p: vec3f, jointId: i32, mat: i32, id: i32, guide: vec4f, mirror: f32) -> vec3f {
    let width=frameWidth(id);
    if jointId==0 or jointId==13 {
        let y=p.y+select(1.206,1.254,jointId==13);
        let rib=smoothstep(0.94,1.24,y)*(1.0-smoothstep(1.42,1.56,y));
        p.x*=mix(1.0+0.69*(width-1.0),width,rib);
        p.z*=1.0+(width-1.0)*rib*0.52;
        if mat==25 or mat==27 {
            let f=select((1.650-y)/0.582,(1.546-y)/0.172,mat==27);
            let offset=groom_sample5(lockPoint(guide.x),lockPoint(guide.y),lockPoint(guide.z),lockPoint(guide.w),f);
            p+=offset*0.008*vec3f(mirror,1.0,mirror);
        }
    }
    if jointId==8 or jointId==9 {
        let shoulder=select(vec3f(0.008,0.106,0.100),vec3f(-0.026,0.137,0.038),jointId==9);
        p=shoulder+shoulderFit(p-shoulder,select(-1.0,1.0,jointId==9),width);
    } else if jointId==10 or jointId==11 {
        p.x*=1.0+(width-1.0)*0.54;
    }
    return p;
}
fn forged(m: i32) -> bool {
    return m==13 or m==14 or m==21 or m==22 or m==23 or m==30 or m==31;
}
fn kitDye(m: i32, dye: vec3f, kit: i32) -> vec3f {
    let id=kit&7;
    // Unpainted iron. Only the leader has pale, salt-stained pauldrons.
    if m==13 or m==14 {return dye*vec3f(0.647,0.606,0.579);}
    if m==23 or m==31 {
        if m==31 and (id==3 or id==4) {return vec3f(0.745,0.464,0.267);}
        return dye;
    }
    if m==21 or m==22 or m==30 {
        if id==0 and kit<8 and m!=21 {return dye*vec3f(2.28,2.23,2.16);}
        if id==1 {return dye*1.33;}
        if id==3 {return dye*vec3f(1.11,1.04,0.98);}
        if id==4 {return dye*vec3f(1.02,0.963,0.929);}
        if id==5 {return dye*0.99;}
        return dye*1.07;
    }
    return dye;
}

// Millimetre coordinates fixed to the plate. A chipped enamel pit has
// a dark well and a small lip of exposed metal on its lower edge. Use
// the pixel footprint to fade the fine marks as the character recedes.
fn plateWear(base: vec3f, st: vec2f, mm: f32) -> vec3f {
    let detail=1.0-smoothstep(1.3,4.0,mm);
    if detail<=0.0 {return base;}
    let p=st*0.095;
    let cell=floor(p);
    let seed=portraitNoise(cell);
    let warp=portraitNoise(floor(st*0.84));
    let delta=fract(p)-vec2f(0.24)-0.52*fract(vec2f(8.13,29.24)*seed);
    let r=0.025+0.19*seed*seed*seed;
    let edge=length(delta)+0.085*(warp-0.5)-r;
    let aa=0.019+mm*0.035;
    let chip=1.0-smoothstep(-aa,aa,edge);
    let lip=(1.0-smoothstep(0.0,0.039+aa,abs(edge-0.043)))*smoothstep(0.0,0.114,-delta.y);
    let cut=vec2f(st.x+0.35*st.y,st.y-0.35*st.x)*vec2f(0.026,0.12);
    let groove=portraitNoise(floor(cut));
    let line=fract(cut.y)-0.5+(fract(cut.x)-0.5)*(groove-0.71)*1.76;
    let nick=smoothstep(0.77,0.91,groove)*(1.0-smoothstep(0.014,0.058+aa,abs(line)))*(1.0-abs(2.0*fract(cut.x)-1.0));
    let stain=vec3f(0.218,0.148,0.096)*(0.58+0.51*warp);
    let metal=vec3f(0.321,0.272,0.208);
    let worn=mix(base,stain,0.8*chip)+metal*(0.43*lip+nick*(0.39+warp));
    return mix(base,worn,detail);
}
