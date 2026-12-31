struct AirFxVertex {
    position: vec4f,
    uv: vec2f,
    glow: vec4f,
    seed: f32,
    style: i32
}

// Billboard smoke and camera-facing strips follow the actual simulation
// history. All times are in game seconds, including the pause and the ramp.
fn jetBlue() -> vec3f {return vec3f(0.236, 0.541, 1.0);}
fn gold() -> vec3f {return vec3f(1.0, 0.51, 0.142);}
fn sprite(output: AirFxVertex, p: vec3f, size: vec2f, a: f32) -> AirFxVertex {
    let c = clipPoint(p);
    if c.w < 0.18 {
        return output;
    }
    let shift1 = rot(a)*(output.uv*size)*focal()*vec2f(1.0/aspect(), 1.0);
    c.x += shift1.x; c.y += shift1.y;
    output.position = c;
    return output;
}

fn strip(output: AirFxVertex, a: vec3f, b: vec3f, ra: f32, rb: f32) -> AirFxVertex {
    let A = clipPoint(a);
    let B = clipPoint(b);
    if min(A.w, B.w) < 0.14 {
        return output;
    }
    let axis = (A.xy/A.w - B.xy/B.w)*viewport();
    let side = vec2f(-axis.y, axis.x)/max(0.001, length(axis));
    let t = 0.5 + 0.5*output.uv.y;
    let c = mix(A, B, t);
    let shift1 = side*output.uv.x*max(c.w*1.52/viewport().y, mix(ra, rb, t)*focal())*vec2f(1.0/aspect(), 1.0);
    c.x += shift1.x; c.y += shift1.y;
    output.position = c;
    return output;
}

fn landing(output: AirFxVertex, i: i32, j: i32) -> AirFxVertex {
    let ship = traffic[1 + 2*i];
    let d = distance(ship.xyz, eye());
    if d > 148.0 || ship.y > 105.0 {
        return output;
    }
    let power = ship.w;
    let fade = (1.0 - smoothstep(66.0, 128.0, d))*exp(-d*0.0054);
    let h = hash(output.seed + 24.0);
    let side = select(-1.0, 1.0, j%2 == 0);
    if j < 12 {
        if power < 0.01 {
            return output;
        }
        let z = select(1.98, -1.98, j%4 < 2);
        let p = shipPoint(i, vec3f(side*5.36, 0.584, z));
        let axis = shipTurn(i, vec3f(0.0, -1.0, 0.035));
        let w = power*(0.94 + 0.08*cos(seconds()*72.0 + f32(j)));
        let tint = jetBlue()*(w*fade);
        if j < 4 {
            output.glow = vec4f(tint*1.68, 0.0);
            output = sprite(output, p + axis*0.29, vec2f(3.12), 0.0);
        } else if j < 8 {
            output.style = 1;
            output.glow = vec4f(tint*1.43, 0.0);
            output = strip(output, p, p + axis*(2.5 + 2.9*w), 0.83, 0.42);
        } else {
            output.style = 4;
            output.glow = vec4f(tint*0.37, 0.0);
            output = strip(output, p, p + axis*(4.7 + 6.6*w), 1.04, 2.24);
        }
        return output;
    }
    if j < 14 {
        let p = shipPoint(i, vec3f(side*5.36, 2.663, 4.33));
        output.glow = vec4f(jetBlue()*power*fade*0.91, 0.0);
        output = sprite(output, p, vec2f(2.94), 0.0);
        return output;
    }
    if j < 20 {
        let unit = (j - 14)%3;
        let at = select(vec3f(select(-5.36, 5.36, unit == 1), 1.79, -3.78), vec3f(0.0, 0.61, -7.12), unit == 0);
        let p = shipPoint(i, at);
        let aim = shipTurn(i, normalize(vec3f(-0.016*at.x, -0.77, -1.0)));
        let facing = sat(dot(normalize(eye() - p), aim));
        output.glow = vec4f(vec3f(1.0, 0.835, 0.591)*(0.34 + 0.68*power)*fade, 0.0);
        if j < 17 {
            output.glow *= 0.74 + 1.3*facing;
            output = sprite(output, p, vec2f(1.69), 0.0);
        } else {
            output.style = 4;
            output.glow *= 0.14 + 0.24*facing;
            output = strip(output, p, p + aim*(13.0 + 9.0*power), 0.48, 2.09);
        }
        return output;
    }
    if j < 25 {
        let p = select(vec3f(side*8.19, 3.051, select(2.7, 0.61, j < 22)), vec3f(0.0, 4.57, 1.56), j == 24);
        output.glow = vec4f(vec3f(1.0, 0.074, 0.015)*(0.54 + shipFlash(i)*2.1)*fade, 0.0);
        output = sprite(output, shipPoint(i, p), vec2f(1.491), 0.0);
        return output;
    }
    if ship.y > 10.0 || power < 0.03 {
        return output;
    }
    // The four columns of downward exhaust spread along the wet ground.
    let slow = power*(1.0 - smoothstep(1.0, 10.0, ship.y));
    let a = output.seed*2.39 + seconds()*0.88;
    let t = fract(seconds()*(0.58 + 0.47*h) + hash(output.seed*4.77));
    let hub = shipPoint(i, vec3f(side*5.36, 0.0, select(1.98, -1.98, j%4 < 2)));
    let p = hub + vec3f(cos(a), 0.0, sin(a))*(0.62 + 7.61*t);
    p.y = groundAt(p.xz) + (0.17 + 0.16*h + 1.42*t*t);
    // Jet wash spreads around the shell. Its billboards are large
    // enough to leak across a wall when seen from inside a closed bay.
    let local = deckPoint(i, p);
    if abs(local.x) < 2.17 && local.z > -3.81 && local.z < 4.2 {
        return output;
    }
    if hulls[600 + i].w > 0.5 && (hulls[600 + i].x == 0.0 || local.z < 4.2) {
        return output;
    }
    if j < 66 {
        output.style = 2;
        let alpha = fade*slow*(0.39 + 0.22*h)*sin(t*PI());
        output.glow = vec4f(mix(vec3f(0.718, 0.759, 0.809), vec3f(0.392, 0.343, 0.315), t), alpha);
        output = sprite(output, p, vec2f(1.32 + t*3.48, 0.65 + 1.74*t), h*0.6 - 0.3);
    } else {
        output.style = 3;
        output.glow = vec4f(vec3f(0.591, 0.653, 0.78)*slow*fade*0.52*(1.0 - t), 0.0);
        p.y = 0.12 + sin(PI()*t)*1.46*h;
        output = strip(output, p, p - vec3f(cos(a), 0.21, sin(a))*0.46, 0.031, 0.009);
    }
    return output;
}

