// Ballistic spray of wet earth. Position is a function of simulated time, so
// the effect freezes during pause and matches the native & WebAssembly replays.
fn debrisVertex(vertex_index: u32) -> EarthVertex {
    let output = EarthVertex(vec4f(0.0), vec3f(0.0), 0.0);
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    output.p = vec3f(0.0);
    output.tone = 0.0;
    let id = (i32(vertex_index)/24);
    let wreck = id >= 28*80;
    let eventId = select(id/28, (id - 28*80)/48, wreck);
    let strike = vec4f(0.0);
    if wreck {
        strike = landings[2*eventId];
    } else {
        strike = u[280 + eventId];
    }
    let age = strike.w;
    if age < 0.0 || age > (select(0.78, 1.9, wreck)) {
        return output;
    }
    let seed = select(f32(id) + 251.0 + hash2(strike.xz), f32((id - 28*80)%48) + hash2(strike.xz)*517.0, wreck);
    let k = hash(seed);
    let q = hash(135.0 + seed*2.15);
    let t = age - hash(71.0 + seed*3.0)*0.045;
    if t < 0.0 {
        return output;
    }
    let angle = hash(seed*83.1)*2.0*PI();
    let v = 0.66*mix(1.9, 8.5, k);
    let radius = 0.76*(0.01 + 0.067*q*q*q);
    let speed = vec3f(cos(angle)*v, mix(1.1, 8.8, hash(seed*3.23)), sin(angle)*v);
    speed.y *= 0.55;
    let center = strike.xyz + speed*t + vec3f(0.0, 0.04 - 4.905*t*t, 0.0);
    radius *= 1.0 - smoothstep(0.72, 1.0, age/0.78);
    if wreck {
        let cut = landings[2*eventId + 1];
        let dir = vec2f(cos(angle), sin(angle));
        let bank = mudBank(cut, dir, q - 0.5);
        let force = sqrt(0.24*cut.z + 0.69*cut.w);
        radius = (0.038 + 0.165*q*q)*force;
        v = (2.7 + 6.2*k)*force;
        let slip = dir*v + cut.xy*2.0;
        let lift = (2.8 + 7.7*hash(seed*2.7))*force*(1.0 - q*0.28);
        let drag = mix(1.3, 0.46, q);
        let travel = (1.0 - exp(-drag*t))/drag;
        let start = strike.xz + bank;
        center = vec3f(start.x, strike.y + 0.02 + 0.08*cut.w, start.y) + vec3f(slip.x, lift, slip.y)*travel
            - vec3f(0.0, 9.81*(t - travel)/drag, 0.0);
        radius *= 1.0 - smoothstep(1.54, 1.90, t);
        // The large charge can carry clods all the way to the camera.
        // Break up oversized silhouettes before they obscure the eruption.
        if blasting() && eventId == 0 && blastTime() <= 1.90 {
            let depth = dot(center - eye(), forwardDir());
            if depth <= 0.35 {
                return output;
            }
            radius = min(radius, 0.033*(depth - 0.35)/focal());
        }
    }
    if center.y < groundAt(center.xz) || length(center - eye()) < 0.35 {
        return output;
    }
    let pts = array<vec3f, 6>(vec3f(1.0, -0.31, -0.24), vec3f(0.13, -0.11, -0.94), vec3f(-1.0, 0.04, -0.16), vec3f(-0.25, 0.25, 1.1), vec3f(0.18, 1.0, -0.1), vec3f(0.12, -0.91, 0.16));
    let order = array<i32, 24>(0, 1, 4, 1, 2, 4, 2, 3, 4, 3, 0, 4, 1, 0, 5, 2, 1, 5, 3, 2, 5, 0, 3, 5);
    let corner = pts[order[i32(vertex_index)%24]]*vec3f(0.72 + k, 0.58 + 0.6*hash(seed*7.0), 0.83);
    let shift1 = rot(angle + t*v*2.0)*corner.xy;
    corner.x = shift1.x; corner.y = shift1.y;
    let shift2 = rot(t*(k*31.0 - 15.0))*corner.yz;
    corner.y = shift2.x; corner.z = shift2.y;
    output.p = center + corner*radius;
    output.tone = select(k, -1.0 - k, wreck);
    output.position = clipPoint(output.p);
    return output;
}
