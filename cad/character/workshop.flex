// Enfeil adapter. The browser and the offline game packer call this same
// module. Geometry operations, shape keys and paint all live in the CAD SDK.
import "cad";
import "cad/groom-project.flex";
import "cad/pcad.flex";
import "../../game/groom.flex";

global faceBase=0;
global facePose=0;
global faceBlink=0;
global faceWeights=0;
global faceRig=0;
global faceClip=0;
global facePaint=0;
global faceMark=0;
global faceResult=0;
global faceHair=0;
global facePlait=0;
global faceScarf=0;
global faceLocks=0;
global facePaths=0;

// The compact preview format carries head-local millimetres in 1/32 units,
// supporting both sculpted positions and the neutral/closed normal pair.
fn faceI16(p) {return ((load8(p)|(load8(p+1)<<8))^32768)-32768;}
fn faceI8(p) {return (load8(p)^128)-128;}
fn faceWrite16(p,v) {store8(p,v);store8(p+1,v>>8);return 0;}
fn faceAxis(p) {return faceI16(p)*31250;}
fn faceError() {return cg_error;}
fn facePixels() {return cad_texture_pixels(facePaint);}
fn faceGuideData() {return facePaths;}
fn faceLimit(v) {if v<0 {return 0;}if v>1000 {return 1000;}return v;}

// Five primary ring centres per lock. Geometry uses the same tags as the
// game but the workshop looks down -Z, so mirror the scalp proxy as well.
fn faceGuides(body,count) {
    let rows=cg_zero_words(64*5*4);let n=0;let i=0;
    while i<count && cg_step() {
        let p=body+i*24;
        if load8(p+6)==17 && primaryLock(p+10) {
            let id=load8(p+10)-192;let ring=lockSample(p+10);
            if ring>12 {return cg_fail("Invalid hair ring");}
            if !(ring%3) {
                if id>=n {n=id+1;}
                let dst=rows+(id*5+ring/3)*32;let k=0;
                while k<3 {store64(dst+k*8,load64(dst+k*8)+faceAxis(p+2*k));k=k+1;}
                store64(dst+24,load64(dst+24)+1);
            }
        }
        i=i+1;
    }
    let guides=cg_array();i=0;
    while i<n {
        let line=cg_array();let k=0;
        while k<5 {
            let v=rows+(i*5+k)*32;
            if load64(v+24)!=4 {return cg_fail("Missing primary hair ring");}
            cg_push(line,cg_v(load64(v)/4,load64(v+8)/4,load64(v+16)/4));k=k+1;
        }
        cg_push(guides,line);i=i+1;
    }
    faceHair=cad_groom(guides);
    // The final two guide slots hold the longer controls in torso space.
    facePlait=drapeGuide(0);faceScarf=drapeGuide(1);
    if !faceHair || n>62 || !facePlait || !faceScarf {return 0;}
    // The diagnostic layer uses the actual solver nodes. Reuse the lock
    // vertex format so the same shader can move it with the visible hair.
    facePaths=cg_zero_words(1+n*5*3);
    store64(facePaths,n);
    i=0;
    while i<n {
        let k=0;
        while k<5 {
            let v=facePaths+8+(5*i+k)*24;
            let p=cad_groom_point(faceHair,i,k);if !p {return 0;}
            let a=0;
            while a<3 {
                faceWrite16(v+2*a,loop_round(load64(p+8*a),31250));a=a+1;
            }
            store8(v+6,17);store8(v+8,127);
            store8(v+10,192+i);store8(v+11,k*3);
            k=k+1;
        }
        i=i+1;
    }
    faceLocks=cg_zero_words(256);
    return cad_groom_sphere(faceHair,cad_point_um(0,18000,-5000),94300);
}

