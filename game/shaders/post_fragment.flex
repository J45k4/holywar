fn sceneAt(uv: vec2f) -> vec4f {
    if origin_top_left() {uv.y = 1.0 - uv.y;}
    return sample_level(passColor, uv, 0.0);
}

fn luma(x: vec3f) -> f32 {
    return dot(x, vec3f(0.299, 0.587, 0.114));
}

fn antialias(uv: vec2f) -> vec3f {
    let dp = 1.0/viewport();
    let c = sceneAt(uv).rgb;
    let nw = luma(sceneAt(uv + vec2f(-0.76, 0.76)*dp).rgb);
    let ne = luma(sceneAt(uv + vec2f(0.76, 0.76)*dp).rgb);
    let sw = luma(sceneAt(uv + vec2f(-0.76, -0.76)*dp).rgb);
    let se = luma(sceneAt(uv + vec2f(0.76, -0.76)*dp).rgb);
    let mn = min(min(nw, ne), min(sw, se));
    let mx = max(max(nw, ne), max(sw, se));
    if mx - mn < 0.055 {
        return c;
    }
    let axis = vec2f(sw + se - ne - nw, nw + sw - ne - se);
    axis = clamp(axis/(min(abs(axis.x), abs(axis.y)) + 0.037), vec2f(-4.0), vec2f(4.0))*dp;
    let a = 0.5*(sceneAt(uv - axis*0.19).rgb + sceneAt(uv + axis*0.19).rgb);
    let b = 0.5*a + 0.25*(sceneAt(uv - axis*0.48).rgb + sceneAt(uv + axis*0.48).rgb);
    return mix(c, select(b, a, (luma(b) < mn || luma(b) > mx)), 0.76);
}

// Sample opposite sides in pairs to cancel the slope of a flat plate.
// Ignore large depth jumps, emissive fixtures, and the outdoor render.
fn contactShade(pixel: ScreenVertex, uv: vec2f) -> f32 {
    let depth = sceneAt(uv).a;
    if depth > 0.97 {
        return 1.0;
    }
    let d = exp2(depth/0.286) - 1.0;
    let radius = 0.087*focal()/max(0.5, d);
    let scale = 0.5*radius*vec2f(1.0/aspect(), 1.0);
    let shade = 0.0;
    for i in 0..6 {
        let a = f32(i)*2.39996 + hash2(pixelXY(pixel.position))*3.14;
        let shift = vec2f(cos(a), sin(a))*f32(i + 2)/7.0*scale;
        let l = sceneAt(uv - shift).a;
        let r = sceneAt(uv + shift).a;
        let dz = d + 1.0 - exp2(vec2f(l, r)/0.286);
        let shadow = clamp(dz/0.083, -1.0, 1.0)*(1.0 - smoothstep(0.124, 0.395, abs(dz)));
        shade += max(0.0, shadow.x + shadow.y - (d + 1.0)*0.115);
    }
    return max(0.54, 1.0 - shade*0.068);
}

fn glowAt(uv: vec2f, offset: vec2f) -> vec3f {
    let v = sceneAt(uv + offset/viewport()).rgb;
    return v*max(0.0, v.r - 0.66)*1.95;
}

