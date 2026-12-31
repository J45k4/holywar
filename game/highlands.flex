// The landing ground has 20 cm cells for shell impacts. The countryside
// uses the same triangle diagonal at 1.6 m spacing. Four 51.2 m tiles
// fit each edge of the landing ground exactly. Both surfaces meet at zero.
global highlands=0;
global hillRevision=0;
global hillPitch=1600;
global summit=390000;

fn hillData(){return highlands;}
fn hillVersion(){return hillRevision;}
fn hillAddress(i,j){return highlands+4*(i+1025*j);}
fn hillHeight(x,z){
    let a=x+819200;let b=z+809200;
    if a<0 || b<0 || a>=1638400 || b>=1638400 {return 0;}
    let i=a/hillPitch;let j=b/hillPitch;
    let node=hillAddress(i,j);
    let s=a-i*hillPitch;let t=b-j*hillPitch;
    if s+t<=hillPitch {
        return (sa_s16(node)*(hillPitch-s-t)+sa_s16(node+4)*s+sa_s16(node+4100)*t)/hillPitch;
    }
    return (sa_s16(node+4104)*(s+t-hillPitch)+sa_s16(node+4100)*(hillPitch-s)+sa_s16(node+4)*(hillPitch-t))/hillPitch;
}

// Seeded relief in road coordinates. The route can point in any direction
// after the wreck settles, without turning the terrain grid or the craters.
fn hillSample(i,j){
    let n=(i*7351+j*17839+i*j*37)*1103515245;
    return ((n^(n>>15))&2047)-1024;
}
fn hillNoise(u,v,span){
    let i=u/span;let j=v/span;
    let t=easeFlight(u-i*span,span);let s=easeFlight(v-j*span,span);
    let a=gaitMix(hillSample(i,j),hillSample(i+1,j),t);
    let b=gaitMix(hillSample(i,j+1),hillSample(i+1,j+1),t);
    return gaitMix(a,b,s);
}
fn hillNode(u,v,edge){
    let side=game_abs(u);
    // Offset to positive coordinates for floor division. Broad folds
    // flank the valley. Smaller banks and hummocks break up the route.
    let x=u+467100;
    let broad=hillNoise(x,v,61400);
    let bend=hillNoise(x+v/5,v,23500);
    let hummock=hillNoise(x,v+u/7+64000,7900);
    let grit=hillNoise(x+v/3,v,3560);
    let shoulder=easeFlight(side-15500,98500);
    let roll=3310+3*broad+7*bend/6+3*hummock/7+grit/7;
    let hills=roll+shoulder*(11600+7*broad+3*bend)/1000;
    // A broad ridge gives way to open country. From 82 m short of
    // the swordsmen the skyline stays clear across the whole front.
    // Keep shallow dips for runoff without banking up behind the army.
    let crest=summit+u/23+2*bend;
    let rise=easeFlight(v-crest+87000,87000);
    let fall=easeFlight(v-crest,48500);
    let ridge=rise-fall;
    let transition=easeFlight(v-summit+106000,96000);
    let plain=520+broad/7+bend/9+hummock/19+grit/38;
    let lip=(19100+broad+2*hummock/5)*ridge/1000;
    let land=gaitMix(hills,plain+lip,transition);
    // Flatten only the footing of the five front fighters. Under the
    // distant companies the field undulates by a few centimetres.
    let front=easeFlight(v-lineDistance+31200,24800);
    land=gaitMix(land,520+(land-520)/4,front);
    let flat=easeFlight(16500-side,9400)*easeFlight(17700-game_abs(v-lineDistance),10100)/1000;
    land=gaitMix(land,520,flat);
    let fade=game_min(easeFlight(edge,32600),easeFlight(352000-side,62000));
    fade=game_min(fade,game_min(easeFlight(v-12000,47500),easeFlight(782000-v,72900)));
    return game_clamp(land,-920,30400)*fade/1000;
}
// Spread the work over the start of the post-blast turn. Publish one
// complete elevation map to both renderers before the squad sets off.
fn buildHighlands(first,end){
    if !first {gr_zero(highlands,1025*4100);}
    let j=first;
    while j<end {
        let z=(j-512)*hillPitch+10000;
        let dz=z-game_z(marchOrigin);
        let i=0;
        while i<=1024 {
            let x=(i-512)*hillPitch;let dx=x-game_x(marchOrigin);
            let u=(dx*roadCos+dz*roadSin)/1000000;
            let v=(dx*roadSin-dz*roadCos)/1000000;
            let edge=game_max(game_abs(x),game_abs(z-10000))-102400;
            if edge>0 && v>12000 && v<782000 && game_abs(u)<352000 {
                game_short(hillAddress(i,j),hillNode(u,v,edge));
            }
            i=i+1;
        }
        j=j+1;
    }
}
// Wrecks can fly beyond the fine collision grid before the turn.
// Preserve the original plain under each swept footprint and blend
// back into the hillside outside it. Never move a settled rigid body.
fn clearDebrisField(){
    let i=0;
    while i<rigidCount {
        let id=rigidId(i);let a=section(id);let velocity=wreckBody(id)+64;
        let ms=timeToPlain(id)+1500;
        let dx=game_ph_mm(game_x(velocity))*ms/1000;
        let dz=game_ph_mm(game_z(velocity))*ms/1000;
        let x=game_x(a)+dx/2;let z=game_z(a)+dz/2;
        let r=load64(cell(id)+104)+fixed3_root(dx*dx+dz*dz)/2+6400;
        let reach=r+23600;
        if game_max(game_abs(x),game_abs(z-10000))+reach>102400 {
            let j=game_max(0,(z+809200-reach)/hillPitch);
            let stop=game_min(1024,(z+809200+reach)/hillPitch);
            while j<=stop {
                let v=(j-512)*hillPitch+10000-z;
                let k=game_max(0,(x+819200-reach)/hillPitch);
                let last=game_min(1024,(x+819200+reach)/hillPitch);
                while k<=last {
                    let p=hillAddress(k,j);let h=sa_s16(p);
                    if h {
                        let u=(k-512)*hillPitch-x;
                        let fade=easeFlight(fixed3_root(u*u+v*v)-r,23600);
                        game_short(p,h*fade/1000);
                    }
                    k=k+1;
                }
                j=j+1;
            }
        }
        i=i+1;
    }
    hillRevision=hillRevision+1;
}
