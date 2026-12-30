// The pulse trains run on the 24 kHz sample clock. A salvo can span many
// mixer blocks, including the short spaces between visible tracers.
global cannonEmitters=0;
global reports=0;

// Damped band-pass. Each pressure front rings through the same two bands.
fn cannonBand(p,x,k,damping) {
    let band=load64(p);let low=load64(p+8)+k*band/65536;
    band=band+k*(x-low-band*damping/1000)/65536;
    store64(p,band);store64(p+8,low);
    return band;
}
fn initCannons() {
    let n=42000;let wave=alloc(n*2);
    let filter=gr_zero(alloc(64),64);
    let chest=as_svf(318);let edge=as_svf(568);
    let crack=0;let roll=0;let cycle=0;let push=0;let step=0;
    let t=0;
    while t<n {
        // The first arrival is an irregular tearing crack. Accelerating,
        // uneven impulses excite a pair of resonances and scatter in the rain.
        let noise=as_noise();
        if crack<=0 {
            cycle=24000/(52+game_min(43,t/236))+as_random(25)-12;
            crack=cycle;push=64+as_random(52);
        }
        let age=cycle-crack;crack=crack-1;
        let shock=as_decay(age,44)*push+noise*(285+as_decay(age,176))/1000;
        let rip=cannonBand(filter,shock,chest,440)/2+cannonBand(filter+16,shock,edge,320);
        rip=as_limit(rip*2)+noise*as_decay(age,44)/2900;

        // A lower, more coherent pressure wave catches up, sweeping from
        // 64 to 100 Hz. The short positive front has a longer rarefaction.
        let u=game_max(0,t-9600);
        if u>0 && roll<=0 {
            let hz=100000-36*as_decay(u,5100)-game_max(0,u-9700)/3;
            step=24000000/hz+as_random(11)-5;roll=step;
        }
        let q=step-roll;
        let growl=0;
        if u>0 {
            let front=as_decay(q,42);
            let blast=front*128-as_decay(q,172)*32+noise*(390+front)/1000;
            let phase=q*4294967296/step;
            growl=as_limit(blast+as_sin(phase+800000000)/3+
                cannonBand(filter+32,blast,edge,730)*3/4);
            roll=roll-1;
        }
        let body=game_min(1150,u/3);
        let snap=game_clamp(1000-(t-11100)/4,205,1000);
        let level=as_lp(filter,6,(rip*snap+growl*body)/1000,2600);
        level=as_lp(filter,7,level,2400);
        let tail=game_clamp(1000-(t-19800)/4,135,1000);
        let fade=game_min(1000,game_min(t*10,(n-t)*6));
        game_short(wave+t*2,as_limit(level*tail*fade/1000000));
        t=t+1;
    }
    let loop=sa_clip(wave,n,24000,0);
    cannonEmitters=alloc(40);reports=alloc(5*24);
    let i=0;
    while i<5 {
        store64(cannonEmitters+i*8,sa_emitter(mixer,loop,reports+24*i,1000-i*118,975+i*15,5));
        i=i+1;
    }
}
fn cannonShot(i) {
    if !mixer || silent || state!=LIVE {return 0;}
    // Renew the same voice across short gaps in the stream of tracers.
    let source=exteriorSound(muzzle(i));if !source {return 0;}
    gr_copy(reports+i*24,source,24);
    return sa_emit_for(load64(cannonEmitters+i*8),100,55);
}
// Give the barrage a shared level budget. Leave local feedback, incoming
// impacts and the charge countdown above the bed of overlapping reports.
fn balanceCannons() {
    if !mixer || silent {return 0;}
    let i=0;let voices=0;
    while i<5 {
        let voice=sa_emitter_voice(load64(cannonEmitters+i*8));
        if voice {
            voices=voices+1;
            sa_occlude(mixer,voice,aboard*(1000-door)*73/100);
        }
        i=i+1;
    }
    let gain=game_min(1000,1180/game_max(1,voices));
    // A close pass needs room for its stereo flybys and wet impacts.
    // Duck the distant reports, jets and rockets as pressure builds.
    gain=game_min(gain,game_max(125,1000-pressure*2));
    if planting || fuse {gain=gain*2/3;}
    // The sealed hull filters the barrage until the doors part. Hull
    // strikes and the engine are in the cabin and stay at full level.
    if aboard {gain=gain*(390+door*61/100)/1000;}
    sa_duck(mixer,6,gain);
}
