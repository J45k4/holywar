import "engine";
import "native_assets.flex";
import "scene.flex";
import "window.flex";
import "replay.flex";
import "boarding.flex";

fn paint(w,h) {return updateScene(w,h) && engine_render(battleScene);}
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
        w=1600;h=900;name="demo";
        if wl_equal(path,"tracer") {name="tracer";count=100;}
        if wl_equal(path,"burst") {name="burst";count=240;}
        if wl_equal(path,"flyby") {name="flyby";count=294;}
        if wl_equal(path,"dodge") {name="dodge";count=dodgeTake;}
        if wl_equal(path,"compare") {name="compare";count=516;}
        if wl_equal(path,"breakup") {name="breakup";count=312;}
        if wl_equal(path,"wreck") {name="wreck";count=2*wreckTake;}
        if wl_equal(path,"distant") {name="distant";count=23*60;w=1920;h=1080;}
        if wl_equal(path,"drop") {name="drop";count=exitTick+186;w=1920;h=1080;}
        if wl_equal(path,"assault") {name="assault";count=810;w=1920;h=1080;}
        if wl_equal(path,"breaker") {name="breaker";count=480;w=1920;h=1080;}
        if wl_equal(path,"boarding") {name="boarding";count=660;w=1920;h=1080;}
        if wl_equal(path,"crossing") {name="crossing";count=crossingLead+18*60;w=1920;h=1080;}
        if wl_equal(path,"blades") {name="blades";count=bladeTake;w=1920;h=1080;}
        if wl_equal(path,"mud") {name="mud";count=3*mudTake;}
    }
    let blades=wl_equal(name,"blades");let portrait=wl_equal(name,"enfeil");
    let drill=wl_equal(name,"drill") || portrait;
    let demo=wl_equal(name,"demo");
    let crossing=wl_equal(name,"crossing");
    // A still's tick is measured from the ramp. The full mission film
    // starts in orbit and advances the same battle through the handoff.
    if record && demo {w=1920;h=1080;count=exitTick+demoIgnition()+514;}
    if w<64 || h<64 || w>8192 || h>8192 || count>9000 {return 1;}
    let d=engine_create(w,h,sceneCapacity,ENGINE_AUTO);
    if !initScene(d) {failWith("Failed to start the programmable scene");return 1;}
    let drop=wl_equal(name,"drop");
    let assault=wl_equal(name,"assault");
    let projectors=wl_equal(name,"breaker");
    let boarding=wl_equal(name,"boarding");
    let landing=wl_equal(name,"landing");
    let watch=wl_equal(name,"crater");
    let compare=wl_equal(name,"compare");
    let breakup=wl_equal(name,"breakup");
    let pit=wl_equal(name,"pit");
    let wreck=wl_equal(name,"wreck") || wl_equal(name,"wreck2") || pit;
    let distant=wl_equal(name,"distant");
    let mud=wl_equal(name,"mud") || wl_equal(name,"mud2") || wl_equal(name,"crash");
    let tracer=wl_equal(name,"tracer");let burst=wl_equal(name,"burst");
    let flyby=wl_equal(name,"flyby");
    let dodge=wl_equal(name,"dodge");
    if record && !tracer && !nativeSound() {return 1;}
    if blades {if !startLineReplay() {return 6;}}
    else if drill {if beginVanguard()!=LIVE {return 6;}hud= -1;}
    else if demo {
        seedWreck(360746);
        if record {beginPlay();}else {resetGame(LIVE);}
    }
    else if crossing {seedWreck(360746);resetGame(LIVE);}
    else if boarding {seedWreck(360746);resetGame(LIVE);boardingView();}
    else if drop {beginPlay();}
    else if tracer || burst || flyby {resetRange();}
    else if !wl_equal(name,"title") {resetGame(LIVE);}
    if wl_equal(name,"clean") {
        toggleHud();captureFocal=1300;
        game_freecam_look(sight,0,29000-game_freecam_pitch(sight));
    }
    if tracer {watchTracer();}
    if burst {watchBurst();captureFocal=1380;}
    if flyby {watchFlyby();}
    if wreck && !watchWreck(wl_equal(name,"wreck2")) {note("Missing planted charge\n");return 6;}
    if wreck {captureFocal=1070;}
    if distant {
        if !watchDistant() {note("Missing planted charge\n");return 6;}
        captureFocal=1320;
    }
    if mud && !watchMud(wl_equal(name,"mud2")+2*wl_equal(name,"crash")) {note("Missing collapse\n");return 6;}
    if wl_equal(name,"aim") {setInput(128);}
    if wl_equal(name,"forward") {setInput(33);}
    let pixels=0;
    if record {pixels=alloc(w*h*3);}
    let assaultShots= -1;
    let i=0;
    while i<count {
        if record && wreck && i==wreckTake {
            if !wreckFinished() || !watchWreck(1) {note("First detonation failed\n");return 6;}
        }
        if record && mud && i && i%mudTake==0 {
            if !wreckFinished() || !wreckDents || !watchMud(i/mudTake) {note("First landing failed\n");return 6;}
        }
        if drop || (demo && aboard) {
            dropTick();
        }else if blades || drill {
            if assaultShots<0 && blastTicks {assaultShots=fired;}
            bladeDemoTick();
        }
        else if crossing {
            crossingTick();
        }else if boarding {
            demoTick();boardingView();
        }else if projectors {
            breakerTick();
        }else if assault {
            assaultTick();
        }else if breakup {
            if i==120 && (rifleBreaks!=1 || !down(trooper(0)) || debrisFaults) {note("Expected rifle hit\n");return 6;}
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
        if landing {followSquad();}
        // The first take follows the eruption up, then shows the actual
        // hole as the debris lands. The second stays at eye level.
        if pit && blastTicks && !craterView {toggleCraterView();}
        if record && wreck && i<wreckTake && blastTicks && age==88 {toggleCraterView();}
        if record {
            // Advance audio even across the cut so late arrivals are kept.
            let visible=(!breakup || i<120 || i>=198) && (!crossing || i>=crossingLead) &&
                        (!blades || bladeFrame(i));
            if !tracer {
                let sound=soundBlock(400);
                if visible && !recordBytes(3,sound,1600) {return 3;}
            }
            if visible && (blades || crossing || tracer || breakup || mud || distant || drop || assault || projectors || boarding || demo || i%2==1) {
                if !paint(w,h) || !engine_read_rgb8(d,pixels,w*h*3) {return 4;}
                if !recordBytes(1,pixels,w*h*3) {return 5;}
            }
        }
        i=i+1;
    }
    if record {
        if drop && (aboard || tick!=count-exitTick || !launched || state!=LIVE) {note("Drop failed\n");return 6;}
        if demo && (hp!=100 || rifleBlocks!=5 || lostShips<3 || !shardHits || airFaults || missileHits!=firedMissiles) {
            note("Incomplete battle replay\n");return 6;
        }
        if blades && (state!=WON || fired!=assaultShots || personalBlocks || !flankBlocks || !cuts ||
                      !counterBlocks || !breached) {note("The line held\n");return 6;}
        if crossing && (hp!=100 || state!=LIVE || !collapsed || airFaults ||
                        age!=count-crossingPlant-plantDuration-fuseDuration) {
            note("Shield crossing failed\n");return 6;
        }
        if boarding && (thrown!=16 || !shipLost(4) || cabinLosses!=2 || disembarked!=22 || seatsAboard(2)!=2 ||
                        seatsAboard(3)!=2 || carriedFaults) {note("Transport replay failed\n");return 6;}
        if projectors && (state!=LIVE || !shieldHits || load64(breaker(6)+72)!=368 ||
                          load64(breaker(7)+72)!=394) {note("Missing shield breaker volley\n");return 6;}
        if assault && (state!=LIVE || hp!=100 || airFaults || !shieldHits || !missileHits ||
                       lostShips<2 || !airDents || !footShots) {
            note("Assault replay failed\n");return 6;
        }
        if (demo || wreck || distant) && !wreckFinished() {note("Demonstration did not finish\n");return 6;}
        // A plate can settle on other wreckage without ever touching mud.
        // Wait for the whole pile and for the last sound to reach the camera.
        if distant && (rigidRest!=rigidCount || sa_pending(mixer)) {
            note("Distant impacts still in flight\n");return 6;
        }
        if mud && (!wreckFinished() || !wreckDents || !shipLost(5) ||
                   load64(airframeState(5)+96)!=2 || !shardHits) {note("Landing replay failed\n");return 6;}
        if tracer && (launched!=1 || detonations!=1) {note("Tracer replay failed\n");return 6;}
        if burst && (!launched || launched!=detonations || sa_pending(mixer)) {note("Burst replay failed\n");return 6;}
        if flyby && (!launched || launched!=detonations || sa_pending(mixer)) {note("Flyby replay failed\n");return 6;}
        if dodge && (hp!=100 || dodged!=3 || spireDistance()>plantRadius) {note("Dodge replay failed\n");return 6;}
        if compare && (hp!=100 || dodged<1) {note("Expected a clean dodge\n");return 6;}
        if breakup && (rifleBreaks || !down(trooper(0)) || debrisFaults || hp!=100) {note("Expected cannon hit\n");return 6;}
    }else{
        if wl_equal(name,"pause") {togglePause();}
        if (drill || blades) && state==WON {hud=1;}
        if portrait {enfeilPortrait();}
        if !paint(w,h) || !engine_capture(d,path) {return 2;}
    }
    engine_close(d);
    return 0;
}
fn main(argc,argv) {
    if argc>1 {
        let flag=load64(argv+8);
        if wl_equal(flag,"--mute") {silent=1;return interactive();}
        if wl_equal(flag,"--capture") {return capture(argc,argv,0);}
        if wl_equal(flag,"--record") {return capture(argc,argv,1);}
        note("Usage: ./run.sh [--mute | --record [drop|assault|breaker|boarding|crossing|blades|tracer|burst|flyby|dodge|compare|breakup|wreck|distant|mud] | --capture path [drop|assault|breaker|boarding|landing|clean|play|title|aim|forward|pause|demo|crossing|blades|drill|enfeil|crater|tracer|burst|flyby|dodge|compare|breakup|wreck|wreck2|pit|distant|mud|mud2|crash [ticks [width height]]]]\n");
        return 2;
    }
    return interactive();
}
