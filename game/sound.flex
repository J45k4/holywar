import "cannon.flex";
import "machine.flex";

// Synthesized effects and short mono samples share the spatial mixer.
// An independent stereo rain bed is added to each block.
global mixer=0;
global pcm=0;
global clips=0;
global airLeft=0;
global airRight=0;
global wind=0;
global gust=0;
global soundTime=0;
global rainSeed=13;
global lastMud=-100;
global lastLeft=-100;
global lastRight=-100;

fn transient(kind,n) {
    let wave=alloc(n*2);
    let time=0;let noise=0;let bass=0;let phase=0;
    while time<n {
        let hiss=as_noise();
        noise=noise+(hiss-noise)/3;
        bass=bass+(noise-bass)/20;
        let t=time;let level=0;
        if kind==1 {
            phase=phase+as_step(61+as_decay(t,950)/4);
            level=(hiss*as_decay(t,420)+noise*as_decay(t,1500)+
                as_sin(phase)*as_decay(t,2600)/2+bass*as_decay(t,9000)*2)/1000;
            if t>1100 {level=level+hiss*as_decay(t-1100,410)/4400;}
        }else if kind==3 {
            t=t%2370;
            level=(hiss-noise+as_sin(t*as_step(1893))/3)*as_decay(t,720)/1800;
            if t>850 {level=level+(hiss-noise)*as_decay(t-850,260)/3400;}
        }else if kind==4 {
            level=(noise*as_decay(t,n)+bass*6*as_decay(t,2600))/1300;
        }else if kind==5 {
            level=(as_sin(t*as_step(2060))+as_sin(t*as_step(2820))+noise)*as_decay(t,n)/3600;
        }else if kind==6 {
            phase=phase+as_step(34+as_decay(t,3000)/8);
            level=(bass*4*as_decay(t,n)+noise*as_decay(t,5200)+as_sin(phase)*as_decay(t,8400)/2)/1000;
        }else {
            t=t%3100;
            level=(as_sin(t*as_step(740))+as_sin(t*as_step(1480))/3)*as_decay(t,2900)/2200;
        }
        game_short(wave+time*2,as_limit(level));time=time+1;
    }
    store64(clips+kind*8,sa_clip(wave,n,24000,-1));
}
fn initSound(data,bytes) {
    if mixer {return 1;}
    // Keep the WAVE resident. All seven one-shots borrow slices of its PCM
    // data, so a busy volley needs no allocation or decoding.
    let bank=sa_wav(data,bytes,-1);
    if !bank || load64(bank+16)!=24000 || load64(bank+8)!=54000 {return 0;}
    as_audio_init(24000);mixer=sa_create(24000,32);pcm=alloc(4096*4);clips=alloc(19*8);
    let i=0;
    // Three 250 ms wet strikes, three 250 ms flybys, one 750 ms wreck splash.
    while i<7 {
        let length=6000;if i==6 {length=18000;}
        store64(clips+(8+i)*8,sa_clip(load64(bank)+i*12000,length,24000,-1));
        i=i+1;
    }
    // Keep Flexscript's normal speed of sound (343 m/s) for all world emitters.
    if !sa_propagation(mixer,sa_sound_speed(mixer),768) {return 0;}
    transient(1,9000);transient(3,4740);transient(4,4100);
    transient(5,2100);transient(6,23800);transient(7,6200);
    initCannons();
    sa_range(mixer,16000,160000);sa_room(mixer,150,430);listen();
    return 1;
}
fn resetSound() {
    if mixer {sa_reset(mixer);}
    powered=0;resetHearing();
    lastMud=-100;lastLeft=-100;lastRight=-100;
    return 0;
}
fn listen() {
    if mixer {sa_listener(mixer,game_x(sight),game_y(sight),game_z(sight),game_freecam_yaw(sight));}
    return 0;
}
fn localSound(kind,gain,rate) {
    if !mixer || silent {return 0;}
    return sa_play(mixer,load64(clips+kind*8),game_x(sight),game_y(sight),game_z(sight),gain,rate,9);
}
fn worldSound(kind,at,gain,rate) {
    if !mixer || silent {return 0;}
    let priority=kind;
    if kind>=8 {priority=6;}
    return sa_emit_at(mixer,load64(clips+kind*8),at,gain,rate,priority);
}
fn earthStrike(at,d,tracer) {
    if !mixer || silent {return 0;}
    if d>=23100 {return 0;}
    let clip=8+sa_random(mixer,3);
    if !tracer {return worldSound(clip,at,274-d/100,1320+sa_random(mixer,280));}
    // Keep individual splats in a continuous burst, with room in the mix
    // for the next flyby. All contacts still have their own point of origin.
    let gain=game_max(45,725-d/34);
    if tick-lastMud<5 {gain=gain*(370+sa_random(mixer,500))/1000;}
    lastMud=tick;
    return worldSound(clip,at,gain,801+sa_random(mixer,437));
}
fn flybySound(at,d) {
    if !mixer || silent || d>=9000 {return 0;}
    // A rapid stream on one side must leave room for an answering pass on
    // the other. The mixer takes care of distance, head rotation and delay.
    let a=game_freecam_yaw(sight);
    let side=(game_x(at)-game_x(sight))*fixed3_cos(a)+(game_z(at)-game_z(sight))*fixed3_sin(a);
    if side<0 {
        if tick-lastLeft<6 {return 0;}
        lastLeft=tick;
    }else{
        if tick-lastRight<6 {return 0;}
        lastRight=tick;
    }
    let clip=load64(clips+(11+sa_random(mixer,3))*8);
    let rate=878+sa_random(mixer,275);
    return sa_emit_at(mixer,clip,at,(9000-d)/7,rate,7);
}
fn weatherNoise() {rainSeed=rainSeed*6364136223846793005+1442695040888963407;return rainSeed>>48;}
fn soundBlock(frames) {
    if !mixer || frames<1 || frames>4096 {return 0;}
    if silent || state==PAUSE || state==TITLE {return gr_zero(pcm,frames*4);}
    sa_mix(mixer,pcm,frames);
    let i=0;
    while i<frames {
        let left=weatherNoise();let right=weatherNoise();
        airLeft=airLeft+(left-airLeft)/5;airRight=airRight+(right-airRight)/5;
        wind=wind+(airLeft+airRight-wind)/140;
        gust=gust+(wind-gust)/900;
        let p=pcm+i*4;
        let bed=wind/3+gust/2;
        pressureMix(p,sa_s16(p)+bed+airLeft/14+left/74,
                      sa_s16(p+2)+bed+airRight/14+right/74);
        i=i+1;
    }
    soundTime=soundTime+frames;return pcm;
}