// The history is newest first. A negative age ends a partially filled trail.
fn drift(p: vec4f, h: f32) -> vec3f {
    let t = p.w;
    return p.xyz
        + vec3f(0.69*t + 0.094*sin(p.z*1.74)*t, (0.63 + 0.22*sin(p.x*1.14 + h))*t, 0.22*t + 0.10*t*sin(p.y + h));
}

fn trail(output: AirFxVertex, m: i32, j: i32, tip: vec4f, contact: vec4f) -> AirFxVertex {
    let point = j%32;
    let p = traffic[m + 4 + point];
    if p.w < 0.0 || p.w > 1.49 {
        return output;
    }
    let t = p.w;
    let d = distance(p.xyz, eye());
    let fade = (1.0 - smoothstep(0.24, 1.49, t))*(1.0 - smoothstep(86.0, 155.0, d));
    let spent = t < contact.w && contact.w < 100.0;
    let w = ((select(0.14, 0.11, spent)) + 0.46*t)*(select(1.0, 0.67, traffic[m + 36].w >= 8.0));
    let tint = select(vec3f(0.919, 0.887, 0.826), mix(vec3f(0.245, 0.224, 0.205), vec3f(0.695, 0.58, 0.47), exp(-t*3.1)), spent);
    tint = mix(tint, fogTint(), 1.0 - exp(-d*0.006));
    let a = drift(p, 0.0);
    if j < 32 {
        let newer = vec4f(tip.xyz, 0.0);
        if point != 0 {
            newer = traffic[m + 3 + point];
        }
        let b = drift(newer, 0.0);
        if length(a - b) < 0.016 || (point == 0 && tip.w > 2.5) {
            return output;
        }
        output.style = 5;
        output.glow = vec4f(tint, (select(0.64, 0.52, spent))*fade);
        output = strip(output, a, b, w, max(0.095, w - 0.023));
    } else {
        // A sample moves through the ring every two ticks. Anchor the
        // shape of each little cloud to its birth position, not its index.
        output.seed = hash2(p.xz + p.y*0.23)*18.5;
        let h = hash(output.seed*1.48);
        output.style = 2;
        output.glow = vec4f(tint, (0.36 + 0.18*h)*fade);
        output = sprite(output, a + vec3f(0.08, h - 0.5, 0.07)*(t + 0.1), vec2f(w*2.75 + h*0.28), h*5.0 + t*0.34);
    }
    return output;
}

