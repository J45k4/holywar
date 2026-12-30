// Fixed 24 kHz effects, generated once alongside the other ship sounds.
global alarmLoop=0;
global alarmClip=0;
global punctureClip=0;
fn initBreachSound(){
    // Two short, rising sweeps from the overhead warning horn. The lamp
    // uses this same 48-tick cycle, including the gap after the second call.
    let horn=alloc(19200*2);let phase=0;let reed=0;let t=0;
    while t<19200 {
        let age=t%6400;
        let gate=game_clamp(game_min(age*4,(4840-age)*2),0,1000);
        if t>=12800 {gate=0;}
        let hz=587+game_min(262,age/14);
        phase=phase+as_step(hz);
        reed=reed+as_step(hz+13);
        let tone=as_sin(phase)*4+as_sin(reed)+as_sin(phase*2)/2+as_sin(phase*3)/3;
        game_short(horn+t*2,as_limit(tone*gate/7500));
        t=t+1;
    }
    alarmClip=sa_clip(horn,19200,24000,0);
    // A close double crack followed by the short ring of torn metal.
    let hit=alloc(8640*2);let ring=0;let low=0;
    t=0;
    while t<8640 {
        let n=as_noise();low=low+(n-low)/8;
        let front=as_decay(t,468);
        if t>=321 {front=front+as_decay(t-321,754)/2;}
        ring=ring+as_step(194+as_decay(t,690)/3);
        let plate=as_sin(ring)+as_sin(as_step(473)*t)/2+as_sin(as_step(1087)*t)/3;
        let dust=as_sin(as_step(3126)*t)/4+(n-low)/2;
        let level=front*(n*2+low*3)+(plate+low*3)*as_decay(t,8640)/2+dust*as_decay(t,2870);
        game_short(hit+t*2,as_limit(level*game_min(t,20)/20000));
        t=t+1;
    }
    punctureClip=sa_clip(hit,8640,24000,-1);
}
fn updateAlarm(){
    let i=shipCount-1;
    if !breachCount(i) || flight>=hatchRelease {
        if alarmLoop {sa_stop(mixer,alarmLoop,125);alarmLoop=0;}
        return 0;
    }
    let elapsed=tick-load64(breach(i,0)+48)-6;
    if elapsed<0 {return 0;}
    if !alarmLoop || !sa_voice(mixer,alarmLoop) {
        alarmLoop=sa_play(mixer,alarmClip,0,2530,62000,372,1000,9);
        if alarmLoop {
            sa_radius(mixer,alarmLoop,3200);
            // Muting must not restart the warning pattern out of sync.
            store64(sa_voice(mixer,alarmLoop)+SA_POS,(elapsed%48)*400*65536);
        }
    }
}