// Face subset of the soldier. The two eye caps, coiffure, ears, armour and
// helmet remain outside this control mesh and share the same live head pivot.
fn faceInit(src,n,tri,count,body,size) {
    if faceBase || !src || !tri || n<3 || n>16000 || count<1 || count>16000 ||
       !body || size<1 || size>200000 {return 0;}
    cad_begin_with_budget("large");
    if !faceGuides(body,size) {return 0;}
    let neutral=cg_reserve(n);let shut=cg_reserve(n);let faces=cg_reserve(count);let i=0;
    while i<n {
        let v=src+i*24;
        let p=cg_v(faceAxis(v),faceAxis(v+2),faceAxis(v+4));
        let shift=cg_v(faceI8(v+16)*125000,faceI8(v+17)*125000,faceI8(v+18)*125000);
        cg_push(neutral,p);cg_push(shut,hg_plus(p,shift));i=i+1;
    }
    i=0;
    while i<count {
        let t=tri+6*i;
        cg_push_face(faces,cg_v(faceI16(t),faceI16(t+2),faceI16(t+4)));
        i=i+1;
    }
    faceBase=cad_cage_indexed(neutral,faces);
    // Project the unposed face to a 256 mm square. Keep the corner UVs as
    // we sculpt, skin and subdivide, so a mark follows a moving cheek.
    facePose=cad_uv_copy(cad_cage_indexed(neutral,faces));
    faceBlink=cad_shape_key(faceBase,cad_cage_indexed(shut,faces));
    if cg_error {return 0;}
    i=0;
    while i<count && cg_step() {
        let k=0;
        while k<3 {
            let p=cad_cage_point(faceBase,load64(cad_cage_face(faceBase,i)+k*8));
            cad_uv_set(facePose,i,k,500000+loop_round(load64(p),256),500000-loop_round(load64(p+8),256));
            k=k+1;
        }
        i=i+1;
    }
    if cg_error {return 0;}
    faceWeights=cad_skin_weights(faceBase);
    faceRig=cine_skeleton(2);faceClip=cine_sequence(6,1,0);
    // The mandibular hinge sits 30 mm below the head anchor. Cinema uses
    // Q16 metres; positive local X rotation lowers the chin.
    if !faceClip || cine_bind(faceRig,-1,-1,0,0,0,0,0,0)!=0 ||
        cine_bind(faceRig,0,0,0,-1966,0,0,0,0)!=1 {return cg_fail("Cannot bind jaw");}
    i=0;
    while i<n && cg_step() {
        let p=cad_cage_point(faceBase,i);
        let jaw=faceLimit((-load64(p+8)-48000000)/41000)*faceLimit((load64(p+16)-18000000)/42000)/1000;
        let x=cg_abs(load64(p))/1000;
        let height=load64(p+8)/1000+68500+2*x*x/625000;
        let lips=faceLimit((30000-x)/11)*faceLimit((load64(p+16)-73000000)/19000)/1000;
        lips=lips*faceLimit((18500-cg_abs(height))/14)/1000;
        jaw=jaw+(faceLimit(500-height)-jaw)*lips/1000;
        if jaw {
            cad_skin_weight(faceWeights,i,0,1000-jaw);
            cad_skin_weight(faceWeights,i,1,jaw);
        }
        i=i+1;
    }
    facePaint=cad_texture(1536,1024,0);
    if cg_error {return 0;}
    faceMark=m_state();
    return 1;
}

