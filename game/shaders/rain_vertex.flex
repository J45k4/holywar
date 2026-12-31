struct RainVertex {
    position: vec4f,
    uv: vec2f,
    glow: vec3f
}

// A world-aligned volume follows the player. Wrap individual drops behind
// the fog, so looking around reveals continuous parallax and falling wind.
fn rainVertex(vertex_index: u32) -> RainVertex {
    let output = RainVertex(vec4f(0.0), vec2f(0.0), vec3f(0.0));
    let k = i32(vertex_index)%6;
    output.uv = vec2f(select(-1.0, 1.0, (k == 1 || k == 2 || k == 4)), select(-1.0, 1.0, (k == 2 || k == 4 || k == 5)));
    let j = f32((i32(vertex_index)/6));
    let h = hash(j*0.71 + 202.0);
    let fall = vec3f(-5.4 + 1.93*sin(seconds()*0.68), -18.7, -1.7);
    let origin = vec3f(hash(j + 419.0), hash(2.59*j), hash(j + 9217.0))*28.0;
    let depth = select(31.0, 10.0, (i32(vertex_index)/6) < 8500);
    let vel = fall*(0.87 + 0.34*h);
    let offset = origin + vel*seconds() - eye();
    let p = mod(offset + depth*0.5, depth) - depth*0.5;
    // Wind-blown drops collect on the outer skin. Use a slow, wall-
    // anchored slide there and keep fast rain out of the protected air.
    let film = 0.0;
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    output.glow = vec3f(0.0);
    if !collapsed() && !aboard() && length(eye().xz - spire().xz) < u[8].w + 24.0 {
        let radial = p.xz + eye().xz - spire().xz;
        let gap = length(radial) - u[8].w;
        if gap < -0.15 {
            return output;
        }
        if gap < fieldContact().w {
            film = 1.0 - smoothstep(0.0, fieldContact().w, gap);
            vel *= mix(1.0, 0.13, film);
            let shift1 = normalize(radial)*max(0.0, 0.03 - gap);
            p.x += shift1.x; p.z += shift1.y;
            p.y = mod(origin.y - 2.12*seconds() - eye().y + depth*0.5, depth) - depth*0.5;
        }
    }
    let d = length(p);
    let a = project(camera(p));
    if aboard() && p.z + eye().z > 60.3 {
        return output;
    }
    if a.w < 0.55 || p.y + eye().y < -2.42 || d > depth*0.539 || abs(a.x) > a.w*1.1 || abs(a.y) > a.w*1.17 {
        return output;
    }
    let bayId = i32(hulls[727].x);
    if bayId >= 0 {
        let at = deckPoint(bayId, p + eye());
        if abs(at.x) < 2.06 && at.y < 3.12 && at.z > -3.72 && at.z < 4.2 {
            return output;
        }
    }
    let b = project(camera(p + vel*0.011));
    let delta = (b.xy/b.w - a.xy/a.w)*viewport();
    let side = vec2f(-delta.y, delta.x)/max(0.01, length(delta));
    let c = mix(a, b, output.uv.x*0.5 + 0.5);
    let fade = smoothstep(0.86, 2.1, d)*(1.0 - smoothstep(0.41, 0.545, d/depth));
    let shift2 = side*output.uv.y*mix(1.3, 2.4, h*h)/viewport()*c.w;
    c.x += shift2.x; c.y += shift2.y;
    output.position = c;
    output.glow = (1.0 + calm()*0.47)*mix(vec3f(0.815, 0.893, 1.0), vec3f(1.0, 0.55, 0.47), film*fieldLoad())*fade*(0.025 + hash(561.0 + j)*0.059)*(0.6 + 0.61*h);
    return output;
}
