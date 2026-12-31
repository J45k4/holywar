struct SprayVertex {
    position: vec4f,
    uv: vec2f,
    tint: vec4f,
    seed: vec2f
}

fn sprayVertex(vertex_index: u32) -> SprayVertex {
    let output = SprayVertex(vec4f(0.0), vec2f(0.0), vec4f(0.0), vec2f(0.0));
    let k = i32(vertex_index)%6;
    output.uv = vec2f(select(-1.0, 1.0, (k == 1 || k == 2 || k == 4)), select(-1.0, 1.0, (k == 2 || k == 4 || k == 5)));
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    output.tint = vec4f(0.0);
    output.seed = vec2f(0.0);
    let id = (i32(vertex_index)/6);
    if id >= 128 + 5*80 + 12*14 {
        if !collapsed() {
            return output;
        }
        let index = id - (128 + 5*80 + 12*14);
        let piece = index/4;
        if piece >= wreckCount() {
            return output;
        }
        let body = u[732 + 3*piece];
        let home = u[734 + 3*piece];
        let life = timeSinceRupture(home.y);
        if life < 0.0 {
            return output;
        }
        if index%4 == 0 {
            let h = max(0.0, home.w);
            if h > 12.0 {
                return output;
            }
            let reach = select(1.41, 1.06, overheadView());
            let xz = body.xz + output.uv*(body.w*reach + 0.34 + h*0.32);
            let c = clipPoint(vec3f(xz.x, groundAt(xz) + 0.016, xz.y));
            c.z -= 0.000016*c.w;
            output.position = c;
            // The shadow is blended after the ground. Attenuate it on
            // the same side of the fog bank as the casting fragment.
            let mask = 1.0 - calm()*smoothstep(1.8, 5.7, length(body.xz - eye().xz));
            output.tint = vec4f(0.023, 0.026, 0.031, mask*exp(-h*0.33)*(select(0.84, 0.46, overheadView())));
            output.seed = vec2f(-1.0);
            return output;
        }
        let key = f32(index) + 1.4;
        output.seed = vec2f(hash(key), hash(key*53.0));
        let phase = f32(index%4)*0.085 + output.seed.x*0.07;
        let origin = home.xyz + spire();
        let trail = (body.xyz - origin)/max(0.2, life);
        trail.y -= 4.905*life;
        let hotTime = exp(-life*0.68);
        let pos = body.xyz - trail*min(phase, life)*smoothstep(0.2, 3.0, home.w);
        pos += body.w*vec3f(output.seed.x - 0.5, 0.24 + output.seed.y, hash(key*5.7) - 0.5);
        let c = clipPoint(pos);
        if c.w < 1.6 || life > 5.0 {
            return output;
        }
        let radius = min(body.w, 3.8)*(0.44 + phase*2.7)*smoothstep(0.03, 0.52, life);
        let shift1 = output.uv*radius*focal()*vec2f(1.0/aspect(), 1.0);
        c.x += shift1.x; c.y += shift1.y;
        output.position = c;
        let steam = mix(vec3f(0.052, 0.055, 0.064), vec3f(0.39, 0.397, 0.41), output.seed.y);
        steam += hot()*exp(-life*2.6)*1.5;
        output.tint = vec4f(steam, (0.16 + 0.63*hotTime)*(1.0 - smoothstep(3.0, 5.0, life)));
        return output;
    }
    if id >= 128 + 5*80 {
        // Ground each scattered piece with a contact shadow. Conform the
        // corners to the same triangles that supported the rigid body.
        let piece = id - (128 + 5*80);
        if soldier(piece/14).w >= 0.0 {
            return output;
        }
        let body = u[384 + 2*piece];
        let height = max(0.0, body.y - groundAt(body.xz) - body.w*0.5);
        let fade = exp(-height*4.0)*(1.0 - smoothstep(12.0, 35.0, distance(body.xyz, eye())));
        if fade < 0.015 {
            return output;
        }
        let xz = body.xz + output.uv*(body.w*1.6 + 0.11 + height*0.4);
        let c = clipPoint(vec3f(xz.x, groundAt(xz) + 0.008, xz.y));
        c.z -= 0.000016*c.w;
        output.position = c;
        output.tint = vec4f(0.023, 0.026, 0.031, fade*0.82*(1.0 - calm()*smoothstep(1.8, 5.7, distance(body.xyz, eye()))));
        output.seed = vec2f(-1.0);
        return output;
    }
    if id >= 128 {
        // Short wet plumes stay at each tracer's point of contact even as
        // new rounds fall nearby. Render only those close enough to resolve.
        let impact = u[280 + (id - 128)/5];
        let life = impact.w;
        if life < 0.001 || life > 0.55 || distance(eye(), impact.xyz) > 42.0 {
            return output;
        }
        let key = f32(id) + 32.0;
        let angle = hash(key*1.6)*6.283;
        output.seed = vec2f(hash(key), hash(key*4.29));
        let lift = life*(2.5 + output.seed.x*4.8) - life*life*8.6;
        let p = impact.xyz + vec3f(cos(angle), 0.0, sin(angle))*life*(1.9 + output.seed.y*3.1);
        p.y += lift + 0.05;
        let c = clipPoint(p);
        if c.w < 0.35 || p.y < groundAt(p.xz) {
            return output;
        }
        let shift2 = output.uv*(0.15 + 1.95*life)*focal()*vec2f(0.73/aspect(), 1.0);
        c.x += shift2.x; c.y += shift2.y;
        output.position = c;
        let dirt = mix(vec3f(0.103, 0.082, 0.07), fogTint(), output.seed.y*0.72);
        let a = smoothstep(0.0, 0.046, life)*(1.0 - smoothstep(0.085, 0.51, life));
        output.tint = vec4f(dirt + hot()*0.92*exp(-life*12.0), 0.62*a);
        return output;
    }
    if !blasting() {
        return output;
    }
    let age = blastTime();
    let start = chargePos();
    let power = 1.0;
    // Reuse the initial blast mist as staggered wisps of steam rising
    // from the wet, hot rim. This costs no extra draw or particle slots.
    if id < 32 && age > 1.72 {
        let n = f32(id) + 173.2;
        let life = age - 1.72 - hash(n*1.4)*3.8;
        if life <= 0.0 || life >= 2.36 {
            return output;
        }
        output.seed = vec2f(hash(n), hash(n*3.1));
        let a = f32(id)*2.39996;
        let rim = vec2f(cos(a), sin(a));
        let p = start;
        let shift3 = rim*pitRadius()*(0.70 + 0.23*output.seed.y);
        p.x += shift3.x; p.z += shift3.y;
        p.y = groundAt(p.xz) + 0.32 + life*(1.9 + output.seed.x*1.43);
        let shift4 = (rim*0.39 + vec2f(-1.37, 0.53))*life;
        p.x += shift4.x; p.z += shift4.y;
        let c = clipPoint(p);
        if c.w < 0.35 {
            return output;
        }
        let shift5 = output.uv*(0.52 + life*1.21)*focal()*vec2f(1.0/aspect(), 1.4);
        c.x += shift5.x; c.y += shift5.y;
        output.position = c;
        let opacity = smoothstep(0.0, 0.57, life)*(1.0 - smoothstep(0.77, 2.36, life));
        let vapor = mix(vec3f(0.23, 0.211, 0.207), fogTint(), output.seed.y) + hot()*0.81*exp(-life*1.18);
        output.tint = vec4f(vapor, 0.42*opacity);
        return output;
    }
    if id >= 32 {
        if !collapsed() {
            return output;
        }
        let hit = (id - 32)/4;
        age = u[972 + hit].w;
        start = u[972 + hit].xyz;
        power = impactPower(hit);
        if power < 0.01 {
            return output;
        }
    }
    if age < 0.0 || age > 2.65 {
        return output;
    }
    let n = f32(id) + 58.0;
    let a = hash(n*7.7)*6.283;
    output.seed = vec2f(hash(n), hash(n*4.29));
    let size = select(3.85, 1.38*power, id >= 32);
    let radius = (0.27 + 1.93*age)*size;
    let speed = vec3f(cos(a), 0.0, sin(a))*(1.9 + output.seed.x*4.0);
    let center = start + speed*age*size;
    center.y += (1.0 + output.seed.y*5.8)*power*age/(1.0 + age*age*1.6) + 0.29;
    let c = clipPoint(center);
    if c.w < 0.35 {
        return output;
    }
    let shift6 = output.uv*radius*focal()*vec2f(1.0/aspect(), 1.0);
    c.x += shift6.x; c.y += shift6.y;
    output.position = c;
    let steam = mix(vec3f(0.129, 0.106, 0.101), fogTint(), output.seed.y);
    let fade = smoothstep(0.01, 0.08, age)*(1.0 - smoothstep(0.18, 1.72, age));
    output.tint = vec4f(steam + hot()*exp(-age*5.0)*1.25, fade*0.56);
    if id >= 32 {
        let mudMist = mix(vec3f(0.132, 0.096, 0.07), fogTint(), 0.22 + 0.68*output.seed.y);
        output.tint = vec4f(mudMist + hot()*exp(-age*9.0)*0.72, fade*0.75);
    }
    return output;
}
