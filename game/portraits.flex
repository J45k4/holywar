// One small data asset serves the editor, native build and offline packer.
// The GPU sees six sets of face dimensions in mm, brow offsets and hair volume.
import "../flexscript/libs/json/tree.flex";
global portraitBlock=0;

fn portraitRange(row,key,lo,hi) {
    let v=j_get(row,key);
    return j_kind(v)==1 && j_value(v)>=lo && j_value(v)<=hi;
}
fn loadPortraits(data,bytes) {
    if !data || bytes<=0 || bytes>4096 {return 0;}
    let roster=j_parse(m_slice(data,bytes));
    if j_kind(roster)!=3 {return 0;}
    let row=load64(roster+16);let i=0;
    let block=gr_zero(alloc(192),192);
    while i<6 {
        if !portraitRange(row,"jaw",-22,22) || !portraitRange(row,"cheeks",-16,16) ||
           !portraitRange(row,"nose",-11,13) || !portraitRange(row,"spacing",57,74) ||
           !portraitRange(row,"brow",-5,8) {return 0;}
        let v=block+16*i;
        render_float(v,j_integer(row,"jaw"),1);
        render_float(v+4,j_integer(row,"cheeks"),1);
        render_float(v+8,j_integer(row,"nose"),1);
        render_float(v+12,10*j_integer(row,"spacing")-652,10);
        render_float(v+96,j_integer(row,"brow"),1);
        let fullness=80;
        if j_get(row,"volume") {
            if !portraitRange(row,"volume",0,100) {return 0;}
            fullness=j_integer(row,"volume");
        }
        render_float(v+104,fullness,100);
        row=load64(row+24);i=i+1;
    }
    if row {return 0;}
    portraitBlock=block;return 1;
}
