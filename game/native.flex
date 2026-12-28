import "native_gl.flex";
import "window.flex";
import "replay.flex";

fn number(p) {
    let v=0;
    while load8(p)>=48 && load8(p)<=57 && v<100000 {v=v*10+load8(p)-48;p=p+1;}
    return v;
}
fn recordBytes(fd,p,n) {
    while n>0 {
        let count=syscall(1,fd,p,n,0,0,0);
        if count<=0 {return 0;}
        n=n-count;p=p+count;
    }
    return 1;
}
fn capture(argc,argv,record) {
    let w=1920;let h=1080;let count=16;let name="clean";let path="view/encounter.png";
    if argc>=3 {path=load64(argv+16);}
    if argc>=4 {name=load64(argv+24);}
    if argc>=5 {count=number(load64(argv+32));}
    if argc>=7 {w=number(load64(argv+40));h=number(load64(argv+48));}
    if record {
        w=1600;h=900;name="demo";count=1524;
        if wl_equal(path,"tracer") {name="tracer";count=100;}
        if wl_equal(path,"burst") {name="burst";count=240;}
        if wl_equal(path,"flyby") {name="flyby";count=294;}
        if wl_equal(path,"dodge") {name="dodge";count=456;}
        if wl_equal(path,"compare") {name="compare";count=516;}
        if wl_equal(path,"breakup") {name="breakup";count=312;}
        if wl_equal(path,"wreck") {name="wreck";count=2*wreckTake;}
        if wl_equal(path,"distant") {name="distant";count=17*60;w=1920;h=1080;}
        if wl_equal(path,"mud") {name="mud";count=2*mudTake;}
    }
    if w<64 || h<64 || w>8192 || h>8192 || count>9000 {return 1;}
    let d=render_open_headless(w,h,0);
    if !d || !initGL(d) {failWith("Failed to start OpenGL");return 1;}
    let demo=wl_equal(name,"demo");
    let watch=wl_equal(name,"crater");
    let compare=wl_equal(name,"compare");
    let breakup=wl_equal(name,"breakup");
    let pit=wl_equal(name,"pit");
    let wreck=wl_equal(name,"wreck") || wl_equal(name,"wreck2") || pit;
    let distant=wl_equal(name,"distant");
    let mud=wl_equal(name,"mud") || wl_equal(name,"mud2");
    let tracer=wl_equal(name,"tracer");let burst=wl_equal(name,"burst");
    let flyby=wl_equal(name,"flyby");
    let dodge=wl_equal(name,"dodge");
    if record && !tracer && !nativeSound() {return 1;}
    if !wl_equal(name,"title") {beginPlay();}
    if wl_equal(name,"clean") {toggleHud();}
    if tracer {watchTracer();}
    if burst {watchBurst();}
    if flyby {watchFlyby();}
    if wreck && !watchWreck(wl_equal(name,"wreck2")) {note("Missing planted charge\n");return 6;}
    if distant {
        if !watchDistant() {note("Missing planted charge\n");return 6;}
        captureFocal=1580;
    }
    if mud && !watchMud(wl_equal(name,"mud2")) {note("Missing collapse\n");return 6;}
    if wl_equal(name,"aim") {setInput(128);}
    if wl_equal(name,"forward") {setInput(33);}
    let pixels=0;
    if record {pixels=alloc(w*h*3);}
    let i=0;
    while i<count {
        if record && wreck && i==wreckTake {
            if !wreckFinished() || !watchWreck(1) {note("First detonation failed\n");return 6;}
        }
        if record && mud && i==mudTake {
            if !wreckFinished() || !wreckDents || !watchMud(1) {note("First landing failed\n");return 6;}
        }
        if breakup {
            if i==120 && (rifleBreaks!=1 || unitHits!=1 || debrisFaults) {note("Expected rifle hit\n");return 6;}
            breakupTick(i);
        }else if compare {
            if i==198 {
                if hp>=100 || hp<=0 || dodged {note("Expected burst to hit\n");return 6;}
                resetGame(LIVE);
            }
            passTick(i>=198);
        }else if demo {demoTick();}else if watch {passTick(1);}else if tracer {tracerTick();}
        else if burst {burstTick();}else if flyby {flybyTick();}else if dodge {dodgeTick();}
        else if distant {distantTick();}else {simulate();}
        // The first take follows the eruption up, then shows the actual
        // hole as the debris lands. The second stays at eye level.
        if pit && blastTicks && !craterView {toggleCraterView();}
        if record && wreck && i<wreckTake && blastTicks && age==88 {toggleCraterView();}
        if record {
            // Advance audio even across the cut so late arrivals are kept.
            let visible=!breakup || i<120 || i>=198;
            if !tracer {
                let sound=soundBlock(400);
                if visible && !recordBytes(3,sound,1600) {return 3;}
            }
            if visible && (tracer || breakup || mud || distant || i%2==1) {
                if !paint(w,h) || !render_read_rgb8(d,0,0,w,h,pixels,w*h*3) {return 4;}
                if !recordBytes(1,pixels,w*h*3) {return 5;}
            }
        }
        i=i+1;
    }
    if record {
        if (demo || wreck || distant) && !wreckFinished() {note("Demonstration did not finish\n");return 6;}
        if distant && (wreckTouchdowns!=wreckCount || sa_pending(mixer)) {
            note("Distant impacts still in flight\n");return 6;
        }
        if mud && (!wreckFinished() || !wreckDents) {note("Landing replay failed\n");return 6;}
        if tracer && (launched!=1 || detonations!=1) {note("Tracer replay failed\n");return 6;}
        if burst && (!launched || launched!=detonations || sa_pending(mixer)) {note("Burst replay failed\n");return 6;}
        if flyby && (!launched || launched!=detonations || sa_pending(mixer)) {note("Flyby replay failed\n");return 6;}
        if dodge && (hp!=100 || dodged!=3 || spireDistance()>plantRadius) {note("Dodge replay failed\n");return 6;}
        if compare && (hp!=100 || dodged<1) {note("Expected a clean dodge\n");return 6;}
        if breakup && (rifleBreaks || unitHits!=1 || debrisFaults || hp!=100) {note("Expected cannon hit\n");return 6;}
    }else{
        if wl_equal(name,"pause") {togglePause();}
        if !paint(w,h) || !render_capture_png(d,path,w,h,0) {return 2;}
    }
    render_close(d);
    return 0;
}
fn main(argc,argv) {
    if argc>1 {
        let flag=load64(argv+8);
        if wl_equal(flag,"--mute") {silent=1;return interactive();}
        if wl_equal(flag,"--capture") {return capture(argc,argv,0);}
        if wl_equal(flag,"--record") {return capture(argc,argv,1);}
        note("Usage: ./run.sh [--mute | --record [tracer|burst|flyby|dodge|compare|breakup|wreck|distant|mud] | --capture path [clean|play|title|aim|forward|pause|demo|crater|tracer|burst|flyby|dodge|compare|breakup|wreck|wreck2|pit|distant|mud|mud2 [ticks [width height]]]]\n");
        return 2;
    }
    return interactive();
}
