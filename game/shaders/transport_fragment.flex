// The only sources inside the sealed ship are its overhead work lights,
// the red deployment circuit and their reflections in the deck plates.
fn glyph(ascii: i32, p: vec2f) -> f32 {
    let g = ascii - 32 + 64;
    let width = 30.0;
    if ascii == 65 {
        width = 36.0;
    }
    if ascii == 76 {
        width = 27.0;
    }
    if ascii == 77 {
        width = 50.0;
    }
    let uv = vec2f(vec2i(g%16, g/16))*64.0 + vec2f(4.0 + width*0.5, 28.0) + p*vec2f(width, -43.0);
    if abs(p.x) > 0.53 || abs(p.y) > 0.56 {
        return 0.0;
    }
    return sample_level(font, uv/vec2f(1024.0, 512.0), 0.55).r;
}

fn altimeter(pixel: TransportVertex) -> vec3f {
    let p = pixel.localPos.xy - vec2f(0.0, 2.34);
    let digit = 0.0;
    let altitude = select(max(0.0, traffic[1 + 2*pixel.carrier].y), u[371].w, pixel.carrier < 0);
    if p.x < -0.307 {
        let x = (p.x + 0.612)/0.088;
        let c = select((select(84, 76, x < 2.0)), 65, x < 1.0);
        digit = glyph(c, vec2f((x - clamp(floor(x), 0.0, 2.0) - 0.5)*1.32, p.y/0.098));
    } else if p.x > 0.456 {
        digit = glyph(77, vec2f((p.x - 0.538)/0.111, p.y/0.098));
    } else {
        let x = (p.x + 0.291)/0.118;
        let slot = i32(floor(x));
        if slot >= 0 && slot < 6 {
            let c = 48 + i32(floor((altitude + 0.25)/pow(10.0, f32(5 - slot))))%10;
            digit = glyph(c, vec2f((fract(x) - 0.5)*1.08, p.y/0.146));
        }
    }
    let ink = mix(vec3f(1.0, 0.634, 0.305), vec3f(0.41, 1.0, 0.725), select(hulls[600 + pixel.carrier].x, u[964].w, pixel.carrier < 0));
    return vec3f(0.034, 0.048, 0.045) + ink*digit;
}

// Each ship has its own moving aisle of lights. Sample only adjacent
// housings in deck space, using the same finite emitters as the world.
fn bayLamp(delta: vec3f, n: vec3f, v: vec3f, albedo: vec3f, signal: vec3f, finish: f32, metal: f32) -> vec3f {
    let light = signal*mix(vec3f(0.13),min(signal,vec3f(1.0)),0.87);
    return engine_lamp_radiance(delta,n,v,albedo,finish,metal,light*0.069,4.7,0.12);
}

// World-space lighting for dismounted soldiers, exposed armour and the
// broken liner. Airborne and ground effects use the same storm as the hull.
fn skinCoords(p: vec3f) -> vec2f {return p.zy*vec2f(0.41, 0.72) + p.xy*0.65;}
fn cabinCoords(q: vec3f) -> vec2f {return q.xz + q.yy*vec2f(0.31, 1.3) + q.zy*vec2f(0.67, -0.29);}

fn fieldLight(pixel: TransportVertex, n: vec3f, v: vec3f, d: f32, suit: bool, wreck: bool, grad: SurfaceGrad) -> vec3f {
    let uv = skinCoords(pixel.localPos);
    let grain = sample_grad(storm, uv*2.7, skinCoords(grad.dx)*2.7, skinCoords(grad.dy)*2.7).rgb;
    let r = reflect(-v, normalize(n + (grain - 0.5)*0.136));
    let edge = pow(1.0 - sat(dot(v, n)), 3.0);
    let c = vec3f(0.0);
    if suit && pixel.kind >= 12 {
        c = fieldSuit(pixel.kind,pixel.pigment,pixel.localPos,pixel.kit,n,pixel.worldPos,d,grad);
    } else {
        let surface = normalize(n + (grain - 0.5)*0.136);
        c = engine_lit(pixel.worldPos,surface,pixel.pigment*(0.71 + 0.49*grain.g),0.48,0.36);
    }
    if suit {
        c *= mix(0.89, 1.0, hash(f32(pixel.carrier*8 + pixel.bay)));
        if pixel.kind == 10 {
            c = vec3f(0.018, 0.035, 0.048) + vec3f(0.31, 0.44, 0.55)*(edge + 0.38*sat(r.y));
        }
        if pixel.kind == 12 {
            c = pixel.pigment;
        }
        if pixel.kind == 6 && pixel.bay == 0 {
            c += vec3f(0.31, 0.136, 0.01);
        }
    }
    if wreck {
        let age = hulls[hullSlot(pixel.carrier) + 1].z;
        c *= 0.43 + 0.32*grain.r;
        c += vec3f(1.0, 0.245, 0.046)*exp(-age*0.39)*(0.065 + 0.44*edge + 0.18*grain.b);
        if pixel.kind == 4 || pixel.kind == 5 {
            c *= 0.28;
        }
    }
    if calm() > 0.0 {
        return mist(pixel.worldPos, d, c);
    }
    return mix(c, fogTint(), mistAmount(pixel.worldPos, d)*0.78);
}

