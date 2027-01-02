// Cells are only energised near the travelling front of a deflection.
// An integer count around the circumference keeps the seam continuous.
fn grid(p: vec2f) -> f32 {
    let span = vec2f(1.0, 1.73205);
    let a = mod(p, span) - 0.5*span;
    let b = mod(p + 0.5*span, span) - 0.5*span;
    let q = abs(select(b, a, dot(a, a) < dot(b, b)));
    return smoothstep(0.417, 0.495, max(q.x, dot(q, vec2f(0.5, 0.866025))));
}

fn fieldFragment(pixel: FieldVertex) -> vec4f {
    let color = vec4f(0.0);
    let rim = 1.0 - abs(dot(normalize(pixel.fieldNormal), normalize(eye() - pixel.pos)));
    let cell = vec2f(pixel.angle*8.0, pixel.pos.y*1.07 - seconds()*0.3);
    let texel = sample(storm, cell*vec2f(0.045, 0.03) + vec2f(0.0, seconds()*0.014));
    let grain = smoothstep(0.53, 0.87, texel.a);
    // A pressure ripple spreads from the crossing, shared by the centre
    // curtain and its two offset faces. Only the nearby cells turn red.
    let nearField = fieldProximity();
    let contact = 0.0;
    let glow = vec3f(0.0);
    if nearField > 0.0 {
        let delta = pixel.pos - fieldContact().xyz - vec3f(0.0, 1.05, 0.0);
        let d2 = dot(delta, delta);
        contact = nearField*exp(-0.138*d2);
        if d2 < 42.0 {
            let columns = floor(2.0*PI()*u[8].w*4.2 + 0.5);
            let uv = vec2f(pixel.angle*columns/(2.0*PI()), pixel.pos.y*4.2) + pixel.shellSide*vec2f(0.24, 0.58);
            let edge = grid(uv);
            let pulse = 0.5 + 0.5*cos(sqrt(d2)*10.0 - helmetTime()*5.0 + texel.g*3.0 - pixel.shellSide*1.7);
            let shimmer = sample_level(storm, uv*vec2f(11.0/columns, 0.009) + vec2f(0.0, helmetTime()*0.11), 0.0).b;
            let flecks = smoothstep(0.72, 0.86, shimmer);
            let heat = 0.032 + 0.072*pulse + 0.12*grain + 0.077*shimmer + 0.076*pulseWave();
            heat += edge*(0.071 + 0.18*pulse + 0.53*flecks) + 0.19*flecks;
            let weight = mix(0.56, 1.0, abs(pixel.shellSide))*smoothstep(0.035, 0.18, distance(eye(), pixel.pos));
            glow = contact*weight*(fieldRed()*heat + vec3f(1.0, 0.32, 0.19)*edge*flecks*0.25);
            // Inside the red layer, trace only the seams carrying the
            // paired load that eases the player's next step.
            let pair = min(traffic[breakerSlot(0)+2].w,traffic[breakerSlot(1)+2].w);
            if pair >= 0.25 {
                let path = sin(33.0*pixel.angle - 2.3*helmetTime()) + 3.1*texel.b;
                let run = cos(7.7*pixel.pos.y + 3.9*helmetTime() + path + pixel.shellSide);
                let arc = smoothstep(0.25,0.96,run + 0.43*shimmer);
                let current = edge*(0.13 + 1.02*arc) + 0.18*flecks;
                glow += vec3f(1.0,0.635,0.112)*current*pair*contact*weight;
            }
        }
    }
    if pixel.shellSide != 0.0 {
        color = vec4f(glow, 0.0);
        return color;
    }
    let intensity = 0.003 + 0.027*pow(rim, 3.0) + 0.162*pow(rim, 16.0);
    let lines = pow(abs(cos(pixel.angle*48.0)), 36.0);
    intensity *= 0.51 + 0.74*texel.r;
    intensity += (lines*0.025 + smoothstep(0.72, 0.80, texel.b)*0.15)*(0.19 + pow(rim, 4.0));
    intensity += grain*(0.008 + 0.6*pow(rim, 8.0));
    intensity += 0.14*exp(-abs(pixel.pos.y)*1.24);
    let wave = fract((pixel.pos.y + seconds()*5.0)*0.044);
    intensity += 0.013*exp(-wave*21.0);
    let light = vec3f(0.32, 0.615, 1.0)*intensity;
    if collapsed() {
        light *= exp(-u[5].z*2.7);
    } else if flightTotal() > 0 {
        let columns = floor(2.0*PI()*u[8].w*1.12 + 0.5);
        let mesh = grid(vec2f(pixel.angle*columns/(2.0*PI()), pixel.pos.y*1.12));
        for i in 0..24 {
            if i >= flightTotal() {break;}
            let hit = traffic[flightSlot(i) + 2];
            let t = hit.w;
            if t > 0.94 {
                continue;
            }
            let d = distance(pixel.pos, hit.xyz);
            let r = 0.44 + 17.0*t;
            if d > r + 4.5 {
                continue;
            }
            let ripple = d - r + 0.72*(texel.g - 0.5) + 0.28*(texel.b - 0.5);
            let front = exp(-abs(ripple)*3.3);
            let after = exp(-abs(ripple + 1.37)*1.72);
            let edge = exp(-abs(ripple + 0.55)*0.61);
            let energy = exp(-t*2.86)*(1.0 - smoothstep(0.59, 0.94, t))*(1.0 - smoothstep(2.0, 4.5, d - r));
            light += vec3f(0.112, 0.501, 1.0)*energy*(front*1.34 + 0.42*after + edge*(0.23 + 1.09*mesh));
            light += vec3f(0.72, 0.915, 1.0)*energy*(sq(front)*0.42 + exp(-d*0.53)*1.32);
        }
    }
    // A projector holds pressure on the same cells. The hot patch remains
    // on the moving curtain while a blue recoil wave runs out past it.
    if !collapsed() {
        for i in 0..2 {
            let slot = breakerSlot(i);
            let load = traffic[slot+2];
            if load.y <= 0.0 {continue;}
            let hit = traffic[slot+1];
            let d = distance(pixel.pos,hit.xyz);
            if d > 12.0 {continue;}
            let r = d + 0.28*(texel.g-0.5);
            let columns = floor(2.0*PI()*u[8].w*1.64 + 0.5);
            let uv = vec2f(pixel.angle*columns/(2.0*PI()),pixel.pos.y*1.64);
            let edge = grid(uv);
            let front = 1.0 + 2.92*load.y;
            let band = exp(-1.85*abs(r-front));
            let stress = (1.0-smoothstep(0.4,front+1.85,r))*load.y;
            let pulse = 0.73 + 0.27*cos(7.7*r - 32.0*hit.w + 3.2*texel.b);
            let wave = exp(-3.1*abs(r-12.0*hit.w))*exp(-1.92*hit.w);
            let seal = exp(-2.33*abs(r-4.1-9.0*load.z))*smoothstep(0.0,0.064,load.z);
            light += vec3f(0.186,0.478,0.86)*(wave+seal*load.y)*(0.43+edge);
            light += vec3f(1.0,0.369,0.058)*(stress*(0.046+0.6*edge*pulse)+0.182*load.y*band);
            light += vec3f(1.0,0.796,0.425)*load.x*(1.71*exp(-d*3.1)+0.21*edge*band);
        }
    }
    // Short, tighter ripples distinguish rifle fire from a heavy ricochet.
    if !collapsed() && u[9].z > 0.0 {
        for i in 0..4 {
            let mark = u[997 + i];
            if mark.w > 0.36 {
                continue;
            }
            let d = distance(pixel.pos, mark.xyz);
            let front = abs(d - 0.11 - mark.w*9.3);
            let cells = grid(vec2f(pixel.angle*(64.0/(2.0*PI())), pixel.pos.y*1.12));
            let energy = exp(-mark.w*8.6);
            light += vec3f(0.18, 0.65, 1.0)*energy*(exp(-front*7.2)*(1.12 + cells) + exp(-d*1.9)*1.72);
            light += vec3f(1.0, 0.32, 0.19)*exp(-d*4.86 - mark.w*25.0)*2.7;
        }
    }
    // Apertures are cut at actual outgoing shell intersections. The
    // active rim follows the burst across the curved wall and seals shut.
    let portCount = select(5 + i32(u[967].x), 0, collapsed());
    for i in 0..29 {
        if i >= portCount {break;}
        let port = u[select(972 + (i - 5), 1004 + i, i < 5)];
        if port.w > 0.16 {
            continue;
        }
        let delta = pixel.pos - port.xyz;
        let d2 = dot(delta, delta);
        if d2 > 4.0 {
            continue;
        }
        let d = sqrt(d2);
        let open = 1.0 - smoothstep(0.032, 0.15, port.w);
        let radius = open*(0.53 + 0.07*texel.b);
        if d < radius*0.92 {
            discard;
        }
        let band = d - radius;
        let fade = 1.0 - smoothstep(0.09, 0.16, port.w);
        let ring = exp(-abs(band)*22.0) + 0.38*exp(-abs(band)*6.0);
        let wake = exp(-abs(band - 0.13 - port.w*6.0)*12.0);
        let cells = grid(vec2f(pixel.angle*96.0/(2.0*PI()), pixel.pos.y*3.35));
        light += vec3f(0.22, 0.62, 1.0)*(ring*(0.7 + 0.51*cells) + 0.24*wake)*fade;
        light += vec3f(1.0, 0.46, 0.2)*exp(-port.w*46.0 - band*3.0)*0.92;
    }
    // A depth-tested mask in alpha limits the quiet inner lens to the
    // battlefield behind the curtain. Nearby ground and armour stay clear.
    color = vec4f(light*(1.0 - contact) + glow, select(0.0, 1.0, innerSide() > 0.0));
    return color;
}
