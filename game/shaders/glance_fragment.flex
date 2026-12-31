fn roundEnd(offset: vec3f, ray: vec3f, r: f32) -> f32 {
    let a = dot(ray, ray);
    let b = dot(ray, offset);
    let det = b*b - a*(dot(offset, offset) - r*r);
    return select(1000.0, (-b - sqrt(det))/a, det > 0.0);
}

// The same perpendicular cylinder and two spherical caps as volumeRay.
// Work relative to the camera to preserve precision at glancing angles.
fn bodyDepth(ray: vec3f, start: vec4f, finish: vec4f) -> f32 {
    let offset = eye() - start.xyz;
    let limb = finish.xyz - start.xyz;
    if finish.w < 0.0 {
        let span = length(limb);
        let axis = limb/span;
        let tip = finish.xyz - eye();
        let slope = 1.0 + sq(start.w/span);
        let h = dot(tip, axis);
        let dh = dot(ray, axis);
        let a = 1.0 - dh*dh*slope;
        let mid = dot(ray, tip) - h*dh*slope;
        let c = dot(tip, tip) - h*h*slope;
        let disc = mid*mid - a*c;
        let nearHit = 1000.0;
        if dh > 0.0 && h >= span {
            let t = (h - span)/dh;
            if length(offset + ray*t) <= start.w {
                nearHit = t;
            }
        }
        if disc >= 0.0 && abs(a) > 0.00001 {
            let roots = (mid + vec2f(-1.0, 1.0)*sqrt(disc))/a;
            for j in 0..2 {
                let at = h - dh*roots[j];
                if roots[j] > 0.0 && at >= 0.0 && at <= span {
                    nearHit = min(nearHit, roots[j]);
                }
            }
        }
        return nearHit;
    }
    let l2 = dot(limb, limb);
    let off = dot(offset, limb);
    let speed = dot(ray, limb);
    let perp = ray - limb*(speed/l2);
    let t = 1000.0;
    if dot(perp, perp) > 0.00001 {
        t = roundEnd(offset - limb*(off/l2), perp, start.w);
    }
    let k = off + speed*t;
    if t < 1000.0 && k >= 0.0 && k <= l2 {
        return t;
    }
    return min(roundEnd(offset, ray, start.w), roundEnd(offset - limb, ray, start.w));
}

fn jointNormal(pixel: GlanceVertex, p: vec3f) -> vec3f {
    let n = vec3f(0.0);
    for j in 0..15 {
        let i = pixel.firstPart + j*2;
        let a = line[i];
        let b = line[i + 1];
        let limb = b.xyz - a.xyz;
        let rel = p - a.xyz;
        let t = sat(dot(rel, limb)/dot(limb, limb));
        let offset = rel - limb*t;
        if b.w < 0.0 {
            let end = dot(rel, normalize(limb));
            let skirt = length(offset) - a.w*(1.0 - t);
            let gap = max(skirt, -end);
            let weight = 1.0 - smoothstep(0.003, 0.051, abs(gap));
            let normal = offset + limb*(1.0 - t)*a.w*a.w/dot(limb, limb);
            n += weight*normalize(mix(-limb, normal, smoothstep(0.0, 0.016, end)));
        } else {
            let weight = 1.0 - smoothstep(0.0, 0.049, abs(length(offset) - a.w));
            n += weight*offset/a.w;
        }
    }
    return normalize(n);
}

// Distance across the film. Crossing a gap between an arm and the
// breastplate costs more than following the two halves of one limb.
fn region(i: i32) -> i32 {
    if i < 2 {
        return 0;
    }
    if i < 5 {
        return 1;
    }
    if i < 9 {
        return 2 + (i - 5)/2;
    }
    return 4 + (i - 9)/3;
}

fn coupling(limb: i32, source: f32) -> f32 {
    if region(limb) == region(i32(source)) {
        return 1.0;
    }
    if limb < 5 || source < 5.0 {
        return 0.60;
    }
    return 0.17;
}

