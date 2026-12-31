// The workshop and both game renderers use the same material response.
// Drag and recovery are per 60 Hz tick. A wet clump hangs lower and loses
// momentum faster than dry hair. Rain is in thousandths of saturation.
import "../flexscript/libs/physics/strands.flex";

// Shared between the compact workshop format and the 32-byte suit record.
fn primaryLock(tag) {return load8(tag)>=192 && load8(tag+2)>=128;}
fn lockSample(tag) {return load8(tag+1)&15;}
fn stormHairMaterial(g,rain) {
    if rain<0 || rain>1000 {return 0;}
    return strand_material(g,397-rain*92/1000,270+rain*220/1000);
}
fn stormHairAxis(p) {
    let v=(load64(p+24)-load64(p))/250;
    if v< -127 {v= -127;}
    if v>127 {v=127;}
    return v+128;
}
// One 24-bit integer fits exactly inside a float uniform. Zero represents
// an inactive guide. Each group of four samples has an implicit fixed root.
fn stormHairValue(p) {
    return stormHairAxis(p)+(stormHairAxis(p+8)<<8)+(stormHairAxis(p+16)<<16);
}

// Two longer, heavier guides in torso space. The control points follow
// the centres of the three plaited locks or the gathered scarf. A rounded
// backplate deflects the lower links without moving the fixed nape.
fn drapeGuide(scarf) {
    let bytes=strand_bytes(1,5);
    let g=strand_init(alloc(bytes),bytes,1,5);
    if scarf {
        strand_rest(g,0,0,22000,1546000,87000);
        strand_rest(g,0,1,43000,1503000,128000);
        strand_rest(g,0,2,62000,1460000,159000);
        strand_rest(g,0,3,83000,1417000,179000);
        strand_rest(g,0,4,103000,1374000,186000);
    }else {
        strand_rest(g,0,0,0,1650000,72000);
        strand_rest(g,0,1,5000,1504000,182000);
        strand_rest(g,0,2,0,1359000,196000);
        strand_rest(g,0,3,-2000,1213000,190000);
        strand_rest(g,0,4,0,1068000,202000);
    }
    if !strand_sphere(g,0,1330000,-90000,278000) || !strand_bind(g) {return 0;}
    return g;
}
fn drapeStep(g,scarf,wet,x,y,z) {
    if scarf {
        strand_material(g,32+wet/100,116+wet/14);
        return strand_step(g,x*3/2,y,z);
    }
    strand_material(g,13+wet/200,145+wet/15);
    return strand_step(g,x,y,z);
}
// Retain the same 24-bit packing used for a short lock at 2 mm per unit.
fn drapeAxis(p) {
    let v=(load64(p+24)-load64(p))/2000;
    if v< -127 {v= -127;}
    if v>127 {v=127;}
    return v+128;
}
fn drapeValue(g,k) {
    let p=strand_particle(g,0,k);
    return drapeAxis(p)+(drapeAxis(p+8)<<8)+(drapeAxis(p+16)<<16);
}
