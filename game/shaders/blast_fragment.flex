// The flash outruns a slower column of incandescent gas, mud and steam.
// March a short segment inside its world-space bounds. Depth test the
// front of the volume so nearer armour can still silhouette against it.
fn billow(p: vec3f) -> f32 {
    let n = floor(p);
    let f = fract(p);
    f = f*f*(3.0 - 2.0*f);
    let shift = vec2f(71.0, 37.0);
    let uv = n.xy + f.xy + shift*n.z + 0.5;
    let a = sample_level(storm, uv/512.0, 0.0).a;
    let b = sample_level(storm, (uv + shift)/512.0, 0.0).a;
    return mix(a, b, f.z) - 0.5;
}

fn blastFragment(pixel: ScreenVertex) -> DepthPixel {
    let color = vec4f(0.0);
    let depth = 1.0;
    let t = blastTime();
    let ray = worldRay(pixel.screen);
    let offset = eye() - chargePos();
    let gap = u[8].x - chargePos().y;
    let roof = gap + u[8].y;
    let top = plumeTop() - chargePos().y;
    let bottom = min(-0.15, pitFloor() - chargePos().y - 0.2);
    let reach = 5.0 + (5.0 + 3.4*u[8].z)*(1.0 - exp(-t*2.7));
    // After clearing the crown the head spills past the rising plates.
    let vent = smoothstep(roof, roof + 24.0, top);
    let radius = reach + u[8].z*1.25*vent + distance(chargePos().xz, spire().xz);
    // Intersect a capped cylinder, including views straight up from the base.
    let a = max(0.00001, dot(ray.xz, ray.xz));
    let b = dot(offset.xz, ray.xz);
    let h = b*b - a*(dot(offset.xz, offset.xz) - radius*radius);
    if h <= 0.0 {
        discard;
    }
    let nearD = max(0.08, (-b - sqrt(h))/a);
    let farD = (-b + sqrt(h))/a;
    let cap = (vec2f(bottom, top) - offset.y)/(select(ray.y, 0.00001, abs(ray.y) < 0.00001));
    nearD = max(nearD, min(cap.x, cap.y));
    farD = min(farD, max(cap.x, cap.y));
    if farD <= nearD {
        discard;
    }
    let stepSize = (farD - nearD)/28.0;
    let cursor = nearD + stepSize*(0.13 + 0.74*hash2(pixelXY(pixel.position)));
    let remain = 1.0;
    let first = farD;
    let light = vec3f(0.0);
    let baseRadius = 1.5 + (1.5 + 1.32*u[8].z)*(1.0 - exp(-t*4.8));
    let topFade = 1.0 - smoothstep(1.30, 2.50, t);
    for i in 0..28 {
        // Empty samples skip shading but still advance along the ray.
        let d = cursor;
        cursor += stepSize;
        let p = offset + ray*d;
        // Connect the actual case to the axis of the hovering hull.
        let y = max(0.0, p.y);
        let shift1 = (chargePos().xz - spire().xz)*smoothstep(0.0, gap, y);
        p.x += shift1.x; p.z += shift1.y;
        let swept = y/max(0.1, top);
        // Contained in the hull, the jet expands into a rolling head
        // above the crown. The foot reaches down to the moving floor.
        let outside = smoothstep(roof - 4.0, roof + 20.0, y);
        let shift2 = vec2f(0.88, -0.43)*t*t*swept;
        p.x += shift2.x; p.z += shift2.y;
        let capShape = sqrt(max(0.0, 1.0 - sq(max(0.0, swept - 0.80)/0.20)));
        let head = exp(-sq((swept - 0.84)*6.0));
        let width = baseRadius*(0.46 + 0.55*exp(-y*0.21) + 0.54*outside + (0.30 + 1.52*outside)*head)*capShape;
        let r = length(p.xz);
        if r > width*1.52 + 0.8 {
            continue;
        }
        // Advect faster through the centre. Fold smaller scales back into
        // the rolls of the large plume to give a broken, boiling outline.
        let q = p;
        q.y -= t*(17.0 + 14.0*exp(-r*0.21));
        q *= vec3f(0.39, 0.30, 0.39)/(1.0 + t*0.55 + outside*0.72);
        let macro = billow(q);
        q += macro*1.45;
        let detail = billow(q.yzx*2.35);
        let grain = billow(q.zxy*5.31 + detail);
        let noise = macro + 0.51*detail + 0.24*grain;
        let density = 1.0 - r/max(0.1, width) + noise*0.88;
        let age = max(0.0, t - y/132.0);
        let fog = smoothstep(-0.06, 0.53, density)*topFade;
        fog *= smoothstep(bottom, bottom + 0.4, p.y)*(1.0 - smoothstep(0.92, 1.0, swept));
        fog *= 1.0 - smoothstep(0.65, 1.75, age)*0.88;
        if fog < 0.003 {
            continue;
        }
        first = min(first, d);
        let core = 1.0 - smoothstep(0.04, 1.18, r/max(0.1, width));
        let fuel = 0.64*core + 0.18 + noise*0.86 - 0.14*swept;
        let heat = sat(fuel*1.7 + 0.24 - age*1.38 - smoothstep(1.03, 1.84, t)*0.60 + outside*(0.44*vent - 0.08*head));
        let smoke = mix(vec3f(0.085, 0.075, 0.078), vec3f(0.394, 0.382, 0.364), sat(0.5 + detail + noise*0.46));
        smoke += 0.12*vec3f(0.83, 0.91, 1.0)*swept;
        let flame = vec3f(1.0, 0.165, 0.034)*smoothstep(0.03, 0.61, heat);
        flame += vec3f(0.67, 0.61, 0.19)*smoothstep(0.35, 0.91, heat);
        flame += vec3f(0.52, 0.61, 0.89)*smoothstep(0.68, 1.0, heat);
        let source = smoke*(1.0 - 0.84*heat) + flame;
        source = mix(source, fogTint(), (1.0 - exp(-d*0.014))*(1.0 - heat*0.89));
        let trans = exp(-stepSize*fog*(0.28 + heat*0.49)*(1.0 - swept*0.49));
        light += remain*(1.0 - trans)*source;
        remain *= trans;
        if remain < 0.015 {
            break;
        }
    }
    let alpha = 1.0 - remain;
    if alpha < 0.005 {
        discard;
    }
    let clip = clipPoint(eye() + ray*first);
    depth = 0.5 + 0.5*clip.z/clip.w;
    color = vec4f(light/alpha, alpha);
    return DepthPixel(color, depth);
}
