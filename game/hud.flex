// Resolution-independent quads in a 900-unit high design space. The native
// and web hosts stream the same packed XY, UV and RGBA bytes without layout code.
import "type.flex";
global hudVerts=0;
global hudCount=0;
global wide=0;
global tall=0;
global textBuffer=0;
global snow=0xeeeef0ff;
global milk=0xbec5ceff;
global dim=0x14191eee;
global honey=0xffbb7eff;
global sky=0x98d9ffff;
global ember=0xff755bff;

fn mark(x,y,s,t,c) {
    if hudCount>=12288 {return 0;}
    let v=hudVerts+12*hudCount;
    game_short(v,x);game_short(v+2,y);game_short(v+4,s);game_short(v+6,t);
    store8(v+8,c>>24);store8(v+9,c>>16);store8(v+10,c>>8);store8(v+11,c);
    hudCount=hudCount+1;
    return 1;
}
fn square(x,y,w,h,s,t,du,dv,col) {
    mark(x,y,s,t,col);mark(x+w,y,s+du,t,col);mark(x+w,y+h,s+du,t+dv,col);
    mark(x,y,s,t,col);mark(x+w,y+h,s+du,t+dv,col);mark(x,y+h,s,t+dv,col);
}
fn bar(x,y,w,h,col) {square(x,y,w,h,-1,0,0,0,col);}
fn digits(v,min) {
    let at=textBuffer+20;store8(at,0);
    while v || min>0 {
        at=at-1;store8(at,48+v%10);v=v/10;min=min-1;
    }
    return at;
}
fn lettering(x,y,str,size,spacing,bold,col) {
    let at=0;let pen=0;
    while load8(str+at) {
        let c=load8(str+at)-32+64*bold;
        if c<0 || c>=128 {c=0;}
        let width=glyphAdvance(c);
        if col && c%64 {
            let side=(size*64+21)/42;
            square(x+(pen-4*size)/42,y-7*size/42,side,side,c%16*64,c/16*64,64,64,col);
        }
        pen=pen+width*size+42*spacing;at=at+1;
    }
    return (pen+21)/42-spacing;
}
fn label(x,y,str,size,spacing,col) {return lettering(x,y,str,size,spacing,0,col);}
fn alignEnd(x,y,str,size,spacing,col) {
    let w=label(0,0,str,size,spacing,0);
    return label(x-w,y,str,size,spacing,col);
}
fn centerLabel(x,y,str,size,spacing,col) {
    let w=label(0,0,str,size,spacing,0);
    return label(x-w/2,y,str,size,spacing,col);
}
fn banner(){
    let x=wide*57/1000;let y=tall/2-195;
    // Mission display, live battlefield behind it.
    bar(x,y-2,3,18,honey);
    label(x+17,y,"WIZARDS & SAND",13,4,snow);
    let title="RAIN SPIRE";let key="DEPLOY";let prompt="CLICK OR PRESS ENTER";
    if state==WON {title="SPIRE DOWN";key="REDEPLOY";}
    if state==LOST {title="SIGNAL LOST";if caught {title="BLAST ZONE";}key="TRY AGAIN";}
    if state==PAUSE {title="PAUSED";key="RESUME";}
    lettering(x-3,y+50,title,79,-1,1,snow);
    if state==TITLE || state==PAUSE {
        label(x,y+153,"PLANT A BOMB UNDER THE SPIRE.",17,0,snow);
        label(x,y+180,"CROSS THE FIELD. HOLD E AT THE BASE.",15,0,milk);
        label(x,y+205,"HOLD SHIFT TO SPRINT 14 M CLEAR.",15,0,milk);
    }else{
        let px=label(x,y+165,digits(dodged,1),20,1,honey);
        label(x+px+7,y+170,"DODGED",14,1,milk);
        px=label(x+140,y+165,digits(hp,1),20,1,honey);
        label(x+147+px,y+170,"HP LEFT",14,1,milk);
        px=label(x+321,y+165,digits(missionTicks/60,1),20,1,honey);
        label(x+329+px,y+170,"SEC",14,1,milk);
        if caught {label(x,y+211,"HOLD SHIFT TO SPRINT OUT OF THE BLAST.",14,1,snow);}
        else if state==LOST {label(x,y+211,"DODGE TRACERS. WALK THROUGH THE SHIELD.",14,1,snow);}
        else {label(x,y+211,"CHARGE DETONATED   /   AREA CLEAR",14,1,sky);}
    }
    bar(x,y+262,188,51,honey);
    centerLabel(x+94,y+280,key,15,3,dim);
    label(x,y+332,prompt,11,2,snow);
    if blastTicks {label(x+221,y+280,"V   CRATER VIEW",13,2,snow);}
    let cy=tall-65;
    let pos=x;
    pos=pos+label(pos,cy,"WASD",13,1,snow)+12;
    pos=pos+label(pos,cy,"MOVE",12,1,milk)+39;
    pos=pos+label(pos,cy,"SHIFT",13,1,snow)+12;
    pos=pos+label(pos,cy,"SPRINT",12,1,milk)+39;
    pos=pos+label(pos,cy,"LMB",13,1,snow)+12;
    pos=pos+label(pos,cy,"FIRE",12,1,milk)+39;
    pos=pos+label(pos,cy,"RMB",13,1,snow)+12;
    pos=pos+label(pos,cy,"AIM",12,1,milk)+39;
    pos=pos+label(pos,cy,"R",13,1,snow)+12;
    pos=pos+label(pos,cy,"RELOAD",12,1,milk)+39;
    pos=pos+label(pos,cy,"E",13,1,snow)+12;
    label(pos,cy,"PLANT",12,1,milk);
    let sound="M   MUTE";if silent {sound="M   SOUND ON";}
    alignEnd(wide-x,cy,sound,12,1,snow);
}
// Let the warning follow the actual gun and its line of fire. A player
// who steps clear can see the objective again while rounds are still landing.
fn inBurstPath(){
    if sweepGun<0 {return 0;}
    let g=station(sweepGun);
    if load64(g+144)<sweepStart {return 0;}
    let dx=game_x(player)-laneX;let dz=game_z(player)-laneZ;
    let across=game_abs(dx*alongZ-dz*alongX)/1000000;
    let ahead=(dx*alongX+dz*alongZ)/1000000;
    if across>splashRadius+400 || ahead< -2200 {return 0;}
    let end=sweepLength;
    if !load64(g+152) {end=(load64(g+144)-sweepStart)*sweepLength/(burstTicks-1);}
    if ahead>end+2200 {return 0;}
    let last=splashAt(sweepGun);
    if load64(last+24)<sweepStart {return 1;}
    return (game_x(last)-game_x(player))*alongX+(game_z(last)-game_z(player))*alongZ<2400*1000000;
}
fn objectiveHud(){
    let x=wide/2;let d=spireDistance();
    let incoming=inBurstPath();
    let col=honey;
    let task="GET UNDER THE SPIRE";
    let n=0;
    if fuse {
        d=planarDistance(player,charge);
        let clear=d>=dangerRadius;
        if clear {col=sky;task="CLEAR";}
        else {col=ember;task="SPRINT";}
        bar(x-150,31,300,65,0x10161ddd);
        label(x-130,46,task,16,2,col);
        n=label(x-30,47,digits(d/1000,1),15,1,snow);
        label(x-30+n,47," / 14 M",15,1,milk);
        let tenth=(fuse+5)/6;
        n=label(x+78,45,digits(tenth/10,1),18,0,col);
        n=n+label(x+78+n,45,".",18,0,col);
        n=n+label(x+78+n,45,digits(tenth%10,1),18,0,col);
        label(x+83+n,48,"S",12,1,milk);
        bar(x-130,78,260,3,0x465059df);bar(x-130,78,260*fuse/fuseDuration,3,col);
    }else if d<=plantRadius {
        if planting {task="PLANTING BOMB";}
        else {task="HOLD E TO PLANT BOMB";}
        if !game_grounded(player) {task="LAND TO PLANT BOMB";}
        bar(x-144,tall/2-236,288,54,0x0d131bee);
        centerLabel(x,tall/2-221,task,16,2,snow);
        bar(x-125,tall/2-195,250,4,0x565e65ff);
        bar(x-125,tall/2-195,250*planting/plantDuration,4,honey);
    }else if !incoming {
        let turn=(fixed3_atan2_mdeg(spireX-game_x(player),game_z(player)-spireZ)-game_freecam_yaw(sight)+540000)%360000-180000;
        bar(x-144,31,288,40,0x0d131bbd);
        bar(x-144,31,3,40,honey);
        label(x-125,45,task,13,1,snow);
        n=alignEnd(x+106,44,digits((d+999)/1000,1),15,1,honey);
        label(x+111,46,"M",12,0,honey);
        if game_abs(turn)>37000 {
            if turn<0 {label(x-173,42,"<<",18,0,honey);}
            else {label(x+153,42,">>",18,0,honey);}
        }
    }
    if incoming {
        let top=31;if fuse {top=113;}
        bar(x-116,top,232,40,0x12171bd5);
        bar(x-116,top,3,40,ember);
        centerLabel(x,top+14,"BURST   /   STRAFE",14,2,ember);
    }
}
fn combatHud(){
    let x=wide/2;let y=tall/2;
    let left=wide*34/1000;let bottom=tall-63;
    let c=snow;if hp<=26 {c=ember;}
    bar(left+7,bottom+1,7,21,c);bar(left,bottom+8,21,7,c);
    lettering(left+35,bottom-4,digits(hp,1),27,0,1,c);
    bar(left,bottom+34,114,4,0x15181cd7);
    bar(left,bottom+34,hp*114/100,4,c);
    let right=wide-left;
    let clip=snow;if ammo<7 {clip=honey;}
    // Receiver dropouts reach the weapon display. Keep the health,
    // fuse and objective on their own undisturbed layer.
    let signal=255-interference*189/1000;
    clip=(clip&0xffffff00)|signal;
    let offset=interference*(localTick()%5-2)/310;
    right=right+offset;
    lettering(right-56,bottom-5,digits(ammo,2),32,0,1,clip);
    let i=0;
    while i<30 {
        let b=0x30363cde;if i<ammo {b=clip;}
        bar(right-150+i*5,bottom+34,3,5,b);
        i=i+1;
    }
    if refill {alignEnd(right-72,bottom+11,"RELOAD",11,2,honey);}
    else {alignEnd(right-72,bottom+11,"AUTO",11,2,milk);}
    label(left-offset,41,"CANNONS",12,2,(snow&0xffffff00)|signal);
    objectiveHud();
    i=0;while i<5 {
        // These are feed indicators. Only the bomb stops the guns.
        let lit=0x465059df;
        if tick-load64(station(i)+144)<6 {lit=snow;}
        if sweepGun==i {lit=ember;}
        bar(left+i*27-offset,65,21,4,(lit&0xffffff00)|game_min(lit&255,signal));
        i=i+1;
    }
    if silent {alignEnd(right,41,"MUTED",11,2,milk);}
    if shotKind==BLOCKED && hitAge<38 && !planting && !refill {
        bar(x-94,y+45,188,30,0x0d131bbd);
        centerLabel(x,y+54,"BLOCKED BY SHIELD",12,2,sky);
    }
    if refill {
        bar(x-36,y+55,72,3,0x101419bf);bar(x-36,y+55,(91-refill)*72/91,3,snow);
    }
}
fn drawHud(w,h) {
    if !hudVerts {hudVerts=alloc(12288*12);textBuffer=alloc(32);}
    hudCount=0;
    if hud<0 {return hudVerts;}
    wide=game_max(1100,w*900/h);tall=game_max(900,h*1100/w);
    if state==LIVE && aboard {
        if hud && flight<hatchRelease {
            let x=wide*42/1000;let y=tall-67;
            bar(x,y-2,3,17,honey);
            label(x+15,y,"ORBITAL DESCENT",13,3,snow);
            alignEnd(wide-x,y,"ENTER   /   SKIP",12,2,milk);
        }
    }else if state==LIVE {if hud {combatHud();}}
    else if craterView || (blastTicks && age<374) {
        if hud && (craterView || age>=96) {
            let text="CRATER VIEW";
            if craterView {text="RETURN";}
            bar(42,tall-82,185,40,0x101419be);
            label(56,tall-68,"V",13,1,honey);
            label(84,tall-68,text,13,2,snow);
        }
    }else {banner();}
    return hudVerts;
}
fn displayCount() {return hudCount;}
