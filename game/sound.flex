import "cannon.flex";
import "breach_sound.flex";
import "machine.flex";
import "helmet.flex";

// Synthesized effects and short mono samples share the spatial mixer.
// An independent stereo rain bed is added to each block.
global exterior=0;
global spectator=0;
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
global gripVoice=0;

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
// A motor ignition, a dispersive field crack and the longer, low-pressure
// impact in the mud. Generate once, then emit from each contact in space.
fn airEffects(){
    let launchWave=alloc(28800);let deflectWave=alloc(43200);let slam=alloc(56400);
    let low=0;let body=0;let hiss=0;let freq=0;let ring=0;let boom=0;
    let t=0;
    while t<28200 {
        let n=as_noise();
        hiss=hiss+(n-hiss)/3;body=body+(hiss-body)/12;low=low+(body-low)/16;
        if t<14400 {
            let whoosh=body*6+(hiss-body)*2+(n-hiss)/5;
            let rise=game_min(1000,t*3);
            let jet=whoosh*rise*as_decay(t,14400)/1000000+low*9*as_decay(t,4600)/1000;
            game_short(launchWave+t*2,as_limit(jet));
        }
        if t<21600 {
            freq=freq+as_step(92+as_decay(t,4800)*2+as_decay(t,15400)/2+body/218);
            ring=ring+as_step(183+as_decay(t,5350)/2+as_decay(t,19000)/6);
            let arc=as_sin(freq)+as_sin(freq*143/100)/2;
            let clang=(arc*as_decay(t,8500)/2+as_sin(ring)*as_decay(t,21000)/2)/1000;
            let snap=(n+3*hiss)*as_decay(t,2000)/1000+body*5*as_decay(t,10400)/1000;
            game_short(deflectWave+t*2,as_limit((clang+snap)*game_min(60,t)/60));
        }
        boom=boom+as_step(44+as_decay(t,2030)/4+as_decay(t,16300)/25);
        let hit=(hiss*3+n/3)*as_decay(t,3500)/1000;
        let tail=low*14*as_decay(t,28200)/1000+body*4*as_decay(t,18200)/1000;
        let front=as_sin(boom)*as_decay(t,11600)/680;
        game_short(slam+t*2,as_limit((hit+tail+front)*game_min(35,t)/35));
        t=t+1;
    }
    store64(clips+23*8,sa_clip(launchWave,14400,24000,-1));
    store64(clips+24*8,sa_clip(deflectWave,21600,24000,-1));
    store64(clips+25*8,sa_clip(slam,28200,24000,-1));
}
// A rising coil whine, then a short electrical snap over a pulsing,
// low discharge. The shield's own dispersive crack travels separately.
fn breakerSounds(){
    let up=alloc(14400*2);let arc=alloc(19200*2);
    let whine=0;let bass=0;let buzz=0;let noise=0;let body=0;
    let seed=42739;let t=0;
    while t<19200 {
        seed=seed*6364136223846793005+1442695040888963407;
        let n=seed>>48;
        noise=noise+(n-noise)/3;body=body+(noise-body)/15;
        if t<14400 {
            let rise=t*t/207360;
            whine=whine+as_step(114+rise+body/190);
            let coil=as_sin(whine)/4+as_sin(whine*207/100)/7+noise/3;
            game_short(up+2*t,as_limit(coil*rise*game_min(300,14400-t)/300000));
        }
        bass=bass+as_step(62+as_decay(t,3400)/6+body/320);
        buzz=buzz+as_step(175+as_decay(t,18100)/3+body/93);
        let chop=780+as_sin(as_step(29)*t)/154;
        let core=as_sin(bass)/4+as_sin(buzz+body*180000)/7+noise/2+body*2;
        let crack=(n+noise+body*3)*as_decay(t,3300)/1000;
        let level=crack+core*chop*game_min(3000,19200-t)/3000000;
        game_short(arc+2*t,as_limit(level*game_min(t,28)/28));
        t=t+1;
    }
    store64(clips+42*8,sa_clip(up,14400,24000,-1));
    store64(clips+43*8,sa_clip(arc,19200,24000,-1));
}
fn initSound(data,bytes) {
    if mixer {return 1;}
    // Keep the WAVE resident. All seven one-shots borrow slices of its PCM
    // data, so a busy volley needs no allocation or decoding.
    let bank=sa_wav(data,bytes,-1);
    if !bank || load64(bank+16)!=24000 || load64(bank+8)!=54000 {return 0;}
    as_audio_init(24000);mixer=sa_create(24000,32);pcm=alloc(4096*4);clips=gr_zero(alloc(44*8),44*8);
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
    initCannons();airEffects();initBreachSound();breakerSounds();
    sa_range(mixer,16000,160000);sa_room(mixer,150,430);listen();
    return 1;
}
// A damped snap for abrupt stops and continuous stick-slip vibration
// conducted back through the hilt. Keep the pressure sound on its own
// voice so it releases immediately if the point slips off the guard.
fn contactSounds(){
    let snap=alloc(10800*2);let strain=alloc(36000*2);
    let seed=90317;let wet=0;let low=0;let sub=0;let grain=0;
    let phase=0;let bass=0;let hiss=0;let t=0;
    while t<36000 {
        seed=seed*6364136223846793005+1442695040888963407;
        let n=seed>>48;
        wet=wet+(n-wet)/3;low=low+(wet-low)/11;sub=sub+(low-sub)/45;
        phase=phase+as_step(73+low/451+sub/131);
        if game_abs(n)>32710 {grain=1000;}
        grain=grain*94/100;
        let scrape=(wet-low)*(107+grain)/1000+(n-wet)*grain/2400;
        let vibration=as_sin(phase+sub*30000)/5+as_sin(phase*203/100)/13;
        let bend=vibration+scrape+low/2+sub*2;
        game_short(strain+2*t,as_limit(bend*game_min(300,t)/300));
        if t<10800 {
            bass=bass+as_step(47+as_decay(t,3070)/7+low/919);
            hiss=hiss+as_step(1550+low/19);
            let edge=(wet-low+n/3+as_sin(hiss)/4)*as_decay(t,1650);
            let thud=(sub*7+as_sin(bass)*2/3)*as_decay(t,8130);
            let tail=(low*3+wet/2)*as_decay(t,10800);
            game_short(snap+t*2,as_limit((edge+thud/2+tail/2)*game_min(38,t)/66000));
        }
        t=t+1;
    }
    store64(clips+38*8,sa_clip(snap,10800,24000,-1));
    store64(clips+39*8,sa_clip(strain,36000,24000,-1));
    if helmetBank {
        store64(clips+40*8,sa_clip(helmetBank+180000*2,24000,24000,-1));
        store64(clips+41*8,sa_clip(helmetBank+156000*2,12000,24000,-1));
    }
}
fn bladeSound(){
    if !mixer {return 0;}
    if !bladeTravel || breached || silent || state!=LIVE {
        if gripVoice {sa_stop(mixer,gripVoice,22);gripVoice=0;}
        return 0;
    }
    if bladeTravel==1 {worldSound(38,knifePoint,109,1120);localSound(41,86,855);}
    // The local vibration grows faster as more of the blade gets in.
    let amount=easeFlight(bladeTravel,thrustTicks);
    let level=116+amount*281/1000;let rate=685+amount*603/1000;
    if !sa_update(mixer,gripVoice,game_x(sight),game_y(sight),game_z(sight),level,rate) {
        gripVoice=localSound(39,level,rate);
    }
}
// Durations in quarter seconds, in the same order as tools/blade_sound.py.
fn initBlades(data,bytes){
    if !mixer {return 0;}
    let bank=sa_wav(data,bytes,-1);
    if !bank || load64(bank+16)!=24000 || load64(bank+8)!=318000 {return 0;}
    contactSounds();
    let samples=load64(bank);let i=26;
    while i<38 {
        let length=4;
        if i==26 {length=19;}
        if i==27 || i==28 {length=6;}
        if i==29 || i>=32 {length=2;}
        length=length*6000;
        // The two field takes include a short lead-in. Put the attack
        // on the simulation contact, before propagation to the listener.
        let skip=0;
        if i==30 {skip=1220;}else if i==31 {skip=2320;}
        store64(clips+i*8,sa_clip(samples+2*skip,length-skip,24000,-1));
        samples=samples+length*2;i=i+1;
    }
    return 1;
}
fn resetSound() {
    if mixer {sa_reset(mixer);}
    gripVoice=0;powered=0;engineLoop=0;alarmLoop=0;resetHearing();clearHelmetAudio();
    lastMud=-1000;lastLeft=-1000;lastRight=-1000;
    return 0;
}
fn listenerPoint(){if spectator {return spectator;}return sight;}
fn listen() {
    let at=listenerPoint();
    if mixer {sa_listener(mixer,game_x(at),game_y(at),game_z(at),game_freecam_yaw(at));}
    return 0;
}
fn localSound(kind,gain,rate) {
    if !mixer || silent {return 0;}
    return sa_play(mixer,load64(clips+kind*8),game_x(sight),game_y(sight),game_z(sight),gain,rate,9);
}
// Cabin sounds are in the listener's moving frame. For shots outside,
// translate the source down by the actual height of the deck at emission.
fn exteriorSound(p){
    if !aboard || flight>=touchdown {return p;}
    if !exterior {exterior=alloc(24);}
    game_vector(exterior,game_x(p),game_y(p)-approachHeight(tick),game_z(p));
    if distance(exterior,sight)>=160000 {return 0;}
    return exterior;
}
fn worldSound(kind,at,gain,rate) {
    if !mixer || silent {return 0;}
    let priority=kind;
    if kind>=8 {priority=6;}
    // Distant air support belongs with the background gun reports.
    // Keep an explosion in the player's immediate vicinity at full gain.
    if kind>=23 && (kind!=25 || distance(at,sight)>12000) {priority=4;}
    // A distant wreck can keep striking the ground through a whole pass.
    // Let its thumps recede with the barrage as the pressure front arrives.
    if (kind==6 || kind==14) && distance(at,sight)>23000 {priority=4;}
    if aboard && at!=hullEmitter {
        at=exteriorSound(at);if !at {return 0;}
        priority=4;
    }
    return sa_emit_at(mixer,load64(clips+kind*8),at,gain,rate,priority);
}
fn earthStrike(at,d,tracer) {
    if !mixer || silent {return 0;}
    if d>=23100 {return 0;}
    let clip=8+sa_random(mixer,3);
    if !tracer {return worldSound(clip,at,274-d/100,1320+sa_random(mixer,280));}
    // Keep individual splats in a continuous burst, with room in the mix
    // for the next flyby. All contacts still have their own point of origin.
    // Give the nearby splash the same nine-metre foreground as its
    // passing shell. Keep the distant impact bed at the original level.
    let gain=game_max(45,725-d/34)+game_max(0,9000-d)/12;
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
    return sa_emit_at(mixer,clip,at,(9000-d)/6,rate,7);
}
fn weatherNoise() {rainSeed=rainSeed*6364136223846793005+1442695040888963407;return rainSeed>>48;}
fn soundBlock(frames) {
    if !mixer || frames<1 || frames>4096 {return 0;}
    if silent || state==PAUSE || state==TITLE {return gr_zero(pcm,frames*4);}
    sa_mix(mixer,pcm,frames);
    if aboard && !door {return pcm;}
    // After the last heavy landings leave only fine rain, close steps
    // and the unattenuated squad net. The wreck still makes local sounds.
    let rain=1000;
    if blastTicks && !caught && trackCollapse==1 {rain=1000-easeFlight(age-318,169)*85/100;}
    let i=0;
    while i<frames {
        let left=weatherNoise();let right=weatherNoise();
        airLeft=airLeft+(left-airLeft)/5;airRight=airRight+(right-airRight)/5;
        wind=wind+(airLeft+airRight-wind)/140;
        gust=gust+(wind-gust)/900;
        let p=pcm+i*4;
        let bed=wind/3+gust/2;
        let l=bed+airLeft/14+left/74;let r=bed+airRight/14+right/74;
        if aboard {l=l*door/1000;r=r*door/1000;}
        if rain<1000 {l=l*rain/1000;r=r*rain/1000;}
        pressureMix(p,sa_s16(p)+l,sa_s16(p+2)+r);
        if helmetBank {helmetMix(p);}
        i=i+1;
    }
    soundTime=soundTime+frames;return pcm;
}
