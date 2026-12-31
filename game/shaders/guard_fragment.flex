fn stitch(x: f32) -> f32 {
    return sin(x)*(1.0 - smoothstep(0.42, 3.8, fwidth(x)));
}

fn guardFragment(pixel: GuardVertex) -> vec4f {
    let grad = surfaceGrad(pixel.localPos);
    let color = vec4f(0.0);
    let n = normalize(pixel.surfaceNormal);
    let v = normalize(eye() - pixel.worldPos);
    if dot(n, v) < 0.0 {
        n = -n;
    }
    let d = distance(pixel.worldPos, eye());
    let p = pixel.localPos;
    let cold = vec3f(0.69, 0.85, 1.0);
    let gold = vec3f(1.0, 0.57, 0.267);
    let armour = pixel.kind == 1 || pixel.kind == 3 || pixel.kind == 4;
    let tooth = pixel.kind == 7;
    let glove = pixel.kind == 8;
    if drawData.variant.x == 2 && tooth {
        // Draw the edge past the belt, keeping hilt and glove full size.
        let drawn = line[397 + 4*(-2 - pixel.wearer)].w;
        if dot(p, normalize(vec3f(-0.575, 0.092, -0.813))) > 0.092 + 0.248*drawn {
            discard;
        }
    }
    let cap = pixel.part == 1 && p.y > 1.711;
    let uv = vec2f(p.x + p.z*0.59, p.y - 0.32*p.z);
    if cap {
        uv = p.xz;
    }
    let lod = clamp(log2(max(0.05, d)*0.78), 0.0, 3.8);
    let wear = sample_level(mud, uv*1.41, lod);
    let grit = sample_level(storm, uv*3.23, lod + 0.6).rgb - 0.5;
    let ridge = stitch((p.x + 0.54*p.z)*1130.0 + p.y*177.0);
    let bias = stitch((p.y - p.x - 0.36*p.z)*1081.0);
    let fold = stitch((p.x + p.z*0.34)*377.0 + wear.g*4.0);
    let veins = stitch(uv.y*913.0 + sin(uv.x*211.0) + grit.r*2.0);
    let fibre = select(0.07*ridge*bias, 0.105*ridge + 0.18*fold, pixel.kind == 2);
    let wet = select(0.27, 0.68, armour);
    if glove {
        wet = 0.48;
    }
    if pixel.kind == 9 {
        wet = 0.03;
    }
    if pixel.kind == 6 {
        wet = 0.085;
    }
    if tooth {
        wet = 0.44;
    }
    // Beads catch a tiny sharp image of the sky on the lacquer.
    let grid = uv*vec2f(273.0, 236.0);
    let drop = fract(grid) - 0.5;
    let h = hash2(floor(grid));
    drop.x += 0.43*(h - 0.5);
    drop.y += 0.36*(fract(h*15.0) - 0.5);
    let bead = (1.0 - smoothstep(0.042, 0.169, length(drop)))*step(0.61, h)*(1.0 - smoothstep(1.7, 4.2, d));
    let grain = vec3f(wear.rg - 0.5, grit.x);
    let rough = select(0.181, 0.112, armour);
    if tooth || pixel.kind == 4 {
        rough = 0.053;
    }
    n = normalize(n + rough*(grain + grit*0.64) + 0.86*bead*vec3f(drop.x, drop.y, 0.0));
    let edge = pow(1.0 - sat(dot(v,n)),3.6);
    let shadow = mix(0.69, 1.0, smoothstep(0.0, 0.53, p.y));
    if drawData.variant.x >= 2 {
        shadow = 1.0;
    }
    if pixel.part == 1 && p.y < 1.726 {
        shadow *= 0.69;
    }
    if pixel.part == 0 && p.y > 1.40 {
        shadow *= 0.72;
    }
    let dye = pixel.pigment*(0.92 + 0.24*wear.b + 0.31*grit.b + fibre);
    let metal = select(0.0,0.38,armour);
    let finish = 0.77 - 0.67*wet - 0.11*bead + 0.10*grit.g;
    if tooth {
        let marble = 0.86 + 0.22*wear.b + 0.039*veins;
        dye = pixel.pigment*marble*(1.0 + 0.19*smoothstep(0.04,0.31,-p.z));
        finish = 0.30;
    }
    if pixel.kind == 4 {
        dye = mix(dye,vec3f(0.57,0.65,0.73),0.49);
        metal = 0.76;
        finish = 0.21;
    }
    let radiance = engine_radiance(pixel.worldPos,n,dye,finish,metal,wet*0.39,shadow);
    if tooth {
        // Light scatters through the thin, pale bevel even with the
        // sun behind a fragment of the fallen spire.
        let bevel = smoothstep(-0.16,0.77,n.y);
        let through = engine_sky_light(vec3f(0.0,1.0,0.0))*vec3f(1.0,0.79,0.56);
        radiance += through*pow(dye,vec3f(2.2))*(1.15 + 2.1*bevel);
    }
    let base = engine_display(radiance);
    if pixel.kind == 5 {base = pixel.pigment*0.98;}
    if drawData.variant.x < 2 {
        base *= 0.94 + 0.115*hash(f32(pixel.wearer) + 19.0);
        // At rifle range the wet edge is narrower than a pixel.
        // Broaden the sky highlight over the brim and shoulder plates.
        let rim = smoothstep(9.0, 24.0, d)*smoothstep(1.13, 1.53, p.y);
        base += cold*rim*(0.19*edge + sat(n.y)*(select(0.13, 0.32, cap)));
    }
    if drawData.variant.x == 3 && pixel.kind == 13 {
        base = fieldSuit(pixel.kind, pixel.pigment, p, 0, n, pixel.worldPos, d, grad);
    }
    // The first-person mesh can hide the spark at a successful parry.
    // Light both wet blades and the glove from the same crossing point.
    let clash = line[7];
    if clash.w < 0.14 && d < 1.6 {
        let delta = clash.xyz - pixel.worldPos;
        let r = length(delta);
        let facing = sat(dot(n, delta)/max(r, 0.001));
        let flash = exp(-clash.w*30.0);
        let spill = (0.27 + 0.73*facing)*exp(-9.0*r);
        let steel = select(0.26, 1.0, (tooth || pixel.kind == 4));
        base += flash*(gold*spill*1.24 + vec3f(1.0, 0.69, 0.24)*steel*3.1*exp(-33.0*r));
    }
    if line[5].z > 0.0 && d < 34.0 {
        for i in 0..12 {
            let b = 420 + i*3;
            let spark = line[b];
            if spark.w > 0.27 {
                continue;
            }
            let delta = line[456 + i].xyz - pixel.worldPos;
            let light = exp(-spark.w*13.0 - length(delta)*3.2)*sat(dot(n, normalize(delta)));
            base += vec3f(0.19, 0.674, 1.0)*light*0.127/(0.29 + dot(delta, delta)*3.0);
        }
    }
    let force = line[3].y;
    if drawData.variant.x == 3 {
        if force > 0.0 {
            let along = dot(p, normalize(vec3f(-0.575, 0.092, -0.813)));
            let inside = along - (0.337 - 0.245*bladeFeed());
            if inside > 0.036 {
                discard;
            }
            let heat = (0.36 + 0.65*force)*line[3].z;
            base *= 1.0 - 0.61*smoothstep(0.0, 0.034, inside);
            base += pressureLight()*heat*(1.12*exp(-abs(inside)*93.0) + 0.33*exp(-abs(inside)*9.0));
        }
        color = vec4f(base, 1.0);
        return color;
    }
    if pixel.wearer == i32(line[4].w) && force > 0.0 {
        let light = knifeContact().xyz - pixel.worldPos;
        let diffuse = 0.32 + 0.68*sat(dot(n, normalize(light)));
        base += pressureLight()*(0.29 + force*0.84)*diffuse*exp(-6.5*length(light));
    }
    color = vec4f(roadMist(pixel.worldPos, d, base), 1.0);
    return color;
}
