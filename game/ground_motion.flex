// The map carries a transient elastic displacement independently of the
// permanent 20 cm mud grid. Every eighth node is a wave node (1.6 m).
// Solver buffers are signed micrometres. The GPU gets tenths of a mm and
// vertical speed in mm/s. Nothing about the field depends on the viewer.
global waveNow=0;
global wavePrev=0;
global waveLoss=0;
global wavePixels=0;
global wavePeak=0;
global waveActive=0;
global waveRevision=0;
fn waveData(){return wavePixels;}
fn waveVersion(){return waveRevision;}
fn waveOn(){return wavePeak>0;}
fn resetGroundMotion(){
    let count=129*129;
    if !waveNow {
        waveNow=alloc(count*8);wavePrev=alloc(count*8);
        wavePixels=alloc(count*4);waveLoss=alloc(count);
        let j=0;
        while j<129 {
            let i=0;
            while i<129 {
                // A lossy outer strip absorbs returning waves at the map edge.
                let margin=game_min(game_min(i,128-i),game_min(j,128-j));
                store8(waveLoss+i+129*j,241-2*game_max(0,9-margin)*game_max(0,9-margin));
                i=i+1;
            }
            j=j+1;
        }
    }
    gr_zero(waveNow,count*8);gr_zero(wavePrev,count*8);gr_zero(wavePixels,count*4);
    waveActive=0;wavePeak=0;waveRevision=waveRevision+1;
}
// Inject a downward change of momentum into a smooth patch. Editing
// previous displacement changes velocity without moving distant nodes.
fn kickGround(x,z,spread,speed){
    if speed<=0 || !waveNow {return 0;}
    let a=x+102400;let b=z+92400;
    let r=game_clamp(spread,2350,8000);let r2=r*r;
    let x0=game_max(1,(a-r)/1600);let x1=game_min(127,(a+r)/1600);
    let z0=game_max(1,(b-r)/1600);let z1=game_min(127,(b+r)/1600);
    let j=z0;
    while j<=z1 {
        let i=x0;let v=j*1600-b;
        while i<=x1 {
            let u=i*1600-a;let gap=r2-u*u-v*v;
            if gap>0 {
                let k=(i+j*129)*8;
                let weight=gap*1000/r2;
                let impulse=speed*weight*weight/60000;
                let value=load64(wavePrev+k)+impulse;
                store64(wavePrev+k,game_min(value,load64(waveNow+k)+125000));
                waveActive=1;
            }
            i=i+1;
        }
        j=j+1;
    }
}
// 60 Hz damped wave equation with a nine-point Laplacian and a gentle
// restoring force from the substrate. Courant number squared = 3/8.
// A stationary field costs nothing and the last sub-mm tail clears exactly.
fn stepGround(){
    if !waveActive {return 0;}
    let peak=0;let moving=0;let j=1;
    while j<128 {
        let index=j*129+1;let end=index+127;
        while index<end {
            let p=waveNow+index*8;let q=wavePrev+index*8;
            let h=load64(p);let before=load64(q);
            let near=load64(p-8)+load64(p+8)+load64(p-1032)+load64(p+1032);
            let diag=load64(p-1040)+load64(p-1024)+load64(p+1024)+load64(p+1040);
            let accel=(near*4+diag-20*h)/16-h/24;
            let next=game_clamp(h+accel+(h-before)*load8(waveLoss+index)/256,-135000,135000);
            store64(q,next);
            // After a node crosses zero, clear its last nonzero speed too.
            if next || h || before {
                peak=game_max(peak,game_abs(next));
                moving=game_max(moving,game_abs(next-h));
                game_short(wavePixels+index*4,next/100);
                game_short(wavePixels+index*4+2,(next-h)*60/1000);
            }
            index=index+1;
        }
        j=j+1;
    }
    let old=waveNow;waveNow=wavePrev;wavePrev=old;
    waveRevision=waveRevision+1;wavePeak=(peak+999)/1000;
    if peak<420 && moving<200 {
        gr_zero(wavePixels,129*129*4);gr_zero(waveNow,129*129*8);gr_zero(wavePrev,129*129*8);
        waveActive=0;wavePeak=0;
    }
    return wavePeak;
}
// Same diagonal as the fine terrain. The two grids coincide at every
// eighth vertex so each rendered triangle also lies on the collision field.
fn sampleGroundWave(x,z,channel){
    if !wavePeak {return 0;}
    let a=x+102400;let b=z+92400;
    if a<0 || b<0 || a>=204800 || b>=204800 {return 0;}
    let i=soilIndex(a)>>3;let j=soilIndex(b)>>3;
    let c=wavePixels+4*(i+129*j)+channel;
    let u=a-1600*i;let v=b-1600*j;
    if u+v<=1600 {
        return (sa_s16(c)*(1600-u-v)+sa_s16(c+4)*u+sa_s16(c+516)*v)/1600;
    }
    return (sa_s16(c+520)*(u+v-1600)+sa_s16(c+516)*(1600-u)+sa_s16(c+4)*(1600-v))/1600;
}
fn groundOffset(x,z){return sampleGroundWave(x,z,0)/10;}
fn groundVelocity(x,z){return sampleGroundWave(x,z,2);}
