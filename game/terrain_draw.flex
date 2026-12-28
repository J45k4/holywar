// One index buffer for both renderers. Visit 4x4 patches in order so
// the first 6, 96 or 6144 indices draw a 1x1, 4x4 or 32x32 tile. Adjacent
// triangles can reuse their vertex and its height/normal texture reads.
global gridIndices=0;
global groundDraw=0;
global groundFine=0;
global groundCoarse=0;
fn terrainElements(){
    if gridIndices {return gridIndices;}
    gridIndices=alloc(6144*2);
    let i=0;
    while i<1024 {
        let x=i%4+(i/16)%8*4;let z=(i/4)%4+(i/128)*4;
        let base=x+z*33;let p=gridIndices+i*12;
        game_short(p,base);game_short(p+2,base+1);game_short(p+4,base+33);
        game_short(p+6,base+33);game_short(p+8,base+1);game_short(p+10,base+34);
        i=i+1;
    }
    return gridIndices;
}
fn visibleTiles(){return groundDraw;}
fn visibleDetail(){return groundFine;}
fn visibleFlat(){return groundCoarse;}
fn selectGround(camera,w,h,focal,s,c,fy,cp,sr,cr){
    if !groundDraw {groundDraw=alloc(3072);}
    let list=terrainTiles();
    let width=w*1000/h;
    let eyeX=game_x(camera);let eyeZ=game_z(camera);let dy= -850-game_y(camera);
    let i=0;let count=0;groundFine=0;
    while i<1024 {
        let p=list+i*3;
        let tx=load8(p);let tz=load8(p+1);
        // The perimeter extends all the way to the fog plane.
        let keep=!tx || !tz || tx==31 || tz==31;
        if !keep {
            let x=tx*6400-99200-eyeX;let z=tz*6400-89200-eyeZ;
            let along=(s*x-c*z)/1000000;
            let depth=(cp*along+fy*dy)/1000000;
            // Only tiles near the planted charge can reach below -2.4 m.
            let radius=5000;
            if blastTicks && game_abs(x+eyeX-game_x(charge))<12000 &&
               game_abs(z+eyeZ-game_z(charge))<12000 {radius=6500;}
            if depth> -radius {
                let side=(c*x+s*z)/1000000;
                let up=(cp*dy-fy*along)/1000000;
                let a=game_abs(cr*side+sr*up)/1000000;
                let b=game_abs(cr*up-sr*side)/1000000;
                keep=(a-radius)*focal<width*(depth+radius) && (b-radius)*focal<1000*(depth+radius);
            }
        }
        if keep {
            let dst=groundDraw+count*3;
            store8(dst,tx);store8(dst+1,tz);store8(dst+2,load8(p+2));
            if i<detailed {groundFine=groundFine+1;}
            count=count+1;
        }
        i=i+1;
    }
    groundCoarse=count-groundFine;
}
