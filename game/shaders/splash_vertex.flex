struct SplashVertex {
    position: vec4f,
    uv: vec2f,
    surface: vec4f,
    jet: f32
}

// A torn sheet of muddy water and the drops it sheds. Each crown is a fan
// of streams with different launch angles. Drag slows the fine spray first.
// seed, age, opacity, haze
fn impactSpray(output: SplashVertex, index: i32, vertex_index: u32) -> SplashVertex {
    let eventId = index/144;
    let hit = landings[eventId*2];
    let cut = landings[eventId*2 + 1];
    let k = index%144;
    let sheet = k < 24;
    let t = hit.w;
    if t < 0.001 || t > 1.90 || (sheet && t > 0.72) {
        return output;
    }
    let d = distance(eye(), hit.xyz);
    if d > 92.0 || (d > 55.0 && k >= 72) {
        return output;
    }
    let corner = i32(vertex_index)%6;
    output.uv = vec2f(select(-1.0, 1.0, (corner == 1 || corner == 2 || corner == 4)), select(0.0, 1.0, (corner == 2 || corner == 4 || corner == 5)));
    let base = hash2(hit.xz);
    let j = f32(k%24) + base*91.0;
    let seed = f32(k) + base*273.0;
    let q = hash(seed*4.29);
    let angle = (f32(k%24) + hash(j)*0.83 + base)*PI()/12.0;
    let height = hash(j*7.51);
    let force = sqrt(0.24*cut.z + 0.69*cut.w);
    let v = (3.8 + 6.6*hash(j*2.7))*force;
    let lift = (5.4 + 8.6*height)*force;
    if !sheet {
        t -= 0.07*hash(seed*1.3);
        if t <= 0.0 {
            return output;
        }
        angle += (hash(seed*3.2) - 0.5)*0.32;
        v *= 0.85 + q*0.63;
        lift *= 0.89 + hash(seed*0.83)*0.57;
    }
    let dir = vec2f(cos(angle), sin(angle));
    let bank = mudBank(cut, dir, hash(j*34.7) - 0.5);
    let pos = hit.xz + bank;
    // Keep launch height fixed while later shocks move the ground below.
    let origin = vec3f(pos.x, hit.y + 0.045 + 0.08*cut.w, pos.y);
    let tangent = dir*v + cut.xy*2.3;
    let velocity = vec3f(tangent.x, lift, tangent.y);
    let drag = select(mix(1.75, 4.2, q), 2.45, sheet);
    let travel = (1.0 - exp(-drag*t))/drag;
    let fall = 9.81*(t - travel)/drag;
    let tip = origin + velocity*travel - vec3f(0.0, fall, 0.0);
    if tip.y < groundAt(tip.xz) || length(tip - eye()) < 0.55 {
        return output;
    }
    let p = vec3f(0.0);
    let opacity = smoothstep(0.35, 2.1, d)*(1.0 - smoothstep(68.0, 92.0, d));
    if sheet {
        output.jet = 2.0;
        let tear = smoothstep(0.12, 0.58, t);
        let root = mix(origin, tip, 0.05 + tear*0.62);
        root.y = mix(groundAt(pos) - 0.09, root.y, tear);
        let across = cross(velocity, eye() - tip);
        across /= max(0.001, length(across));
        let width = (0.13*cut.z + 0.17 + travel*2.4*force)*mix(0.76, 1.52, q);
        p = mix(root, tip, output.uv.y) + across*width*mix(1.42, 0.61, output.uv.y)*output.uv.x;
        opacity *= 1.0 - smoothstep(0.20, 0.71, t);
    } else {
        output.jet = -1.0;
        let speed = velocity*exp(-drag*t) - vec3f(0.0, 9.81*travel, 0.0);
        let radius = (0.016 + 0.044*sq(hash(seed*2.1)))*force;
        let across = cross(speed, eye() - tip);
        across /= max(0.001, length(across));
        let along = cross(normalize(eye() - tip), across);
        p = tip + across*radius*output.uv.x + (output.uv.y - 0.5)*(along*2.6*radius + speed*0.011);
        opacity *= 1.0 - smoothstep(0.75, 1.85, t);
    }
    output.surface = vec4f(hash(seed*2.27), t, opacity, 1.0 - exp(-d*0.017));
    output.position = clipPoint(p);
    return output;
}