fn flying(output: AirFxVertex, j: i32, tip: vec4f, speed: vec4f, nozzle: vec4f, size: f32) -> AirFxVertex {
    if tip.w > 2.5 {
        return output;
    }
    let axis = normalize(select(speed.xyz, nozzle.xyz, tip.w > 1.5));
    let p = tip.xyz;
    let spent = tip.w > 1.5;
    let h = hash(output.seed + 15.0);
    let heat = select(1.0, 0.12 + 1.23*nozzle.w, spent);
    let d = distance(p, eye());
    let fade = exp(-d*0.0035)*sqrt(size);
    let rear = p - axis*(1.75*size);
    let tint = select(gold(), vec3f(1.0, 0.284, 0.037), spent);
    if j == 64 {
        output.glow = vec4f(tint*fade*heat*1.38, 0.0);
        output = sprite(output, rear, vec2f(select(2.55, 1.12 + 1.78*nozzle.w, spent))*size, 0.0);
    } else if j == 65 {
        output.style = 1;
        output.glow = vec4f(tint*fade*heat*3.63, 0.0);
        output = strip(output, rear, rear - axis*(select(3.21 + 0.53*sin(seconds()*74.0), 0.42 + 2.98*nozzle.w, spent))*size, 0.24*size, 0.052*size);
    } else if j == 66 {
        output.style = 3;
        output.glow = vec4f(vec3f(1.0, 0.93, 0.74)*fade*1.61, 0.0);
        output = strip(output, p - axis*0.27, rear - axis*0.35, 0.059, 0.096);
    } else if j == 67 {
        output.glow = vec4f((select(gold(), jetBlue(), spent))*fade*0.71, 0.0);
        output = sprite(output, p - axis*0.34, vec2f(1.06), 0.0);
    } else {
        let t = fract(seconds()*3.21 + h);
        let a = output.seed*41.0;
        let off = vec3f(cos(a), sin(a), h - 0.5);
        let b = rear + off*t*(select(0.42, 1.4, spent)) - axis*t*(select(4.15, 5.1, spent));
        output.style = 3;
        output.glow = vec4f((select(gold(), jetBlue(), spent && h < 0.38))*fade*(1.0 - t)*1.88, 0.0);
        output = strip(output, b, b - axis*(0.13 + h*0.56), 0.032, 0.014);
    }
    return output;
}

fn deflection(output: AirFxVertex, j: i32, hit: vec4f, normal: vec3f) -> AirFxVertex {
    let t = hit.w;
    if t > 0.77 {
        return output;
    }
    let h = hash(output.seed*7.9);
    let c = vec3f(0.168, 0.568, 1.0);
    if j < 3 {
        if j == 0 {
            output.glow = vec4f(c*exp(-t*7.0)*1.18, 0.0);
            output = sprite(output, hit.xyz + normal*0.09, vec2f(8.9 + 5.0*t), 0.0);
        } else if j == 1 {
            output.glow = vec4f(vec3f(0.71, 0.91, 1.0)*exp(-t*13.0)*2.35, 0.0);
            output = sprite(output, hit.xyz + normal*0.19, vec2f(2.4 + 3.0*t), 0.0);
        } else {
            output.glow = vec4f(c*exp(-t*13.0)*1.34, 0.0);
            output = sprite(output, hit.xyz, vec2f(10.61, 0.36), 0.0);
        }
        return output;
    }
    let a = output.seed*2.39;
    let tangent = normalize(cross(normal, select(vec3f(1.0, 0.0, 0.0), vec3f(0.0, 1.0, 0.0), abs(normal.y) < 0.9)));
    let dir = tangent*cos(a) + cross(normal, tangent)*sin(a);
    let v = dir*(4.1 + 21.4*h) + normal*(2.0 + 12.0*hash(output.seed*3.37));
    let p = hit.xyz + v*(1.0 - exp(-t*2.9))*0.345 - vec3f(0.0, 5.2*t*t, 0.0);
    output.style = 3;
    output.glow = vec4f(mix(c, vec3f(0.67, 0.931, 1.0), h)*exp(-t*4.0)*1.76, 0.0);
    output = strip(output, p, p - (v*exp(-t*2.9) - vec3f(0.0, 10.4*t, 0.0))*0.033, 0.065, 0.016);
    return output;
}