fn transportFragment(pixel: TransportVertex) -> vec4f {
    let grad = surfaceGrad(pixel.localPos);
    let color = vec4f(0.0);
    let n = normalize(pixel.surfaceNormal);
    let p = pixel.worldPos;
    let v = normalize(eye() - p);
    let d = distance(eye(), p);
    let suit = drawData.variant.x%3 == 1;
    let fleet = pixel.carrier >= 0;
    if suit && pixel.kind==17 {n=fibreNormal(n,pixel.pigment,v,pixel.localPos,grad);}
    let ship = select(6, pixel.carrier, fleet);
    let burn = vec4f(0.0, 0.0, 0.0, 1.0);
    if !suit && boreCount(ship) > 0 {
        burn = boreFinish(ship, pixel.skinPos);
        if burn.w < 0.0 {
            discard;
        }
    }
    let gate = hatch();
    let power = 1.0;
    let signal = vec3f(0.0);
    let outside = 0.0;
    let weather = vec3f(0.0);
    if fleet {
        let wreck = lostShip(pixel.carrier);
        gate = hulls[600 + pixel.carrier].x;
        let local = deckPoint(pixel.carrier, p);
        let phase = select(0.0, hulls[608 + 8*pixel.carrier + pixel.bay].w, suit);
        let exposed = suit && phase >= 1.0 && phase < 4.0;
        outside = select(0.0, smoothstep(3.83, 5.48, local.z), suit);
        // Joint 4 is the ramp on the bulkhead and a boot on the soldier.
        let exterior = !suit && (local.z > 4.33 || pixel.group == 4);
        if wreck || exposed || exterior {
            color = vec4f(fieldLight(pixel, n, v, d, suit, wreck && !suit, grad)*burn.w + burn.rgb, fibreAlpha(pixel.localPos,pixel.coverage));
            return color;
        }
        if outside > 0.0 {
            weather = fieldLight(pixel, n, v, d, true, false, grad);
        }
        // Return to aisle coordinates for the local lamps and soft shadows.
        p = local*vec3f(-1.0, 1.0, -1.0) + vec3f(0.0, 0.0, 64.5);
        v = shipVector(pixel.carrier, v)*vec3f(-1.0, 1.0, -1.0);
        n = shipVector(pixel.carrier, n)*vec3f(-1.0, 1.0, -1.0);
        power = 0.76 - 0.55*exp(-hulls[hullSlot(pixel.carrier)].w*6.0);
        signal = mix(vec3f(1.0, 0.135, 0.038), vec3f(0.14, 0.79, 0.43), gate);
    } else {
        p.y -= u[966].x;
        power = cabinPower();
        signal = baySignal();
    }
    let ice = vec3f(0.57, 0.831, 1.0)*power;
    if pixel.kind == 9 {
        color = vec4f(altimeter(pixel), 1.0);
        return color;
    }
    if pixel.kind == 4 {
        let emitter = vec3f(0.70, 0.877, 1.0)*power;
        if p.y < 0.59 {
            emitter *= 0.49;
        }
        color = vec4f(emitter, 1.0);
        return color;
    }
    if pixel.kind == 5 {
        color = vec4f(signal*1.35 + 0.056, 1.0);
        return color;
    }
    if pixel.kind == 12 {
        color = vec4f(pixel.pigment*0.89, 1.0);
        return color;
    }
    let q = pixel.localPos;
    let uv = cabinCoords(q);
    let dx = cabinCoords(grad.dx);
    let dy = cabinCoords(grad.dy);
    let waves = vec2f(0.61, 0.47);
    let rust = vec2f(0.38, 1.47);
    let flecks = vec2f(2.83, 6.32);
    let ripple = sample_grad(mud, uv*waves, dx*waves, dy*waves);
    let stain = sample_grad(storm, uv*rust, dx*rust, dy*rust);
    let grain = sample_grad(storm, uv*flecks, dx*flecks, dy*flecks);
    let iris = 0.0;
    let base = pixel.pigment;
    if suit && pixel.kind >= 13 {
        let cloth = uniformDye(pixel.kind, pixel.pigment, q, pixel.kit, d, grad);
        base = cloth.rgb;
        iris = cloth.a;
    }
    let wear = smoothstep(0.57, 0.78, ripple.a)*smoothstep(0.41, 0.69, stain.r);
    let rough = 0.05;
    let finish = 0.47;
    let metal = 0.23;
    if pixel.kind == 16 || pixel.kind == 18 {
        finish = 0.64;
        metal = 0.0;
        rough = 0.035;
        wear = 0.0;
    }
    if pixel.kind == 2 || pixel.kind == 3 || pixel.kind == 15 || pixel.kind == 19 || pixel.kind == 24 || pixel.kind == 27 {
        rough = 0.147;
        finish = 0.79;
        metal = 0.0;
        if pixel.kind == 2 {
            base *= 0.74 + 0.39*grain.b;
        }
    }
    if pixel.kind == 6 || pixel.kind == 8 || pixel.kind == 11 {
        if pixel.kind == 8 {
            base = mix(vec3f(0.073), base, step(0.52, fract((q.y + q.x*0.64)*6.0)));
        }
        if pixel.kind == 11 {
            let uv = (q.xy - vec2f(sign(q.x)*0.514, 1.375))/vec2f(0.423, 0.625);
            let ink = glyph(select((select(55, 49 + pixel.carrier, fleet)), 48, q.x < 0.0), uv);
            base = mix(base, vec3f(0.852, 0.822, 0.743), ink*(0.86 - 0.75*wear));
        }
        base *= 0.88 - 0.39*wear;
        metal = 0.08;
    }
    if pixel.kind == 7 {
        // Raised, staggered diamond tread on the floor of the aisle.
        let tread = rot(0.7854)*p.xz*15.0;
        let f = abs(fract(tread) - 0.5);
        let bump = 1.0 - smoothstep(0.02, 0.07, abs(f.x - 0.26)*0.46 + abs(f.y - 0.25)*0.21);
        base *= 0.77 + 0.22*bump;
        n = normalize(n + vec3f(0.0, bump*0.16, bump*0.14));
        finish = 0.61;
        metal = 0.31;
        rough = 0.127;
    }
    if pixel.kind == 10 || pixel.kind == 20 {
        finish = 0.27;
        metal = 0.59;
        rough = 0.012;
    }
    if suit {
        base *= vec3f(0.96, 1.0, 1.02)*(0.90 + 0.20*hash(f32(pixel.bay)*1.9));
        if pixel.kind == 6 && pixel.bay == 4 {
            base = vec3f(0.915, 0.54, 0.145);
        }
        // Torso shading under the chin, knees and equipment.
        if pixel.group == 0 {
            base *= 0.72 + 0.28*smoothstep(-0.21, 0.04, q.y);
        }
        if pixel.group == 1 {
            base *= 0.7 + 0.3*smoothstep(-0.08, 0.015, q.y);
        }
    }
    if suit && pixel.kind==17 {
        // Hair carries strand coordinates here instead of deck-space wear.
        rough=0.0;metal=0.0;finish=0.71;
    } else {
        base = base*(0.68 + 0.37*stain.r + 0.26*grain.b) + wear*0.12;
    }
    n = normalize(n + rough*(vec3f(grain.rg, ripple.g) - 0.5));
    let rim = 1.0 - sat(dot(n, v));
    let albedo = pow(max(base,vec3f(0.0)),vec3f(2.2));
    let flux = albedo*vec3f(0.073,0.086,0.105)*(0.84 + n.y*0.26);
    // Always blend the nearest pair of overhead luminaires. Move the
    // red keys to the sidewall housings, just behind each row of helmets.
    let station = floor((p.z - 60.355)/1.30)*1.30 + 60.355;
    for k in 0..2 {
        let delta = vec3f(0.0, 2.596, station + f32(k)*1.30) - p;
        flux += bayLamp(delta, n, v, albedo, ice*1.28, finish, metal);
    }
    let side = select(1.0, -1.0, p.x < 0.0);
    let wall = vec3f(1.40*side, 2.023, station + 0.653);
    let hit = select(0.0, hullHit(), !fleet && u[965].y == side);
    let alarm = signal*(1.46 + sq(hit)*1.7);
    flux += bayLamp(wall - p, n, v, albedo, alarm, finish, metal);
    flux += bayLamp(vec3f(-wall.x, wall.y, wall.z) - p, n, v, albedo, signal*0.72, finish, metal);
    if hit > 0.05 {
        let conduit = vec3f(side*1.16, 2.411, u[965].w);
        flux += bayLamp(conduit - p, n, v, albedo, vec3f(2.8, 1.21, 0.38)*sq(hit), finish, metal);
    }
    let spill = vec3f(0.68, 0.823, 0.972);
    let opening = vec3f(0.0, 1.62, 60.125) - p;
    flux += bayLamp(opening, n, v, albedo, spill*(0.51 + (select(9.0, 3.4, fleet))*gate), finish, metal);
    if suit {
        flux += bayLamp(vec3f(side*1.3, 0.29, wall.z) - p, n, v, albedo, ice*0.49, finish, metal);
    }
    if !fleet && boreCount(6) > 0 {
        // The last strike lights the aisle and equipment around the hole.
        let last = boreBase(6) + 2*boreCount(6) - 1;
        let entry = hulls[last];
        let flash = entry.xyz*vec3f(-1.0, 1.0, -1.0) + vec3f(0.0, 0.0, 64.5);
        flash.z += 0.43;
        flux += bayLamp(flash - p, n, v, albedo, vec3f(11.0, 5.2, 1.9)*exp(-entry.w*24.0), finish, metal);
    }
    let c = engine_display(flux);
    let rimLight = sq(rim)*(0.3 + 0.7*sat(n.y + 0.57));
    c += rimLight*(0.054*ice + signal*0.112);
    if suit {
        // Catch a long thin practical light in the curved face shield.
        if pixel.kind == 10 || pixel.kind == 20 {
            let scan = exp(-abs(q.y + 0.021 + 0.016*q.x)*390.0);
            c += ice*(scan*0.37 + 0.098) + signal*(0.16 + 0.38*rim);
        }
        if pixel.kind == 16 || pixel.kind == 18 {
            c += base*0.28*power + vec3f(0.008, 0.069, 0.202)*iris;
        }
        c *= 0.58 + 0.42*smoothstep(0.18, 0.912, p.y);

    } else {
        let ao = 1.0 - 0.44*smoothstep(1.29, 1.72, abs(p.x));
        if p.y < 0.6 {
            // Soft patches under the boots and light streaks on the deck.
            let shade = vec2f(0.0);
            let closest = 2.0;
            for i in 0..8 {
                if fleet {
                    let actor = hulls[608 + 8*pixel.carrier + i];
                    if actor.w > 0.0 && actor.w < 4.0 {
                        continue;
                    }
                    shade = p.xz + deckPoint(pixel.carrier, actor.xyz).xz - vec2f(0.0, 64.5);
                } else {
                    shade = p.xz - u[956 + i].xz;
                }
                closest = min(closest, dot(shade, shade));
            }
            ao *= 1.0 - 0.9*exp(-closest*7.9);
            let smear = exp(-sq(p.x)*6.0)*smoothstep(0.04, 0.77, ripple.g);
            c += ice*smear*0.127 + signal*0.11*exp(-sq(abs(p.x) - 0.71)*13.0);
        }
        c *= ao;
    }
    c = c*burn.w + burn.rgb;
    if fleet && hulls[600 + pixel.carrier].w < 0.5 {
        c = mix(c*0.87, fogTint(), 0.51*mistAmount(pixel.worldPos, d));
        color = vec4f(mix(c, weather, outside), fibreAlpha(pixel.localPos,pixel.coverage));
        return color;
    }
    // A little suspended haze gives depth while leaving the near blacks intact.
    let haze = 1.0 - exp(-d*(0.046 + gate*0.084));
    let fog = mix(vec3f(0.148, 0.173, 0.206), vec3f(0.492, 0.563, 0.641), gate*0.82);
    fog += signal*0.052;
    // Spare alpha stores logarithmic eye depth for local contact shading.
    let depth = log2(1.0 + 1.0/pixel.position.w)*0.286;
    if fleet && drawData.variant.x>=12 {depth=fibreAlpha(pixel.localPos,pixel.coverage);}
    color = vec4f(mix(mix(c, fog, haze), weather, outside), depth);
    return color;
}