fn splashVertex(vertex_index: u32) -> SplashVertex {
    let output = SplashVertex(vec4f(0.0), vec2f(0.0), vec4f(0.0), 0.0);
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    output.uv = vec2f(0.0);
    output.surface = vec4f(0.0);
    output.jet = 0.0;
    let id = i32(vertex_index)/6;
    if id >= 96*81 {
        output = impactSpray(output, id - 96*81, vertex_index);
        return output;
    }
    let eventId = id/96;
    let rifle = eventId == 80;
    let hit = vec4f(0.0);
    if rifle {
        if u[9].w != 4.0 {
            return output;
        }
        hit = u[30];
    } else {
        hit = u[280 + eventId];
    }
    let scale = select(1.0, 0.43, rifle);
    let t = hit.w/scale;
    if t < 0.001 || t > 0.76 {
        return output;
    }
    let d = distance(eye(), hit.xyz);
    if d > 56.0*scale {
        return output;
    }
    let k = id%96;
    let sheet = k < 16;
    if sheet && t > 0.38 {
        return output;
    }
    if !sheet && d > 23.0*scale && k > 41 {
        return output;
    }
    let corner = i32(vertex_index)%6;
    output.uv = vec2f(select(-1.0, 1.0, (corner == 1 || corner == 2 || corner == 4)), select(0.0, 1.0, (corner == 2 || corner == 4 || corner == 5)));
    // A group of five droplets leaves the tip and edges of each of 16 jets.
    let base = hash2(hit.xz) + f32(eventId)*0.171;
    let j = f32(k%16) + base*91.0;
    let seed = f32(id) + base;
    let q = hash(seed*4.29);
    let h = hash(j*7.51);
    let angle = (f32(k%16) + hash(j)*0.91 + base)*PI()/8.0;
    let speed = mix(3.2, 10.0, hash(j*2.7));
    let lift = mix(3.4, 11.7, h);
    // Let the faster streams clear the lip of an already excavated hole.
    lift += max(0.0, -hit.y)*(2.0 + 5.0*h);
    if !sheet {
        t -= 0.034*hash(seed*1.3);
        if t <= 0.0 {
            return output;
        }
        angle += (hash(seed*3.2) - 0.5)*0.49;
        speed *= 0.81 + q*0.83;
        lift *= 0.69 + hash(seed*0.83)*0.57;
    }
    let dir = vec3f(cos(angle), 0.0, sin(angle));
    let velocity = dir*speed + vec3f(0.0, lift, 0.0);
    let drag = select(mix(4.2, 9.0, q), 5.8, sheet);
    let travel = (1.0 - exp(-drag*t))/drag;
    let fall = 9.81*(t - travel)/drag;
    let origin = hit.xyz + dir*(0.08*scale) + vec3f(0.0, 0.04, 0.0);
    let tip = origin + (velocity*travel - vec3f(0.0, fall, 0.0))*scale*scale;
    if tip.y < groundAt(tip.xz) || length(tip - eye()) < 0.35 {
        return output;
    }
    let opacity = smoothstep(0.22, 1.1, d)*(1.0 - smoothstep(29.0*scale, 56.0*scale, d));
    let p = vec3f(0.0);
    if sheet {
        output.jet = 1.0;
        // The tip leaves the old surface. Slower slurry keeps rising from
        // the excavated bed until the sheet tears free.
        let start = mix(0.035, 0.48, smoothstep(0.11, 0.35, t));
        let root = origin + (start*velocity*travel - vec3f(0.0, fall, 0.0))*scale*scale;
        root.y = mix(groundAt(hit.xz) - 0.02, root.y, smoothstep(0.16, 0.33, t));
        let across = cross(velocity, eye() - tip);
        across /= max(0.001, length(across));
        let width = (0.082 + travel*1.87)*mix(0.75, 1.4, q)*mix(1.38, 0.54, output.uv.y)*scale;
        p = mix(root, tip, output.uv.y) + across*width*output.uv.x;
        // Keep the loaded sheet dense enough to obscure a bright sky
        // reflection until it separates from the centre of the impact.
        opacity *= 1.0 - smoothstep(0.158, 0.38, t);
    } else {
        let speedNow = velocity*exp(-drag*t) - vec3f(0.0, 9.81*travel, 0.0);
        let radius = (0.007 + 0.018*sq(hash(seed*2.1)))*scale;
        let across = cross(speedNow, eye() - tip);
        across /= max(0.001, length(across));
        let along = cross(normalize(eye() - tip), across);
        p = tip + across*radius*output.uv.x + (output.uv.y - 0.5)*(along*2.8*radius + speedNow*0.007*scale);
        opacity *= 1.0 - smoothstep(0.4, 0.75, t);
    }
    output.surface = vec4f(hash(seed*2.27), t, opacity, 1.0 - exp(-d*0.034));
    output.position = clipPoint(p);
    return output;
}
