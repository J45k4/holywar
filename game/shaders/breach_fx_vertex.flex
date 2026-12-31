// Flashes, hot spall and smoke come from each hole independently. The
// fragments and the rising plume share the ship frame until it breaks up.
fn puff(output: AirFxVertex, at: vec3f, size: vec2f, angle: f32) -> AirFxVertex {
    let c = clipPoint(at);
    if c.w < 0.14 {
        return output;
    }
    let shift1 = rot(angle)*(output.uv*size)*focal()*vec2f(1.0/aspect(), 1.0);
    c.x += shift1.x; c.y += shift1.y;
    output.position = c;
    return output;
}

fn breachStreak(output: AirFxVertex, a: vec3f, b: vec3f, width: f32) -> AirFxVertex {
    let A = clipPoint(a);
    let B = clipPoint(b);
    if min(A.w, B.w) < 0.10 {
        return output;
    }
    let d = (A.xy/A.w - B.xy/B.w)*viewport();
    let side = vec2f(-d.y, d.x)/max(0.001, length(d));
    let c = mix(A, B, output.uv.y*0.5 + 0.5);
    let shift1 = side*output.uv.x*max(width*focal(), 2.4*c.w/viewport().y)*vec2f(1.0/aspect(), 1.0);
    c.x += shift1.x; c.y += shift1.y;
    output.position = c;
    output.style = 3;
    return output;
}

// Draw the actual segment again inside the cabin, where an opaque
// surface would otherwise mask the outdoor tracer pass.
fn passingRound(output: AirFxVertex, id: i32) -> AirFxVertex {
    let k = 40 + id/2*2;
    let head = u[k];
    if head.w == 0.0 {
        return output;
    }
    let a = u[k + 1].xyz;
    let b = head.xyz;
    a.y += u[966].x - u[966].y;
    if abs(b.x) > 4.0 || b.z < 60.3 || a.z > 68.1 || abs(b.y - u[966].x - 1.4) > 4.0 {
        return output;
    }
    let delta = b - a;
    if delta.z > 0.001 {
        a += delta*sat((60.36 - a.z)/delta.z);
    }
    let core = id%2 == 1;
    output.glow = vec4f(select(vec3f(1.0, 0.092, 0.014), vec3f(3.3, 1.52, 0.46), core), 0.0);
    output = breachStreak(output, a, b, select(0.061, 0.017, core));
    return output;
}