fn explosion(output: AirFxVertex, j: i32, at: vec3f, t: f32) -> AirFxVertex {
    if t > 1.92 {
        return output;
    }
    let h = hash(output.seed + 0.98);
    let a = output.seed*2.39;
    let q = hash(output.seed*8.41);
    let base = at + vec3f(0.0, 0.58, 0.0);
    let f = vec3f(cos(a), 0.0, sin(a));
    let fade = 1.0 - smoothstep(84.0, 143.0, distance(at, eye()));
    if j < 22 {
        // A dirty column climbs through the sparks and blows downwind.
        output.style = 2;
        let life = t - q*0.21;
        if life < 0.0 {
            return output;
        }
        let p = base + f*(0.36 + 1.9*h + life*1.34) + vec3f(1.39*life, (1.9 + 4.4*q)*life, 0.0);
        let r = 0.45 + 1.35*h + life*2.05;
        let smoke = mix(vec3f(0.145, 0.126, 0.112), fogTint(), smoothstep(0.12, 2.32, life)*0.81);
        output.glow = vec4f(smoke + hot()*exp(-life*6.0)*0.87, fade*(1.0 - smoothstep(0.63, 1.92, life))*0.79);
        output = sprite(output, p, vec2f(r, r*1.22), h*3.0 + t*0.44);
    } else if j < 43 {
        if t > 0.64 {
            return output;
        }
        output.style = 6;
        let phase = sqrt(t);
        let p = base + f*(0.23 + phase*(0.8 + 3.45*q)) + vec3f(0.0, (0.58 + 6.6*h)*phase, 0.0);
        let r = 0.57 + 1.53*phase + q;
        output.glow = vec4f(vec3f(1.0, 0.331, 0.059)*(1.32 - 0.28*t), fade*(1.0 - smoothstep(0.06, 0.46 + 0.17*q, t)));
        output = sprite(output, p, vec2f(r, r*(0.9 + 0.3*h)), h*5.7 + t*0.74);
    } else if j == 43 {
        if t > 0.85 {
            return output;
        }
        output.glow = vec4f(gold()*exp(-t*7.2)*fade*2.14, 0.0);
        output = sprite(output, base + vec3f(0.0, t*4.0, 0.0), vec2f(9.2 + 7.7*t), 0.0);
    } else {
        let life = t - h*0.056;
        if life <= 0.0 || life > 0.84 {
            return output;
        }
        let v = f*(5.0 + 17.0*h) + vec3f(0.0, 3.8 + 21.0*q, 0.0);
        let p = base + v*(1.0 - exp(-life*2.0))*0.5 - vec3f(0.0, 7.5*life*life, 0.0);
        if p.y < 0.0 {
            return output;
        }
        output.style = 3;
        output.glow = vec4f(mix(gold(), vec3f(1.0, 0.82, 0.437), h)*fade*exp(-life*3.2)*2.8, 0.0);
        output = strip(output, p, p - (v*exp(-life*2.0) - vec3f(0.0, 15.0*life, 0.0))*0.031, 0.058, 0.009);
    }
    return output;
}

