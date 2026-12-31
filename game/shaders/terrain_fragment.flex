// Only the closest file can contribute a contact shadow. Reconstruct
// its real foot position, including the stagger, aisle and small jitter
// in deployLine, without scanning thousands of soldiers per fragment.
fn rankShade(xz: vec2f) -> f32 {
    let delta = xz - line[8].xz;
    let lane = vec2f(dot(delta, line[1].xy), dot(delta, line[1].zw));
    if lane.y < 0.0 {
        return 0.0;
    }
    let pitch = line[343];
    let counts = vec4i(line[344]);
    let company = i32(round(lane.x/pitch.x)) + counts.x/2;
    if company < 0 || company >= counts.x {
        return 0.0;
    }
    lane -= line[328 + company].xy;
    let aisle = step(pitch.z*(f32(counts.z/2) - 0.5) + 0.5*pitch.w, lane.y)*pitch.w;
    let row = i32(round((lane.y - aisle)/pitch.z));
    let file = i32(round(lane.x/pitch.y - 0.5*f32(row%2))) + counts.y/2;
    if row < 0 || row >= counts.z || file < 0 || file >= counts.y {
        return 0.0;
    }
    let id = counts.w + (company*counts.z + row)*counts.y + file;
    let centre = vec2f((f32(file - counts.y/2) + 0.5*f32(row%2))*pitch.y, f32(row)*pitch.z + aisle);
    centre += vec2f(vec2i((id*751)%197 - 98, (id*433)%271 - 135))*0.001;
    let gap = lane - centre;
    return exp(-dot(gap, gap)*5.5);
}

// Project the first rank and its tall banner into the rainwater.
// Intersect the reflected sightline with a single company's frontage.
// Ripple displacement grows with the distance to the reflected object.
fn mirrorLine(ground: vec3f, p: vec3f, viewer: vec2f, wave: vec2f, wet: f32) -> vec3f {
    let from = eye().xz - line[8].xz;
    let origin = vec2f(dot(from, line[1].xy), dot(from, line[1].zw));
    let ahead = dot(viewer, line[1].zw);
    if origin.y < -112.0 || origin.y > 13.0 || ahead < 0.26 || wet < 0.02 {
        return ground;
    }
    let pitch = line[343];
    let counts = line[344].xy;
    let along = dot(viewer, line[1].xy);
    let across = origin.x + (10.0 - origin.y)*along/ahead;
    let company = i32(round(across/pitch.x)) + i32(counts.x)/2;
    if company < 0 || company >= i32(counts.x) {
        return ground;
    }
    let centre = line[328 + company].xy;
    let flag = line[357 + company];
    let depth = (centre.y - origin.y)/ahead;
    let reach = distance(p.xz, eye().xz);
    if depth + pitch.z/ahead <= reach || depth > 126.0 {
        return ground;
    }
    let slope = (eye().y - p.y)/max(0.01, reach);
    let ripple = sat(depth*0.022);
    let scatter = wave*(3.3 + 12.0*ripple);
    let x = origin.x + depth*along - centre.x + scatter.x;
    let height = (depth - reach)*slope + p.y - flag.y + scatter.y;
    let pool = wet*(1.0 - smoothstep(70.0, 126.0, depth))*(1.0 - smoothstep(0.10, 0.36, abs(p.y - flag.y)));
    // Back rows fill the spaces between the first silhouettes.
    let spacing = abs(fract(x/pitch.y + 0.5) - 0.5)*pitch.y;
    let shade = 1.0 - smoothstep(0.13, 0.41, spacing)*0.58;
    shade *= 1.0 - smoothstep(counts.y*pitch.y*0.5 - 0.52, counts.y*pitch.y*0.5, abs(x));
    shade *= smoothstep(-0.1, 0.19, height)*(1.0 - smoothstep(1.37, 2.1, height));
    ground *= 1.0 - 0.53*shade*pool;
    let offset = flag.xz - eye().xz;
    let h = ((dot(viewer, offset) - reach)*slope + p.y - flag.y + scatter.y*1.6)/flag.w;
    let gust = sin(seconds()*2.17 + dot(flag.xz, vec2f(0.093, 0.054)) - sat((5.65 - h)/3.2)*5.36);
    let bias = 0.244 - (0.61 + 0.185*gust)*sq(sat((5.65 - h)/3.2));
    let side = dot(vec2f(-viewer.y, viewer.x), offset) + bias*ahead + scatter.x;
    let silk = (1.0 - smoothstep(0.28, 0.92, abs(side)))*smoothstep(2.4, 3.04, h)*(1.0 - smoothstep(5.43, 5.94, h));
    return mix(ground, vec3f(0.48, 0.171, 0.112) + 0.09*abs(gust), silk*pool*0.65);
}

