// The hull and swivel sounds share the same propagation field as the guns.
// The loop follows the core near the lower tip. A swivel chirp instead
// leaves its own pivot at the instant a new sweep begins.
global core=0;
global motor=0;
global bellow=0;
global powered=0;
global crossed=0;

fn initMachine(data,bytes){
    if !mixer {return 0;}
    let bank=sa_wav(data,bytes,-1);
    if !bank || load64(bank+16)!=24000 || load64(bank+8)!=288000 {return 0;}
    let p=load64(bank);
    store64(clips+15*8,sa_clip(p,72000,24000,-1));
    store64(clips+16*8,sa_clip(p+72000*2,36000,24000,-1));
    store64(clips+17*8,sa_clip(p+108000*2,96000,24000,0));
    store64(clips+18*8,sa_clip(p+204000*2,84000,24000,-1));
    core=alloc(24);
    motor=sa_emitter(mixer,load64(clips+17*8),core,388,987,6);
    bellow=sa_emitter(mixer,load64(clips+15*8),core,1150,1150,6);
    return motor && bellow;
}
fn startMachine(wake){
    if !motor || silent || collapsed || state!=LIVE {return 0;}
    game_vector(core,spireX,altitude+2300,spireZ);
    powered=1;crossed=spireDistance()<fieldRadius;
    sa_emit(motor);
    if wake {sa_emit(bellow);}
}
fn turnMachine(i){
    if powered {worldSound(16,gunPos(i),740,985+(i*79)%195);}
}
fn runMachine(){
    if !powered {return 0;}
    game_vector(core,spireX,altitude+2300,spireZ);
    // Let a nearby burst cut through the central roar. The wave's position
    // and pitch are preserved while the mixer's gain ramps follow pressure.
    let level=game_max(100,1000-pressure*5/4);
    let call=sa_emitter_voice(bellow);
    if call {sa_update(mixer,call,spireX,game_y(core),spireZ,1150*level/1000,1150);}
    let voice=sa_emitter_voice(motor);
    if voice {
        let surge=fixed3_sin(tick*757)*24/1000000;
        sa_update(mixer,voice,spireX,game_y(core),spireZ,388*level/1000,987+surge+planting);
    }
    if !crossed && spireDistance()<=fieldRadius {
        crossed=1;worldSound(15,core,680,850);
    }
}
fn stopMachine(){
    if !powered {return 0;}
    powered=0;sa_emit_stop(motor,240);
    worldSound(18,core,1220,910);
}