// This flash and the drifting puff stay at the tube, even after recoil
// or a hit that knocks the shooter down. The moving motor has its own jet.
fn backblast(output: AirFxVertex, j: i32, t: f32, source: vec4f, speed: vec3f) -> AirFxVertex {
    if source.w < 8.0 || t > 1.3 {
        return output;
    }
    let axis = normalize(speed);
    let rear = source.xyz - 1.56*axis;
    let h = hash(output.seed + 2.7);
    let q = hash(output.seed*9.24);
    let flash = exp(-t*29.0);
    if j == 0 {
        output.glow = vec4f(vec3f(1.0, 0.51, 0.19)*flash*1.3, 0.0);
        output = sprite(output, rear, vec2f(1.33), 0.0);
    } else if j == 1 {
        output.style = 1;
        output.glow = vec4f(vec3f(1.0, 0.53, 0.2)*flash*2.7, 0.0);
        output = strip(output, rear, rear - axis*(1.37 + 3.0*t), 0.106, 0.54);
    } else if j < 11 {
        if t > 0.29 {
            return output;
        }
        output.style = 3;
        let v = vec3f(h - 0.5, q - 0.5, 0.2)*5.0 - axis*(7.0 + q*10.0);
        let p = rear + v*t - vec3f(0.0, t*t*6.0, 0.0);
        output.glow = vec4f(gold()*(1.0 - t/0.29)*0.93, 0.0);
        output = strip(output, p, p - v*0.018, 0.021, 0.005);
    } else {
        let life = t - q*0.067;
        if life < 0.0 {
            return output;
        }
        let a = output.seed*2.39;
        let push = (1.0 - exp(-life*6.0))*(0.32 + 2.37*h);
        let p = rear - axis*push + vec3f(cos(a), 0.0, sin(a))*push*0.34;
        p.y = max(p.y, groundAt(p.xz) + 0.14) + life*(0.38 + q*0.86);
        p.x += life*0.91;
        output.style = 2;
        let dust = mix(vec3f(0.64, 0.62, 0.59), vec3f(0.29, 0.25, 0.24), h*0.78);
        output.glow = vec4f(dust + gold()*flash, 0.57*(1.0 - smoothstep(0.15, 1.25, life)));
        output = sprite(output, p, vec2f(0.148 + 0.54*h + life*0.86), a + t*0.6);
    }
    return output;
}