fn breachFxVertex(vertex_index: u32) -> AirFxVertex {
    let output = AirFxVertex(vec4f(0.0), vec2f(0.0), vec4f(0.0), 0.0, 0);
    let k = i32(vertex_index)%6;
    output.uv = vec2f(select(-1.0, 1.0, (k == 1 || k == 2 || k == 4)), select(-1.0, 1.0, (k == 2 || k == 4 || k == 5)));
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    output.glow = vec4f(0.0);
    output.style = 0;
    output.seed = 0.0;
    let id = i32(vertex_index)/6;
    if aboard() {
        if id < 240 {
            output = passingRound(output, id);
            return output;
        }
        id -= 240;
    }
    let record = vec2i(hulls[910 + id/72].xy);
    let ship = record.x;
    let j = id%72;
    let slot = boreBase(ship) + 1 + record.y*2;
    let entry = hulls[slot];
    let vector = hulls[slot + 1];
    let age = entry.w;
    let at = entry.xyz;
    let dir = vector.xyz;
    let part = i32(vector.w);
    let own = aboard() && ship == 6;
    let gate = select(hulls[600 + ship].x, hatch(), own);
    let leaf = part == 2 && at.z > 4.17 && abs(at.x) < 1.22 && at.y < 2.4;
    if leaf {
        at.x = at.x*(1.0 - gate*0.49) + sign(at.x)*1.234*gate;
    }
    let up = vec3f(0.0, 1.0, 0.0);
    if own {
        at = vec3f(-at.x, at.y + u[966].x, 64.5 - at.z);
        let shift1 = -dir.xz;
        dir.x = shift1.x; dir.z = shift1.y;
    } else if lostShip(ship) {
        let joint = jointSlot(ship, part);
        let q = hulls[joint + 1];
        at = hulls[joint].xyz + jointTurn(q, at - hulls[1 + part].xyz);
        dir = jointTurn(q, dir);
    } else {
        at = shipPoint(ship, at);
        dir = shipTurn(ship, dir);
        up = shipTurn(ship, up);
    }
    let inside = own || hulls[600 + ship].w > 0.5;
    let dist = distance(eye(), at);
    if dist > 81.0 {
        return output;
    }
    output.seed = f32(slot*79 + j) + 0.48;
    let h = hash(output.seed);
    let q = hash(output.seed*1.07);
    let source = at + dir*(select(-0.26, 0.24, inside));
    let jet = select(-dir, dir, inside);
    let flash = exp(-age*23.0);
    let fade = 1.0 - smoothstep(42.0, 81.0, dist);
    // Spark at the real floor crossing, which can follow the entry by
    // several simulation ticks. The air jet lifts thin strands from the cut.
    if own && j >= 28 && j < 43 {
        let cut = hulls[966 + ship*8 + record.y];
        if cut.w < 0.0 {
            return output;
        }
        let floorHit = vec3f(-cut.x, cut.y + u[966].x + 0.021, 64.5 - cut.z);
        let t = cut.w;
        if j == 28 {
            output.glow = vec4f(vec3f(1.63, 0.454, 0.102)*exp(-t*26.0), 0.0);
            output = puff(output, floorHit, vec2f(0.76), 0.0);
            return output;
        }
        if j < 37 {
            if t > 0.46 {
                return output;
            }
            let v = vec3f(cos(h*6.28), 1.05 + q*2.35, sin(h*6.28))*1.28;
            let p = floorHit + v*t - vec3f(0.0, 4.905*t*t, 0.0);
            if p.y < floorHit.y {
                return output;
            }
            output.glow = vec4f(vec3f(1.58, 0.65, 0.128)*exp(-t*4.3), 0.0);
            output = breachStreak(output, p, p - (v - vec3f(0.0, 9.81*t, 0.0))*0.016, 0.004);
            return output;
        }
        t -= h*0.76;
        if t < 0.0 || t > 1.92 {
            return output;
        }
        let drift = sin(3.26*t + output.seed);
        let p = floorHit + vec3f(0.087*drift, t*(0.51 + 0.33*q), t*0.24);
        let width = 0.072 + 0.23*t;
        let opacity = 0.29*smoothstep(0.0, 0.16, t)*(1.0 - smoothstep(0.21, 1.92, t));
        output.glow = vec4f(vec3f(0.246, 0.232, 0.262) + vec3f(0.13, 0.027, 0.014)*warningPulse(), opacity);
        output.style = 2;
        output = puff(output, p, vec2f(width, width*1.56), drift*0.51);
        return output;
    }
    if j == 0 {
        output.glow = vec4f(vec3f(2.0, 0.69, 0.13)*fade*flash, 0.0);
        output = puff(output, source, vec2f(1.48), 0.0);
        return output;
    }
    if j < 43 {
        // A brief fan of broken fasteners and incandescent steel.
        let t = age - h*0.067;
        if t < 0.0 || t > 0.68 {
            return output;
        }
        let a = q*6.283;
        let side = normalize(cross(jet, select(up, vec3f(1.0, 0.0, 0.0), abs(jet.y) > 0.96)));
        let v = jet*(2.3 + 6.6*hash(output.seed*4.85)) + (side*cos(a) + cross(side, jet)*sin(a))*(0.51 + 4.4*hash(output.seed*5.31));
        let p = source + v*t - 4.905*up*t*t;
        if inside {
            let height = entry.y + dot(p - at, up);
            if height < 0.20 || height > 2.66 {
                return output;
            }
        }
        let heat = (0.62 + 0.97*h)*(1.0 - smoothstep(0.06, 0.68, t));
        if j < 9 {
            output.glow = vec4f(vec3f(0.29, 0.146, 0.039)*heat*fade, 0.0);
            output = puff(output, p, vec2f(0.127), 0.0);
        } else {
            output.glow = vec4f(vec3f(1.97, 0.41 + 0.68*h, 0.073)*heat*fade, 0.0);
            output = breachStreak(output, p, p - (v - 9.81*up*t)*(0.006 + 0.016*h), 0.004 + 0.005*q);
        }
        return output;
    }
    // A pressure puff pushes into the aisle. Smaller sustained wisps
    // decelerate, rise and spread beneath the ceiling as the vents clear.
    let delay = pow(h, 1.67)*2.35;
    let t = age - delay;
    let life = 1.34 + 0.95*q;
    if t < 0.0 || t >= life {
        return output;
    }
    let u = t/life;
    let size = 0.116 + (0.38 + 0.47*hash(2.83*output.seed))*sqrt(u);
    let push = (0.41 + 1.6*hash(output.seed*3.13))*exp(-delay*0.76)*(1.0 - exp(-t*4.1));
    let lift = t*(0.49 + 0.72*q);
    let swirl = sin(t*3.47 + q*6.28);
    let p = source + jet*push + vec3f(swirl*0.22, 0.0, t*0.088);
    if inside {
        lift = min(lift, 2.48 - entry.y - dot(p - at, up));
    }
    p += up*lift;
    let opacity = smoothstep(0.0, 0.11, t)*sq(1.0 - u)*(0.27 + 0.17*q)*fade*(1.0 - 0.77*gate);
    let c = vec3f(0.128, 0.15, 0.187);
    if inside {
        c += vec3f(0.125, 0.157, 0.194)*smoothstep(0.15, 1.1, t);
        c += vec3f(0.22, 0.047, 0.013)*(0.39 + 0.61*warningPulse());
        if own {
            c += vec3f(0.064, 0.103, 0.155)*cabinPower();
        }
    }
    c += vec3f(1.48, 0.46, 0.085)*exp(-age*7.7);
    output.glow = vec4f(c, opacity);
    output.style = 2;
    output = puff(output, p, vec2f(size, size*(1.12 + 0.32*q)), h*6.28 + swirl*0.5);
    return output;
}