// Release prior scratch after the caller has copied the result. The control
// mesh, key, skin, rig and texture were all allocated before this checkpoint.
fn faceBegin() {
    if !faceMark {return 0;}
    m_reset(load64(faceMark));m_restore(faceMark);
    cad_begin_with_budget("large");faceResult=0;
    return 1;
}
fn faceCopy(c) {
    if !c || cg_error {return 0;}
    let i=0;
    while i<cad_cage_vertices(c) {
        if cg_distance2(cad_cage_point(faceBase,i),cad_cage_point(c,i))>144000000000000 {
            return cg_fail("Keep the sculpt within 12 mm of the original face");
        }
        i=i+1;
    }
    i=0;
    while i<cad_cage_vertices(c) {
        bytes_copy(cad_cage_point(facePose,i),cad_cage_point(c,i),24);
        i=i+1;
    }
    return 1;
}
fn faceReset() {return faceBegin() && faceCopy(faceBase);}
fn faceWind(x,y,z,rain,steps) {
    if !faceBegin() || steps<0 || steps>60 || !stormHairMaterial(faceHair,rain) {return 0;}
    if !steps {cad_groom_reset(faceHair);strand_reset(facePlait);strand_reset(faceScarf);}
    while steps>0 {
        if !cad_groom_step(faceHair,x,y,z) {return 0;}
        if !drapeStep(facePlait,0,rain,-x,y,-z) || !drapeStep(faceScarf,1,rain,-x,y,-z) {return 0;}
        steps=steps-1;
    }
    let i=0;
    while i<load64(faceHair) {
        let k=0;
        while k<4 {
            store64(faceLocks+i*32+k*8,stormHairValue(strand_particle(faceHair,i,k+1)));
            k=k+1;
        }
        i=i+1;
    }
    i=0;
    while i<4 {
        store64(faceLocks+62*32+i*8,drapeValue(facePlait,i+1));
        store64(faceLocks+63*32+i*8,drapeValue(faceScarf,i+1));
        i=i+1;
    }
    return faceLocks;
}
// Exact physical control points, before the quarter-mm shader packing.
// Export at a readable diameter without changing the guide constraints.
fn faceGuideFile() {
    if !faceBegin() {return 0;}
    let project=cad_project_from_groom(faceHair,"Enfeil hair guides",600,8);
    if !project {return 0;}
    return cad_project_pcad(project);
}
fn faceBrush(mode,x,y,z,radius,amount) {
    if !faceBegin() {return 0;}
    let at=cad_point_um(x,y,z);
    if mode==1 {return faceCopy(cad_inflate(facePose,at,radius,amount));}
    if mode==2 {return faceCopy(cad_smooth(facePose,at,radius,amount));}
    return cg_fail("Unknown sculpt brush");
}
fn faceStroke(x,y,u,v,radius,rgba,amount) {
    if !faceBegin() {return 0;}
    return cad_paint_stroke(facePaint,x,y,u,v,radius,rgba,amount);
}
// In the game the face shares the 32-byte soldier vertex format. The lid
// rings use the RGB slot for their key. Elsewhere two signed quarter-mm
// offsets suffice to recover the texture coordinates after deformation.
fn faceCorner(c,data,i,k,id) {
    let v=data+24*id;
    if load8(v+16) || load8(v+17) || load8(v+18) {return 1;}
    let uv=cad_uv_corner(c,i,k);
    let p=cad_cage_point(c,id);
    let dx=loop_round((load64(uv)-500000)*256-load64(p),250000);
    let dy=loop_round((500000-load64(uv+8))*256-load64(p+8),250000);
    if cg_abs(dx)>127 || cg_abs(dy)>127 {return cg_fail("Pose exceeds the UV offset range");}
    if dx || dy {store8(v+10,255);store8(v+11,128+dx);store8(v+12,128+dy);}
    return 1;
}
fn faceEvaluate(subdivide,jaw) {
    if !faceBegin() || subdivide<0 || subdivide>1 || jaw<0 || jaw>8 {return 0;}
    let c=facePose;let unposed=c;
    if jaw {
        if !cine_pose_key(faceClip,0,0,0,0,0,jaw*17453,0,0) || !cine_skeleton_us(faceRig,faceClip,0) {
            return cg_fail("Cannot pose jaw");
        }
        c=cad_skin(c,faceWeights,faceRig);
    }
    let closed=cad_shape_apply(c,faceBlink,1000);
    if subdivide {
        let levels=j_parse("[{\"kind\":\"subdivide\",\"levels\":1}]");
        c=cad_modifiers(c,levels);
        closed=cad_modifiers(closed,levels);
        if jaw {unposed=cad_modifiers(unposed,levels);}
    }
    if !jaw {unposed=c;}
    if cg_error {return 0;}
    let normals=cad_cage_normals(c);let other=cad_cage_normals(closed);
    if cg_error {return 0;}
    let n=cad_cage_vertices(c);let f=cad_cage_triangles(c);
    if n>65535 {return cg_fail("Too many face vertices");}
    let data=m_take(24*n+6*f);
    let i=0;
    while i<n && cg_step() {
        let v=data+24*i;let p=cad_cage_point(c,i);let q=cad_cage_point(closed,i);
        let brush=cad_cage_point(unposed,i);let k=0;
        while k<3 {
            let a=load64(p+8*k);let d=loop_round(load64(q+8*k)-a,125000);
            if cg_abs(a)>1000000000 || cg_abs(d)>127 {return cg_fail("Edit exceeds the portrait range");}
            faceWrite16(v+2*k,loop_round(a,31250));
            store8(v+7+k,loop_round(load64(cg_at(normals,i)+8*k)*127,1000000000));
            store8(v+10+k,128+d);
            store8(v+13+k,loop_round(load64(cg_at(other,i)+8*k)*127,1000000000));
            store8(v+19+k,loop_round(load64(brush+8*k)-a,250000));
            store8(v+16+k,d);k=k+1;
        }
        store8(v+6,16);
        store8(v+22,0);store8(v+23,0);
        i=i+1;
    }
    i=0;
    while i<f && cg_step() {
        let ids=cad_cage_face(c,i);let b=data+n*24+6*i;
        let k=0;
        while k<3 {
            let id=load64(ids+8*k);
            faceWrite16(b+2*k,id);
            if !faceCorner(c,data,i,k,id) {return 0;}
            k=k+1;
        }
        i=i+1;
    }
    if cg_error {return 0;}
    faceResult=cg_v(data,n,f);return faceResult;
}
fn main() {return 0;}
