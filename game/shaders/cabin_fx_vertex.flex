// Depth-tested halos, drifting dust and brief showers from a struck conduit.
fn cabinPoint(p: vec3f) -> vec4f {
    p.y += u[966].x;
    return clipPoint(p);
}

fn cabinFxVertex(vertex_index: u32) -> FireVertex {
    let output = FireVertex(vec4f(0.0), vec2f(0.0), 0, vec3f(0.0));
    let k = i32(vertex_index)%6;
    output.uv = vec2f(select(-1.0, 1.0, (k == 1 || k == 2 || k == 4)), select(-1.0, 1.0, (k == 2 || k == 4 || k == 5)));
    let j = i32(vertex_index)/6;
    let id = f32(j);
    let h = hash(id + 0.611);
    output.style = 2;
    output.glow = vec3f(0.0);
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    let radius = 0.12;
    let p = vec3f(0.0);
    if j < 18 {
        let z = 60.355 + 1.30*f32(j/3);
        if j%3 == 0 {
            p = vec3f(0.0, 2.55, z);
            output.glow = vec3f(0.321, 0.61, 0.914)*cabinPower()*0.36;
            radius = 0.74;
        } else {
            let s = select(-1.0, 1.0, j%3 == 1);
            p = vec3f(1.33*s, 2.035, z + 0.64);
            output.glow = baySignal()*0.72;
            radius = 0.896;
        }
    } else if j < 22 {
        let side = select(-1.0, 1.0, j%2 == 0);
        p = vec3f(side*0.964, 2.51, select(67.87, 60.53, j < 20));
        output.glow = baySignal()*0.86;
        radius = 1.09;
    } else if j < 134 {
        let t = u[965].z - 0.184*hash(id*5.87 + u[965].w);
        if t <= 0.0 || t > 0.784 || u[965].y == 0.0 {
            return output;
        }
        let side = u[965].y;
        let delta = vec3f(-side*(0.8 + 2.06*hash(id*4.12)), 0.77 - h*2.7, hash(id*2.7)*3.1 - 1.42);
        p = vec3f(side*1.16, 2.411, u[965].w) + delta*t;
        p.y -= 4.905*t*t;
        if p.y < 0.195 {
            return output;
        }
        delta.y -= 9.81*t;
        let a = cabinPoint(p);
        let b = cabinPoint(p - delta*(0.006 + 0.012*h));
        if min(a.w, b.w) < 0.15 {
            return output;
        }
        let axis = (a.xy/a.w - b.xy/b.w)*viewport();
        let across = vec2f(-axis.y, axis.x)/max(0.001, length(axis));
        let pos = mix(a, b, output.uv.x*0.5 + 0.5);
        let shift1 = across*output.uv.y*vec2f(1.0/aspect(), 1.0)*max(0.0032, pos.w*2.7/viewport().y);
        pos.x += shift1.x; pos.y += shift1.y;
        output.position = pos;
        output.glow = vec3f(1.0, 0.31 + h*0.39, 0.098)*(1.96 - t*2.25)*(0.4 + h);
        output.style = 1;
        return output;
    } else {
        let a = cabinTime()*0.36 + id*13.91;
        p = vec3f(hash(id*2.56)*2.65 - 1.325 + 0.127*sin(a), 0.25 + 2.27*fract(h - cabinTime()*0.034), 60.66 + 7.13*hash(id*7.9) + 0.34*sin(a*0.86));
        radius = 0.004 + 0.008*hash(id*0.81);
        output.glow = mix(vec3f(0.64, 0.806, 1.0), baySignal(), h)*(0.079 + 0.17*h + 0.32*hullHit());
    }
    let c = cabinPoint(p);
    if c.w < 0.04 {
        return output;
    }
    let shift2 = output.uv*radius*focal()*vec2f(1.0/aspect(), 1.0);
    c.x += shift2.x; c.y += shift2.y;
    output.glow *= smoothstep(0.10, 0.59, c.w);
    output.position = c;
    return output;
}