fn sparkle(ray: vec3f, xz: vec2f, source: vec3f, rough: f32) -> f32 {
    let lightDir = normalize(source - eye());
    let side = dot(normalize(ray.xz), normalize(lightDir.xz));
    let spec = exp(-max(0.0, 1.0 - side)*mix(2200.0, 180.0, rough));
    let reach = length(source.xz - eye().xz);
    return spec*sat(1.0 - length(xz - eye().xz)/(reach + 3.0));
}

// Expanding wavefronts and small broken concentric rings on the puddles.
fn rings(p: vec2f, seed: f32) -> vec2f {
    let cell = floor(p);
    let q = fract(p) - 0.5;
    let r = hash2(cell + seed);
    q += 0.29*vec2f(fract(r*4.0), fract(r*19.0)) - 0.145;
    let t = fract(r*17.0 + seconds()*1.65);
    let d = length(q);
    let w = (d - t*0.41)*58.0;
    return q*(sin(w)*exp(-abs(w)*0.21)*(1.0 - t)*smoothstep(0.0, 0.08, t));
}

fn landscape(pixel: TerrainVertex, ray: vec3f, p: vec3f, d: f32) -> vec3f {
    let xz = p.xz;
    let lo = sample(storm, xz*0.055);
    let wr = sample(storm, xz*0.171 + lo.gg*0.033);
    let lod = clamp(log2(d*0.14), 0.0, 5.0);
    let soil = sample_level(mud, xz*0.145 + wr.rr*0.013, lod);
    let fine = sample_level(mud, xz*vec2f(0.47, 0.36), lod + 0.75);
    let ridges = soil.b*0.57 + fine.b*0.41;
    let level = lo.g*0.33 + wr.g*0.23 + 0.44*ridges;
    let dirt = pixel.churn.x;
    let pool = (1.0 - smoothstep(-0.999, -0.51, p.y))*smoothstep(0.82, 0.99, pixel.soilNormal.y);
    let earth = mix(smoothstep(0.439, 0.504, level), 1.0 - 0.86*pool, dirt);
    // Water gathers on the open plain beyond the ridge. Windward
    // faces shed rain, exposing dark banks divided by narrow runnels.
    let grade = length(pixel.soilNormal.xz);
    let upland = 0.0;
    let runoff = 0.0;
    if calm() > 0.0 {
        upland = calm()*smoothstep(0.012, 0.137, grade + 0.087*max(0.0, p.y - 0.58));
        let path = vec2f(dot(xz, line[1].xy)*0.28, dot(xz, line[1].zw)*0.041);
        runoff = sample_level(storm, path + lo.rg*0.057, lod).g;
        let exposed = smoothstep(0.301, 0.489, level + 0.13*grade + 0.089*(runoff - 0.5));
        let shelf = smoothstep(0.43, 0.64, level + 0.23*(runoff - 0.5));
        earth = mix(earth*(1.0 - calm()*(0.76 - 0.62*shelf)), 0.38 + 0.62*exposed, upland);
    }
    let water = 1.0 - earth;
    let flow = sample(storm, xz*vec2f(0.1, 0.26) + vec2f(-0.04, 0.018)*seconds()).gb
        - 0.5;
    let wave = (flow + sample(storm, xz*0.31 + seconds()*0.018).rg - 0.5)*0.10;
    // The local speed of the supporting soil agitates the puddle surface.
    wave += clamp(pixel.verticalSpeed, -1.3, 1.3)*(fine.rg - 0.5)*0.73;
    if d < 48.0 {
        wave += (rings(xz*2.8, 14.0) + rings(xz*3.4 + 6.6, 25.0))*0.31*(1.0 - smoothstep(22.0, 48.0, d));
    }
    let slope = (soil.rg - 0.5)*1.3 + (fine.rg - 0.5)*1.2;
    let substrate = normalize(pixel.soilNormal);
    let rough = mix(wave, slope*(1.0 - dirt*0.58), earth);
    let n = normalize(substrate + vec3f(rough.x, 0.0, rough.y));
    let refl = reflect(ray, n);
    let glint = pow(1.0 - abs(dot(n, ray)), 4.0);
    let sky = sample(storm, refl.xz*0.54).r;
    if calm() >= 1.0 && d >= 243.0 {return rainBank(ray);}

    // Weathering and depth change the material. The engine handles light,
    // reflected sky, shadow casters and flashes on the deformed normal.
    let ao = mix(1.0,0.49 + 0.51*smoothstep(-1.3,0.24,p.y),dirt);
    let exposed = mix(vec3f(0.17,0.145,0.12),vec3f(0.427,0.368,0.324),ridges);
    let dark = vec3f(0.081,0.079,0.085) + vec3f(0.14,0.127,0.11)*ridges;
    let loam = mix(dark,exposed,dirt)*(0.82 + 0.32*soil.a)*(1.0 - 0.22*pixel.churn.y);
    let base = mix(loam,vec3f(0.13,0.146,0.16),water);
    let finish = mix(0.67 + 0.22*fine.a - 0.15*dirt,0.32 + 0.17*abs(wave.x),water);
    // Blend gravel with the wet substrate before shading. A hillside
    // pixel only needs one set of light, environment and shadow samples.
    let bank = upland*0.93;
    if bank > 0.0 {
        let gravel = sample_level(mud, xz*0.89 + lo.rg*0.015, lod).a;
        let seam = smoothstep(0.42, 0.64, wr.r*0.34 + lo.g*0.34 + gravel*0.32);
        let stone = mix(vec3f(0.073, 0.072, 0.077), vec3f(0.235, 0.228, 0.213), seam);
        stone *= 0.68 + 0.54*ridges + 0.37*(runoff - 0.54);
        base = mix(base,stone,bank);
        finish = mix(finish,0.79 - 0.14*runoff,bank);
    }
    let film = water*(1.0 - bank);
    let illumination = engine_mapped_radiance(p,substrate,n,base,finish,0.0,0.0,mix(ao*0.67,0.37,bank),
                                              mix(mix(0.04,0.12,water),0.06,bank));
    // Sediment absorbs some of the light under standing rainwater.
    let col = engine_display(illumination*(1.0 - 0.36*film));
    // The small ripples still mirror the moving cloud sheet between
    // individual drops, on top of the engine's filtered sky reflection.
    col += vec3f(0.078,0.088,0.098)*film*(0.53 + 0.78*glint + (sky - 0.5));
    let spark = vec3f(0.0);
    let shelter = 0.0;
    let wet = water*0.73 + 0.27*smoothstep(0.1, 0.52, ridges);
    let shadowDir = vec3f(spire().x - eye().x, 0.0, spire().z - eye().z)/max(distance(eye().xz, spire().xz), 0.001);
    let under = exp(-sq(distance(xz, spire().xz)/10.0));
    let shadow = pow(sat(dot(shadowDir.xz, normalize(ray.xz))), 116.0)*(0.44*water + 0.12);
    col *= 1.0 - (0.44*under + shadow)*(select(1.0, exp(-u[5].z*2.0), collapsed()));
    for i in 0..5 {
        let end = u[i + 33].xyz;
        let tip = u[i + 25].xyz;
        let flash = gunFlash(i);
        let nearLight = exp(-0.30*length(xz - end.xz));
        let a = sparkle(ray, xz, end, 0.07);
        let b = sparkle(ray, xz, tip, 0.11);
        let landed = exp(-u[i + 33].w*7.2);
        spark += hot()*(landed*(a*0.84 + nearLight*1.03) + b*0.28*flash);
    }
    let shade = 0.0;
    for i in 0..12 {
        let actor = soldier(i);
        if actor.w < 0.0 {
            continue;
        }
        let delta = (xz - actor.xy)*vec2f(2.2, 1.5);
        shade = max(shade, exp(-dot(delta, delta)*0.54));
        let rz = length(eye().xz - actor.xy);
        let axis = dot(eye().xz - actor.xy, ray.xz);
        if axis < 0.0 && d < rz && d > rz*0.415 && water > 0.0 {
            let offset = abs(dot(vec2f(ray.z, -ray.x), actor.xy - eye().xz));
            shade = max(shade, (1.0 - smoothstep(0.08, 0.38, offset + flow.x*0.32))*water*0.65);
        }
    }
    // A separate bound per landing team rejects the empty stretches of
    // mud. The shadow widens for a fallen suit and follows its actual root.
    for i in 0..7 {
        if i >= shipTotal() {break;}
        let bounds = hulls[728 + i];
        if (xz.x < bounds.x || xz.y < bounds.y) || (xz.x > bounds.z || xz.y > bounds.w) {
            continue;
        }
        for j in 0..8 {
            let unit = hulls[608 + i*8 + j];
            if unit.w < 0.5 || unit.w > 2.5 {
                continue;
            }
            let delta = xz - unit.xz;
            let contact = exp(-dot(delta, delta)*(select(2.8, 4.7, unit.w == 1.0)));
            shade = max(shade, contact*(1.0 - smoothstep(0.42, 1.58, unit.y - p.y)));
        }
    }
    col *= 1.0 - shade*0.76;
    // Soft contact under the hull, plus broken streaks from engines and
    // detonations in the same puddles as the cannon reflections.
    for i in 0..7 {
        if i >= shipTotal() {break;}
        let ship = traffic[1 + i*2];
        if lostShip(i) {
            let origin = hulls[hullSlot(i)];
            let fire = exp(-origin.w*4.0);
            spark += vec3f(1.0, 0.345, 0.087)*fire*sparkle(ray, xz, origin.xyz, 0.74)*1.24;
            // Keep the shadows under the separated masses, never under
            // the empty flight path left behind after a shoot-down.
            let bounds = hulls[hullSlot(i) + 83];
            if (xz.x < bounds.x || xz.y < bounds.y) || (xz.x > bounds.z || xz.y > bounds.w) {
                continue;
            }
            for j in 0..11 {
                let part = hulls[jointSlot(i, j)];
                let delta = xz - part.xz;
                let r = hulls[j + 1].w;
                let shade = exp(-max(0.0, part.y - r*0.5)*0.49)*exp(-dot(delta, delta)/(0.48*r*r));
                col *= 1.0 - 0.62*shade;
            }
            continue;
        }
        if ship.y > 32.0 {
            continue;
        }
        let delta = xz - ship.xz;
        let height = max(0.0, ship.y);
        let falloff = exp(-0.112*height);
        col *= 1.0 - 0.63*falloff*exp(-dot(delta, delta)/(32.0 + height));
        if ship.w > 0.02 {
            let wash = exp(-dot(delta, delta)*0.014)*falloff;
            let stripe = sparkle(ray, xz, ship.xyz, 0.49);
            spark += vec3f(0.19, 0.57, 1.0)*ship.w*(wash*0.46 + stripe*0.266*exp(-height*0.036));
        }
    }
    for i in 0..24 {
        if i >= flightTotal() {break;}
        let m = flightSlot(i);
        let age = traffic[m + 3].w;
        if age < 0.88 {
            let impact = traffic[m].xyz;
            let flame = exp(-age*5.2);
            let glow = exp(-0.215*distance(xz, impact.xz));
            col += hot()*flame*glow*0.84;
            spark += vec3f(1.0, 0.424, 0.112)*flame*(1.15*sparkle(ray, xz, impact, 0.22) + glow*1.47);
        }
        let hit = traffic[m + 2];
        if hit.w < 0.59 {
            spark += arc()*exp(-hit.w*6.0)*sparkle(ray, xz, hit.xyz, 0.24)*0.68;
        }
    }
    let zone = abs(distance(xz, spire().xz) - u[8].w);
    if !collapsed() {
        // Centre the reflection on the curtain so both edges of the
        // full band light up together, even on an oblique approach.
        let radial = fieldContact().xz - spire().xz;
        let delta = xz - spire().xz - radial*(u[8].w/max(0.001, length(radial)));
        let contact = fieldProximity()*exp(-0.079*dot(delta, delta));
        col += arc()*(1.0 - contact)*(0.26*exp(-zone*0.68) + 0.35*exp(-zone*7.0));
        if contact > 0.001 {
            let edge = abs(zone - fieldContact().w);
            let band = 1.0 - smoothstep(-0.06, 0.08, zone - fieldContact().w);
            let trace = exp(-edge*24.0);
            let shift1 = vec2f(1.0 - contact*(0.34*band + 0.27*trace));
            col.g *= shift1.x; col.b *= shift1.y;
            col += fieldRed()*contact*(0.19*exp(-edge*3.1) + 0.16*band + 0.82*trace);
            spark += fieldRed()*contact*(0.34*exp(-edge*1.4) + 0.14*band + 0.65*trace);
        }
    }
    if blasting() {
        let t = blastTime();
        let dBlast = distance(xz, chargePos().xz);
        let toCase = (chargePos().xz - xz)/max(0.01, dBlast);
        let flash = exp(-t*5.7 - dBlast*0.046);
        let shine = pow(sat(dot(normalize(refl.xz), toCase)), 24.0)*wet;
        col += vec3f(1.0, 0.76, 0.46)*flash*(0.76 + 2.35*shine);
        col += hot()*exp(-t*2.8 - dBlast*0.061)*1.82;
        col *= 0.59 + 0.41*smoothstep(1.0, 10.0, dBlast + soil.a*2.0);
        // Light escaping the hole catches the torn, inward-facing wall.
        // Keep the sheltered floor in shadow as the exposed seams cool.
        if dBlast < 1.46*pitRadius() {
            let r = dBlast/pitRadius();
            let inside = 1.0 - smoothstep(0.68, 1.08, r);
            let depth = smoothstep(0.15, 4.0, -p.y);
            let crust = dirt*(1.0 - smoothstep(1.0, 1.4, r + 0.17*(wr.g - 0.5)));
            shelter = depth*inside;
            col *= 1.0 - crust*(0.31 + 0.64*depth);
            // Streaks follow ejected earth radially. Vary their width
            // along the slope rather than lighting each grain separately.
            let bands = sample_level(storm, toCase*0.31 + xz*0.009, lod).rg;
            let roughness = 0.51*wr.g + 0.32*lo.g + 0.17*soil.b;
            let fault = roughness + 0.74*(bands.g - 0.5);
            let wall = sat(dot(substrate.xz, toCase))*(1.0 - smoothstep(0.88, 1.05, r));
            wall *= smoothstep(0.37, 0.70, r);
            let seam = abs(p.y + 1.75 + 2.35*(fault - 0.5));
            let fissure = exp(-seam*4.4);
            let strata = exp(-abs(p.y + 3.5 + 1.1*(roughness - 0.5))*6.0);
            let heat = exp(-t*0.35)*crust*(0.32 + 0.91*smoothstep(0.28, 0.78, fault));
            let light = wall*(0.88 + 3.6*fissure + 1.3*strata) + 0.12*inside;
            col += vec3f(1.0, 0.184, 0.031)*heat*light;
            col += vec3f(0.68, 0.39, 0.09)*heat*fissure*wall;
            let ejecta = smoothstep(0.89, 1.07, r)*(1.0 - smoothstep(1.09, 1.4, r));
            col *= 1.0 - ejecta*(0.17 + 0.54*smoothstep(0.43, 0.69, bands.r));
            col += vec3f(1.0, 0.65, 0.24)*exp(-t*2.53)*inside*(1.0 + 3.0*wall);
        }
        if collapsed() && u[368].x > 0.0 {
            for i in 0..24 {
                let mark = u[972 + i];
                if mark.w > 0.7 || impactPower(i) < 0.01 {
                    continue;
                }
                let r = distance(xz, mark.xz);
                let light = impactPower(i)*exp(-mark.w*7.0 - r*0.45);
                col += hot()*light*(0.32 + 0.57*wet);
            }
        }
    } else if fuseSeconds() > 0.0 {
        let dBomb = distance(xz, chargePos().xz);
        let pulse = exp(-fract(-fuseSeconds()*(select(1.0, 4.0, fuseSeconds() < 1.6)))*5.0);
        col *= 0.47 + 0.53*smoothstep(0.24, 0.56, dBomb);
        col += hot()*((0.09 + 0.29*pulse)*exp(-dBomb*1.64) + 0.77*exp(-abs(dBomb - 14.0)*6.0));
    } else if u[5].y == 1.0 {
        let atBase = distance(xz, spire().xz);
        let guide = 1.0 - smoothstep(12.0, 27.0, distance(eye().xz, spire().xz));
        let marks = 0.30
            + 0.70*smoothstep(0.10, 0.12, fract(atan2(p.z - spire().z, p.x - spire().x + 0.0001)*2.54648));
        col += vec3f(0.35, 0.68, 1.0)*guide*(marks*exp(-abs(atBase - 3.0)*19.0) + 0.19*exp(-atBase*1.5));
    }
    // Light from the shell splashes catches the broken patches of water.
    let flick = sample_level(storm, xz*vec2f(0.07, 0.67) + seconds()*0.009, lod).b;
    spark *= wet*(0.17 + 1.94*smoothstep(0.427, 0.68, flick + wave.x));
    let haze = (1.0 - exp(-d*0.027))*(1.0 - 0.81*shelter);
    let fog = fogTint() + (lo.r - 0.5)*0.12 + (wr.r - 0.5)*0.037;
    let land = mix(col, fog, haze) + spark*(1.03 - 0.42*haze);
    if calm() > 0.0 {
        let footprints = 0.0;
        let reflection = 0.0;
        let ringsAtFeet = 0.0;
        let viewer = normalize(xz - eye().xz);
        let skyLight = pow(1.0 - sat(-ray.y), 1.81);
        let sheen = (0.39 + 0.61*water)*(1.0 - 0.43*upland);
        let ground = col*mix(vec3f(0.56, 0.669, 0.782),vec3f(1.0),bank);
        ground += vec3f(0.16,0.18,0.22)*smoothstep(0.59,0.87,runoff)*glint*bank;
        let rippled = rings(xz*4.25, 44.0).y + rings(xz*3.47, 23.0).y;
        ground += vec3f(0.318, 0.426, 0.55)*sheen*rippled*(1.0 - smoothstep(4.0, 13.0, d));
        ground += vec3f(0.29, 0.375, 0.457)*sheen*skyLight*(0.45 + flow.x + flick*0.27);
        ground += vec3f(0.43, 0.204, 0.059)*sheen*pow(sat(dot(viewer, -line[1].xy*0.67 + line[1].zw*0.74)), 19.0)*flick;
        // The soft body reflection is broad. At close range add a
        // narrow contact only beneath a grounded heel or forefoot.
        let nearLine = line[5].x > 0.5 && distance(eye().xz, line[8].xz) < 116.0;
        if d < 9.0 {
            let contact = 0.0;
            for i in 0..22 {
                if i < 10 && !nearLine {
                    continue;
                }
                if i >= 10 + i32(line[5].y)*2 {
                    break;
                }
                // Rings stay behind in the puddle, even after the
                // walker has lifted this foot and set the next one down.
                let mark = line[975 + i];
                if mark.w < 0.67 {
                    let offset = xz - mark.xz;
                    let r2 = dot(offset, offset);
                    if r2 < 0.39 {
                        let wavelet = (sqrt(r2) - 0.067 - mark.w*0.80)*94.0;
                        let fade = smoothstep(0.0, 0.05, mark.w)*(1.0 - smoothstep(0.10, 0.67, mark.w));
                        ringsAtFeet += cos(wavelet)*exp(-abs(wavelet)*0.17)*fade;
                    }
                }
                let sole = line[953 + i];
                let delta = xz - sole.xz;
                let r2 = dot(delta, delta);
                if r2 > 0.145 || sole.w > 0.5 {
                    continue;
                }
                let weight = 1.0 - smoothstep(0.012, 0.139, sole.y - p.y);
                contact = max(contact, weight*exp(-r2*62.0));
            }
            ground *= 1.0 - 0.77*contact;
        }
        if line[5].x > 0.5 {
            ground = mirrorLine(ground, p, viewer, wave, sheen*water);
            ground *= 1.0 - 0.71*rankShade(xz);
        }
        if nearLine {
            for i in 0..5 {
                let root = line[8 + i*2].xyz;
                let rel = root.xz - eye().xz;
                let r = distance(root.xz, xz);
                let forward = dot(viewer, rel);
                let across = abs(dot(vec2f(viewer.y, -viewer.x), rel) + wave.x*0.59 + 0.26*(flick - 0.45));
                // Mirror a human-height silhouette about this puddle.
                // Looking downhill shortens the reflection, and a bank
                // between the viewer and the feet breaks it entirely.
                let height = p.y - root.y + (eye().y - p.y)*(forward/max(0.02, distance(xz, eye().xz)) - 1.0);
                let echo = 1.0 - smoothstep(0.053, 0.302, across);
                echo *= smoothstep(-0.09, 0.12, height)*(1.0 - smoothstep(1.37, 1.97, height));
                echo *= 1.0 - smoothstep(0.035, 0.22, abs(p.y - root.y));
                reflection = max(reflection, echo*water);
                footprints = max(footprints, exp(-r*r*5.2));
            }
            if line[4].z > 0.0 {
                for i in 921..923 {
                    let spot = line[i];
                    if spot.w >= 1.0 {
                        continue;
                    }
                    let r = distance(spot.xz, xz);
                    let pulse = (r - spot.w*0.91)*64.0;
                    ringsAtFeet += cos(pulse)*exp(-abs(pulse)*0.19)*(1.0 - spot.w);
                }
            }
            ground *= 1.0 - fogLift()*max(0.78*footprints, 0.48*sheen*reflection);
            for i in 0..12 {
                let hit = line[420 + 3*i];
                if hit.w < 0.31 {
                    let source = line[456 + i].xyz;
                    let falloff = 1.0/(1.0 + 0.054*distance(eye(), source));
                    ground += vec3f(0.085, 0.42, 0.83)*exp(-hit.w*12.0)*sheen*falloff*sparkle(ray, xz, source, 0.26);
                }
            }
        }
        ground += vec3f(0.185, 0.222, 0.259)*ringsAtFeet*sheen;
        ground += vec3f(0.394, 0.523, 0.654)*(0.4 + sheen)*smoothstep(0.044, 0.144, length(wave));
        land = mix(land, roadMist(p, d, ground), calm());
    }
    return land;
}

fn terrainFragment(pixel: TerrainVertex) -> vec4f {
    let color = vec4f(0.0);
    let d = distance(pixel.surface, eye());
    let ray = normalize(pixel.surface - eye());
    let c = landscape(pixel, ray, pixel.surface, d);
    color = vec4f(mix(c, fogTint(), (1.0 - calm())*smoothstep(83.0, 188.0, d)), 1.0);
    return color;
}