fn glanceFragment(pixel: GlanceVertex) -> DepthPixel {
    let color = vec4f(0.0);
    let depth = 1.0;
    let ray = worldRay(pixelXY(pixel.position)*2.0/viewport() - 1.0);
    let d = 1000.0;
    let panel = 0;
    for j in 0..15 {
        let b = pixel.firstPart + 2*j;
        let z = bodyDepth(ray, line[b], line[b + 1]);
        if z < d {
            d = z;
            panel = j;
        }
    }
    if d >= 999.0 || d < 0.03 {
        discard;
    }
    let p = eye() + ray*d;
    let projected = clipPoint(p);
    depth = 0.5 + 0.5*projected.z/projected.w;
    let root = line[345 + (pixel.firstPart - 517)/30];
    let n = jointNormal(pixel, p);
    let rim = pow(1.0 - sat(-dot(ray, n)), 2.73);
    let local = (p - root.xyz)/root.w;
    let uv = vec2f(dot(local.xz, line[1].xy) + local.z*0.16, local.y);
    // Cold, uneven highlights travel across wet armour. The strength
    // of a hit elsewhere on this fighter never lights the whole outline.
    let haze = sample(storm, uv*0.89 + vec2f(0.047*seconds(), 0.0)).rgb - 0.5;
    let grain = sample(mud, uv*2.7 + 0.05*haze.xy).g - 0.5;
    let wrinkle = 0.075*haze.r + 0.027*haze.g + 0.018*grain;
    let glint = sat(0.64 + 1.23*haze.z + 0.36*grain);
    // Give the travelling crest a wider footprint when a whole
    // shoulder only covers a few pixels. Keep the same limb coupling.
    let farHit = smoothstep(8.0, 24.0, d);
    let ripple = 0.0;
    let light = 0.0;
    let spark = 0.0;
    for j in 0..12 {
        let b = 420 + j*3;
        let age = line[b].w;
        if line[b + 1].w != pixel.eventData.x || age > 0.59 {
            continue;
        }
        let mark = line[456 + j];
        let r = distance(p, mark.xyz);
        let cut = line[b + 2].w >= 2.0;
        let spread = age*(select(3.74, 2.36, cut));
        let front = r - spread + wrinkle;
        let link = mix(1.0, coupling(panel, mark.w), smoothstep(0.06, 0.26, r));
        let amp = exp(-age*(select(5.8 - farHit, 4.7, cut)) - r*(1.52 - 0.65*farHit))*link;
        amp *= 1.0 - smoothstep(0.36, 0.59, age);
        let crest = exp(-abs(front)*mix(91.0, 34.0, farHit)) + 0.43*exp(-abs(front + 0.057 + wrinkle)*147.0);
        let energy = amp*(1.0 - smoothstep(0.014, 0.22, front));
        ripple += crest*amp;
        light = max(light, energy);
        spark += exp(-r*22.0 - age*15.0);
    }
    let cold = vec3f(0.119, 0.61, 1.0);
    let ice = vec3f(0.72, 0.93, 1.0);
    let rgb = cold*light*(0.097 + rim*1.84)*(0.45 + glint);
    rgb += mix(cold, ice, 0.17 + 0.39*glint)*min(1.47, ripple)*(0.33 + 1.37*glint);
    rgb += ice*(spark*1.2 + rim*rim*light*0.57);
    rgb += cold*farHit*(0.54*light + 0.38*ripple);
    if pixel.eventData.y > 0.0 {
        let t = pixel.eventData.z;
        let delta = p - knifeContact().xyz;
        let r = length(delta);
        let link = mix(1.0, coupling(panel, knifeContact().w), smoothstep(0.04, 0.21, r));
        if pixel.eventData.y == 1.0 {
            // A slow point makes a small dimple. Folds draw in towards
            // the blade as pressure builds, leaving the face in shadow.
            let bend = dot(n, ray) + 1.0;
            let phase = (r + wrinkle*0.79 + 0.036*bend)*72.0 + t*9.0;
            let folds = pow(0.5 + 0.5*sin(phase), 6.0);
            let reach = 0.16 + 0.18*t;
            let skin = exp(-r/reach)*link;
            let heat = (0.43 + 0.75*t)*skin;
            let stress = exp(-abs(r - 0.056 - 0.046*t + wrinkle)*72.0);
            rgb += pressureLight()*heat*(0.38 + 0.52*stress + glint*(0.27*folds + 1.32*rim));
            rgb += vec3f(1.0, 0.86, 0.64)*(0.46 + 0.62*t)*exp(-r*32.0);
        } else {
            let wave = r - 2.56*t + 2.55*wrinkle;
            let arc = exp(-abs(wave)*42.0) + rim*0.84*(1.0 - smoothstep(0.0, 0.13, wave));
            rgb += vec3f(1.0, 0.33, 0.069)*(arc*(0.43 + 0.89*glint) + 0.59*exp(-r*5.0))*exp(-t*3.1);
            rgb += ice*exp(-t*8.0)*(rim + 0.14);
        }
    }
    color = vec4f(rgb, 0.0);
    return DepthPixel(color, depth);
}
