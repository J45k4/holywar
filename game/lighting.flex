// Enfeil supplies the weather and the simulation events. The renderer
// filters the panoramic sky for diffuse light and rough reflections.
global flashSources=0;
global flashCount=0;
fn stormLighting(e,clouds){
    let sky=engine_buffer(128*64*24);if !sky {return 0;}
    let y=0;
    while y<64 {
        // Latitude 32 is the cloudy horizon. A bank of brighter cloud to
        // the west and a narrow amber break give wet edges some contrast.
        let elevation=fixed3_sin(90000-(y*180000+90000)/64)/1000;
        let x=0;
        while x<128 {
            let streak=clouds+(y*7*512+x*4)*4;
            let density=load8(streak)*3+load8(streak+1);
            let band=game_max(0,1000-game_abs(elevation-200)*2);
            let strength=game_max(0,1000-game_abs(x-18)*30);
            let light=game_max(0,1000-game_abs(x-51)*45);
            let floor=2200+game_max(0,elevation+320)*8;
            let overcast=game_max(0,360+elevation)*density/28;
            let cool=band*strength/18;
            let warm=band*light/11;
            let blue=floor+overcast+cool;
            let dst=sky+(y*128+x)*24;
            store64(dst,blue*73/100+warm);store64(dst+8,blue*85/100+warm*53/100);
            store64(dst+16,blue+warm*28/100);
            x=x+1;
        }
        y=y+1;
    }
    let ok=engine_environment(e,sky,128,64);
    engine_buffer_free(sky,128*64*24);
    flashSources=alloc(4*64);
    return ok && flashSources && engine_effects(e,ENGINE_SHADOW,1536,940);
}

// Rank by energy and apparent size. The four live Flexscript emitters
// follow the strongest events at the actual eye, including replay cameras.
fn offerFlash(eye,x,y,z,rgb,range,radius,energy){
    if energy<=0 {return 0;}
    let dx=(x-game_x(eye))/100;let dy=(y-game_y(eye))/100;let dz=(z-game_z(eye))/100;
    let extent=range/100;let area=extent*extent;
    let score=energy*area*1000/(area+dx*dx+dy*dy+dz*dz);
    let at=0;
    while at<flashCount && score<=load64(flashSources+at*64) {at=at+1;}
    if at==4 {return 0;}
    let i=game_min(3,flashCount);
    while i>at {gr_copy(flashSources+i*64,flashSources+(i-1)*64,64);i=i-1;}
    let p=flashSources+at*64;
    store64(p,score);game_vector(p+8,x,y,z);store64(p+32,rgb);
    store64(p+40,range);store64(p+48,radius);store64(p+56,energy);
    flashCount=game_min(4,flashCount+1);return 1;
}
fn flashOutput(when,duration,peak){
    let t=battleMillis(when);
    if t<0 || t>=duration {return 0;}
    let fade=(duration-t)*1000/duration;
    return peak*fade*fade/1000000;
}
fn battleLighting(e,eye,calm,fx,fy,fz){
    let x=game_x(eye);let y=game_y(eye);let z=game_z(eye);
    let dx=(170*roadCos+580*roadSin)/1000000;
    let dz=(170*roadSin-580*roadCos)/1000000;
    let sunX= -562+(dx+562)*calm/1000;let sunZ= -653+(dz+653)*calm/1000;
    // The cloud deck diffuses the sun during the bombardment. As it
    // breaks, the sun becomes a sharper and stronger grazing light.
    if !engine_sun(e,sunX,508+352*calm/1000,sunZ,475+calm/10,263+calm/4) ||
       !engine_sun_radius(e,242-calm/11) ||
       !engine_sun_colour(e,((255-calm*52/1000)<<16)|((230-calm*6/1000)<<8)|(211+calm*44/1000)) ||
       !engine_shadow_region(e,x,y,z,24000) {return 0;}
    flashCount=0;
    let i=0;
    if !collapsed {
        while i<5 {
            let gun=muzzle(i);let mark=splashAt(i);
            offerFlash(eye,game_x(gun),game_y(gun),game_z(gun),0xff6327,17200,690,
                       flashOutput(load64(station(i)+144),160,930));
            offerFlash(eye,game_x(mark),game_y(mark)+640,game_z(mark),0xff5420,6300,440,
                       flashOutput(load64(mark+24),280,740));
            i=i+1;
        }
        i=firstBreaker;
        while i<firstGunner {
            let b=breaker(i);let hit=b+24;
            offerFlash(eye,game_x(b),game_y(b),game_z(b),0xffb258,4600,250,load64(b+48)/4);
            offerFlash(eye,game_x(hit),game_y(hit),game_z(hit),0xff9a32,12100,860,
                       load64(b+56)*4/5+load64(b+80)/3);
            i=i+1;
        }
    }
    if blastTicks && age<126 {
        let t=game_max(0,126-age);
        let glow=t*t/6;
        offerFlash(eye,game_x(charge),game_y(charge)+2100,game_z(charge),
                   0xff6321,52000,2400,glow);
        offerFlash(eye,game_x(charge),plumeHeight(),game_z(charge),
                   0xff9f54,76000,6100,glow*2);
    }
    if !spectator && showWeapon() && hitAge<6 {
        let kick=6-hitAge;
        offerFlash(eye,x+fx/1250,y+fy/1250-80,
                   z+fz/1250,0xffad5b,3400,170,kick*kick*13);
    }
    if calm && clash && tick-clashTime<10 {
        offerFlash(eye,game_x(clash),game_y(clash),game_z(clash),0xffb965,2600,100,
                   flashOutput(clashTime,160,590));
    }
    i=0;
    while i<4 {
        let p=flashSources+i*64;
        if i<flashCount {
            if !engine_emitter(e,i,game_x(p+8),game_y(p+8),game_z(p+8),load64(p+32),
                               load64(p+40),load64(p+48),load64(p+56)) {return 0;}
        }else if !engine_emitter(e,i,0,0,0,0,0,0,0) {return 0;}
        i=i+1;
    }
    return 1;
}