fn postFragment(pixel: ScreenVertex) -> vec4f {
    let color = vec4f(0.0);
    let uv = pixel.screen*0.5 + 0.5;
    // Impact kick is visual only, so the shot ray stays under player control.
    let pressure = u[31].z;
    let rim = smoothstep(0.04, 1.36, dot(pixel.screen, pixel.screen));
    if pressure > 0.0 || dot(abs(u[31].xy), vec2f(1.0)) > 0.001 {
        uv = 0.5 + (uv - 0.5)*(1.0 - pressure*0.035 - u[31].w*0.015);
        uv += vec2f(-0.024*u[31].x/aspect(), 0.021*u[31].y);
        uv.y += pixel.screen.x*0.015*u[31].x;
        // A brief compression front crosses the lens from the actual
        // impact point. Keep the centre readable for aiming through it.
        let c = clipPoint(u[38].xyz);
        if c.w > 0.3 && u[38].w < 0.26 {
            let radial = (pixel.screen - c.xy/c.w)*vec2f(aspect(), 1.0);
            let r = length(radial);
            let front = u[38].w*36.0*focal()/c.w;
            let wave = (r - front)/(0.11 + front*0.16);
            uv += radial/max(r, 0.001)*vec2f(1.0/aspect(), 1.0)*wave*exp(-wave*wave)*pressure*0.062;
        }
    }
    // A view through the quiet side refracts only beyond the visible
    // curtain. Once immersed, the fluid fills the whole visor. Keep the
    // centre still, and keep the pressure fronts on the soldier's clock.
    let through = 0.0;
    if innerSide() > 0.0 {
        through = innerSide()*(1.0 - smoothstep(0.05, 0.4, sceneAt(uv).a));
    }
    let lens = max(fieldLoad(), 0.59*through);
    let split = vec2f(0.0);
    let caustic = 0.0;
    if lens > 0.001 {
        let t = helmetTime();
        let q = pixel.screen*vec2f(aspect(), 1.0);
        let r = length(q);
        let edge = smoothstep(0.058, 1.31, r);
        let amount = lens*edge;
        let currents = sample_level(storm, q*vec2f(0.09, 0.17) + vec2f(0.026, -0.074)*t, 2.0).rg
            - 0.5;
        let stream = sample_level(storm, q*vec2f(0.18, 0.044) + currents*0.066 - vec2f(0.009, 0.051)*t, 2.4).gb
            - 0.5;
        let crest = sin(5.5*r + currents.r*2.9 - t*3.23);
        let flow = vec2f(sin(q.y*5.4 + t*2.16 + stream.y), cos(q.x*4.6 - t*1.73 + currents.x));
        flow += currents*2.7 + stream*2.0;
        let bend = 0.068 + 0.019*crest + 0.016*pulseWave();
        let offset = -pixel.screen*bend + vec2f(0.011/aspect(), 0.009)*flow;
        uv += amount*offset;
        split = (q*0.005 + 0.0019*flow)*vec2f(1.0/aspect(), 1.0)*amount;
        caustic = amount*pow(max(0.0, crest), 16.0);
    }
    let wobble = vec2f(sin(helmetTime()*127.0), sin(helmetTime()*153.0 + 0.3));
    uv = clamp(uv + wobble*shockStrength()*0.004, vec2f(0.002), vec2f(0.998));
    let col = antialias(uv);
    if lens > 0.001 {
        let a = sceneAt(uv + split).rgb;
        let b = sceneAt(uv - split).rgb;
        col = mix(col, vec3f(a.r, col.g, b.b), 0.72*lens);
        let echo = sceneAt(uv + split*3.8).rgb;
        col += max(vec3f(0.0), echo - col)*rim*lens*0.33;
        col += vec3f(0.11, 0.18, 0.23)*caustic;
    }
    if pressure > 0.015 {
        // Peripheral double vision, with a much shorter blur at the reticle.
        let drag = (pixel.screen*0.019 + u[31].xy*0.004)*pressure*(0.17 + 0.83*rim);
        let a = sceneAt(uv - drag).rgb;
        let b = sceneAt(uv + drag).rgb;
        let c = sceneAt(uv - drag*0.42).rgb;
        let d = sceneAt(uv + drag*0.42).rgb;
        let smear = (vec3f(a.r, (a.g + b.g)*0.5, b.b) + c + d)/3.0;
        col = mix(col, smear, pressure*(0.24 + rim*0.6));
    }
    let bloom = vec3f(0.0);
    for i in 0..12 {
        let a = f32(i)*2.39996;
        let shift = vec2f(cos(a), sin(a))*f32(i + 1)*0.52;
        bloom += glowAt(uv, shift);
    }
    col += bloom*0.054;
    let vignette = dot(pixel.screen, pixel.screen);
    let inside = vec3f(0.0);
    let outside = 1.0;
    if aboard() {
        // No sky haze, blood tint or reticle in the pressure cabin.
        outside = smoothstep(0.57, 1.0, runOut());
        inside = col*contactShade(pixel, uv)*(1.0 - 0.39*smoothstep(0.16, 1.92, vignette));
        inside += vec3f(1.0, 0.434, 0.168)*sq(hullHit())*(0.046 + 0.098*rim);
        inside += 0.022*(hash2(pixelXY(pixel.position) + fract(cabinTime())*243.0) - 0.5);
        if outside == 0.0 && u[5].y == 1.0 {
            color = vec4f(inside, 1.0);
            return color;
        }
    }
    let ray = worldRay(pixel.screen);
    let p = ray.xy + ray.z*vec2f(0.79, 0.12);
    let layer = p*vec2f(0.53, 1.12) + eye().xz*0.002;
    let wind = vec2f(seconds()*0.015, -seconds()*0.0039);
    let vapor = sample(storm, layer + wind).r;
    let soft = sample(storm, layer*0.73 + wind*0.65 + vapor*0.023).r;
    let low = exp(-abs(ray.y)*6.8);
    let veil = (0.071 + 0.305*low)*smoothstep(0.28, 0.83, 0.62*vapor + 0.38*soft);
    // The roof keeps the storm out of a boarded transport. Let the veil
    // return gradually on the ramp instead of misting the entire aisle.
    let bayId = i32(hulls[727].x);
    if bayId >= 0 && (hulls[600 + bayId].w > 0.5 || hulls[607].x > 0.5) {
        let local = deckPoint(bayId, eye());
        let ramp = smoothstep(3.55, 5.36, local.z);
        col *= mix(contactShade(pixel, uv), 1.0, ramp);
        veil *= ramp;
    }
    col = mix(col, vec3f(0.664, 0.669, 0.687), veil);
    col = (col - 0.36)*1.068 + 0.36;
    col *= 1.0 - smoothstep(0.19, 2.24, vignette)*0.234;
    col = mix(col, vec3f(luma(col))*0.83 + vec3f(0.058, 0.067, 0.077), pressure*0.58);
    col *= 1.0 - pressure*rim*0.42;
    // Scattered light inside the charged air, even looking
    // away from its faces. Leave the reticle and damage pulse legible.
    col = mix(col, col*vec3f(0.78, 0.93, 1.09) + vec3f(0.01, 0.017, 0.041), through*(1.0 - fieldLoad()));
    col += fieldRed()*immersion()*(0.038 + (0.10 + 0.16*soft)*rim);
    col *= 1.0 - fieldLoad()*(0.052 + 0.214*rim);
    // Keep a red floor between pulses, even with bright sky behind the mesh.
    col *= mix(vec3f(1.0), vec3f(1.015, 0.82, 0.795), fieldLoad());
    col += fieldRed()*fieldLoad()*(0.034 + 0.024*rim);
    col += fieldRed()*pulseWave()*(0.016 + 0.105*rim);
    col = mix(col, col*vec3f(1.0, 0.51, 0.44) + vec3f(0.51, 0.037, 0.009), sat(vignette*u[5].w*0.76));
    col += 0.019*(hash2(pixelXY(pixel.position) + fract(seconds())*394.0) - 0.5);
    if blasting() && blastTime() < 1.12 {
        // A single burst of exposure from the case. Its centre blooms
        // first, then vision returns from the edges towards the source.
        let delta = chargePos() + vec3f(0.0, 0.42, 0.0) - eye();
        let distanceToCase = max(0.1, length(delta));
        let direction = delta/distanceToCase;
        let facing = smoothstep(-0.36, 0.74, dot(forwardDir(), direction));
        let angle = max(0.0, 1.0 - dot(direction, ray));
        let scatter = exp(-angle*4.0);
        let reach = 1.0 - 0.44*smoothstep(45.0, 118.0, distanceToCase);
        let pulse = (0.51 + 0.49*smoothstep(0.0, 0.027, blastTime()))*(1.0 - smoothstep(0.056, 0.20, blastTime()));
        let glare = reach*(0.19 + 0.81*facing)*pulse;
        let tail = exp(-max(0.0, blastTime() - 0.053)*5.8)*reach;
        let burn = tail*(0.069 + 0.39*scatter + 0.69*exp(-angle*29.0));
        col += vec3f(1.0, 0.63, 0.32)*burn;
        let white = vec3f(1.0, 0.989, 0.94) + vec3f(0.0, 0.011, 0.06)*scatter;
        col = mix(col, white, sat(glare*(0.963 + 0.24*scatter)));
    }
    if aboard() {
        col = mix(inside, col, outside);
        if u[5].y != 1.0 {
            let shade = max(1.0 - smoothstep(0.03, 0.64, uv.x), 1.0 - smoothstep(0.0, 0.21, uv.y));
            col = mix(col, vec3f(0.013, 0.023, 0.032), 0.86*shade);
        }
        color = vec4f(col, 1.0);
        return color;
    }
    if u[5].y == 1.0 && planting() == 0.0 && u[6].w >= 0.0 && !overheadView() && !blasting() {
        let dotPos = pixel.screen*viewport()*0.5/max(0.93, viewport().y/940.0);
        let a = abs(dotPos);
        let dist = length(a);
        let wide = max(a.x, a.y);
        let thin = min(a.x, a.y);
        let signal = 1.0 - 0.83*interference();
        let gap = 5.0 + u[4].y*2.0 + u[4].w*5.0 + interference()*3.0;
        let bar = max(thin, max(gap - wide, wide - gap - 10.0));
        col = mix(col, vec3f(0.044, 0.045, 0.047), (0.24 + 0.36*signal)*(1.0 - ads())*(1.0 - smoothstep(0.85, 2.1, bar)));
        col = mix(col, mix(vec3f(0.95, 0.97, 0.99), hot(), interference()), signal*0.86*(1.0 - ads())*(1.0 - smoothstep(0.25, 1.08, bar)));
        col = mix(col, vec3f(1.0, 0.165, 0.08), signal*ads()*(1.0 - smoothstep(0.97, 2.15, dist)));
        col += hot()*exp(-dist*0.41)*0.53*ads()*signal;
        // Brief, soft peripheral muzzle flare. Clear centre for aiming.
        let flash = exp(-u[30].w*41.0);
        let src = mix(vec2f(0.217, -0.551), vec2f(0.0, -0.145), ads());
        col += vec3f(1.0, 0.571, 0.25)*flash*0.74*exp(-dot(pixel.screen - src, pixel.screen - src)*31.0);
    } else if u[5].y != 1.0 && u[6].w >= 0.0 && !overheadView() {
        let shade = 1.0 - smoothstep(0.06, 0.68, uv.x);
        let bottom = 1.0 - smoothstep(0.0, 0.24, uv.y);
        let show = select(1.0, smoothstep(5.87, 6.23, blastTime()), blasting());
        col = mix(col, vec3f(0.037, 0.054, 0.072), 0.9*max(shade, bottom)*show);
    }
    color = vec4f(col, 1.0);
    return color;
}