// Dirty propellant smoke and glowing debris. The fireball stays at the
// impact while the two burning sections leave separate trails in the wind.
fn rupture(output: AirFxVertex, i: i32, j: i32) -> AirFxVertex {
    let slot = hullSlot(i);
    let scar = hulls[slot];
    let damageState = hulls[slot + 1];
    if damageState.x <= 0.0 {
        return output;
    }
    output.seed = f32(i*313 + j) + 0.76;
    let h = hash(output.seed);
    let q = hash(37.51 + output.seed);
    let a = output.seed*2.39996;
    let outwards = vec3f(cos(a), 2.0*q - 1.0, sin(a));
    let t = scar.w;
    if damageState.x < 1.0 {
        if t > 0.39 || j > 39 {
            return output;
        }
        if j == 0 {
            output.glow = vec4f(vec3f(1.0, 0.51, 0.19)*exp(-t*14.0)*3.0, 0.0);
            output = sprite(output, scar.xyz, vec2f(4.6), 0.0);
            return output;
        }
        let v = outwards*(8.0 + 31.0*h);
        let p = scar.xyz + v*(1.0 - exp(-4.0*t))*0.25;
        output.style = 3;
        output.glow = vec4f(vec3f(1.0, 0.493, 0.114)*exp(-t*6.8), 0.0);
        output = strip(output, p, p - v*0.021, 0.064, 0.013);
        return output;
    }
    if j < 104 {
        if t < 1.94 {
            output = explosion(output, j, scar.xyz, t);
        }
        return output;
    }
    if t > 25.0 {
        return output;
    }
    let side = (j - 104)%2;
    let joint = select(max(1, i32(damageState.y + 0.5)), 0, side == 0);
    let part = jointSlot(i, joint);
    let origin = hulls[part];
    let fade = (1.0 - smoothstep(80.0, 160.0, distance(eye(), origin.xyz)))*(1.0 - smoothstep(12.0, 24.0, t));
    if fade < 0.003 {
        return output;
    }
    if j < 152 {
        let n = (j - 104)/2;
        let v = hulls[slot + 35 + 24*side + n];
        if v.w < 0.0 {
            return output;
        }
        // Anchor the noise to the birth time of the smoke sample.
        output.seed = floor((seconds() - v.w)*60.0 + 0.5) + f32(i + side)*136.77;
        h = hash(output.seed);
        q = hash(output.seed + 19.0);
        let p = v.xyz + vec3f(2.6 + 1.04*h, 3.8 + 1.6*q, 0.5 + q)*v.w;
        p += vec3f(sin(output.seed), 0.73, cos(output.seed))*(0.6 + 0.94*v.w);
        let r = 0.95 + v.w*1.95 + h*0.94;
        output.style = 2;
        let ash = mix(vec3f(0.067, 0.061, 0.061), fogTint(), 0.11 + 0.32*v.w + 0.1*h);
        ash += vec3f(1.0, 0.259, 0.034)*exp(-v.w*5.0)*(0.6 + 0.4*q);
        output.glow = vec4f(ash, fade*(1.0 - smoothstep(0.88, 1.98, v.w))*0.94);
        output = sprite(output, p, vec2f(r, r*1.12), q*6.0 + v.w*0.54);
        return output;
    }
    if j < 174 {
        if t < 0.04 {
            return output;
        }
        let age = fract(t*1.7 + h);
        let p = origin.xyz + outwards*0.87 + vec3f(0.42, 1.86, 0.18)*age;
        p.y = max(p.y, groundAt(p.xz) + 0.21);
        let tint = mix(vec3f(1.0, 0.63, 0.18), vec3f(0.59, 0.069, 0.004), age);
        let r = (0.43 + 0.75*q)*(0.64 + 0.36*sin(age*PI()));
        output.style = 6;
        output.glow = vec4f(tint, fade*(1.0 - age)*0.92);
        output = sprite(output, p, vec2f(r, r*1.52), h*6.28 + 0.58*t);
        return output;
    }
    // A streak of hot fragments leaves the actual travelling metal.
    let n = (j - 174)%11;
    part = jointSlot(i, n);
    origin = hulls[part];
    let life = fract(t*1.78 + q);
    let heat = max(exp(-t*0.74), exp(-max(0.0, origin.w)*5.0));
    if heat < 0.03 {
        return output;
    }
    let p = origin.xyz + outwards*(0.34 + life*1.64);
    let v = hulls[part + 2].xyz;
    output.style = 3;
    output.glow = vec4f(vec3f(1.0, 0.385, 0.062)*fade*heat*(1.0 - life), 0.0);
    output = strip(output, p, p - v*0.036 + outwards*0.241, 0.056, 0.018);
    return output;
}

fn airFxVertex(vertex_index: u32) -> AirFxVertex {
    let output = AirFxVertex(vec4f(0.0), vec2f(0.0), vec4f(0.0), 0.0, 0);
    let k = i32(vertex_index)%6;
    output.uv = vec2f(select(-1.0, 1.0, (k == 1 || k == 2 || k == 4)), select(-1.0, 1.0, (k == 2 || k == 4 || k == 5)));
    let id = i32(vertex_index)/6;
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    output.glow = vec4f(0.0);
    output.style = 0;
    output.seed = f32(id) + 0.28;
    if id < 288*shipTotal() {
        let i = id/288;
        let j = id%288;
        if j < 96 {
            if !lostShip(i) {
                output = landing(output, i, j);
            }
        } else {
            output = rupture(output, i, j - 96);
        }
        return output;
    }
    id -= 288*shipTotal();
    let m = flightSlot(id/288);
    let j = id%288;
    let tip = traffic[m];
    let speed = traffic[m + 1];
    let hit = traffic[m + 2];
    let soil = traffic[m + 3];
    output.seed = f32(j) + floor((seconds() - speed.w)*60.0 + 0.5)*0.783;
    if j < 64 {
        output = trail(output, m, j, tip, hit);
    } else if j < 84 {
        output = flying(output, j, tip, speed, traffic[m + 38], select(1.0, 0.45, traffic[m + 36].w >= 8.0));
    } else if j < 133 {
        output = deflection(output, j - 84, hit, soil.xyz);
    } else if j >= 256 {
        output = backblast(output, j - 256, speed.w, traffic[m + 36], traffic[m + 37].xyz);
    } else if tip.w > 2.5 {
        output = explosion(output, j - 133, tip.xyz, soil.w);
    }
    return output;
}
