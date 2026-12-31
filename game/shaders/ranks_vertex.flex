struct RanksVertex {
    position: vec4f,
    localPos: vec3f,
    worldPos: vec3f,
    surfaceNormal: vec3f,
    pigment: vec3f,
    kind: i32,
    part: i32
}

// Fixed formation. Positions, scale and bearing come from the same
// world roots as the collision volumes and the close-up skeletons.
// heading sin/cos, world ID, index within the company
// 0 reserve, 1 distant reserve, 2 field standard
fn restPose(p: vec3f, n: vec3f, part: i32) -> JointPose {
    // Same shoulder, head and sword pivots as the articulated fighter.
    let limb = select(select(part, part - 10, part >= 12), 2, part == 14);
    let id = i32(bearing.z);
    let seed = f32((id*379 + 47)%1000 - 500)*0.001;
    let bend = (0.017453293*(4.9 + f32((id*2257)%5420)*0.001));
    let dip = 0.812*(cos(bend) - 1.0);
    if limb == 4 || limb == 5 {
        let z = select(-0.055, 0.055, limb == 4);
        let hip = vec2f(0.912, z);
        let knee = vec2f(0.508, z);
        let k = hip + rot(-bend)*(knee - hip);
        let shin = k + rot(bend)*(p.yz - knee);
        let foot = k + rot(bend)*vec2f(-0.408, 0.0) + p.yz - vec2f(0.100, z);
        shin = mix(foot, shin, smoothstep(0.122, 0.17, p.y));
        let shift1 = mix(shin, hip + rot(-bend)*(p.yz - hip), smoothstep(0.444, 0.572, p.y));
        p.y = shift1.x; p.z = shift1.y;
    } else {
        let weight = smoothstep(0.39, 1.35, p.y);
        if limb > 0 && limb <= 3 {
            let idle = sin((0.017453293*(seconds()*(92.4 + seed*20.0) + bearing.z*55.701)));
            let wind = sin((0.017453293*(seconds()*122.28 + bearing.z*78.159)));
            let pivot = select(vec3f(select(0.214, -0.214, limb == 2), 1.399, 0.0), vec3f(0.0, 1.5, 0.0), limb == 1);
            let a = select(select(vec3f(7.1 + seed*6.0, 3.15 + wind*4.0 - seed*5.0, 3.49 + idle*3.0), vec3f(12.4 - seed*7.0 + idle*2.0, -4.27 + idle*3.0 + seed*9.0, -4.56 - wind*2.0), limb == 2), vec3f(2.36 + idle*2.0, wind*3.0, -1.17 + seed*4.0), limb == 1);
            a = (a*0.017453293);
            p -= pivot;
            let r = rot(a.x);
            let shift2 = r*p.yz;
            p.y = shift2.x; p.z = shift2.y;
            let shift3 = r*n.yz;
            n.y = shift3.x; n.z = shift3.y;
            r = rot(-a.y);
            let shift4 = r*p.xz;
            p.x = shift4.x; p.z = shift4.y;
            let shift5 = r*n.xz;
            n.x = shift5.x; n.z = shift5.y;
            r = rot(a.z);
            let shift6 = r*p.xy;
            p.x = shift6.x; p.y = shift6.y;
            let shift7 = r*n.xy;
            n.x = shift7.x; n.y = shift7.y;
            p += pivot;
            weight = 1.0;
        } else if limb >= 6 {
            let f = sq(sat((0.956 - p.y)*1.46));
            let phase = hash(bearing.z*13.71 + 3.1);
            p.x += f*(0.026*sin(seconds()*4.0 + p.y*6.0 + phase*21.0 + f32(part)) - 0.039);
            p.z += f*0.023*sin(seconds()*2.7 + phase*17.0);
        }
        p.x += 0.024*seed*weight;
    }
    p.y += dip;
    return JointPose(p, n);
}

fn fieldSign(p: vec3f, part: i32) -> vec3f {
    // The gust crosses neighbouring companies. The leading edge is
    // stitched to the spar. The two free tails and ties respond later.
    if part == 0 && p.y < 5.83 && abs(p.x - 0.244) < 0.061 {
        // Keep the spar connected to its bearer at a distance.
        let shift1 = vec2f(0.244, -0.196)
            + (p.xz - vec2f(0.244, -0.196))*(1.0 + 1.2*smoothstep(29.0, 99.0, distance(basePos.xyz, eye())));
        p.x = shift1.x; p.z = shift1.y;
    }
    if part > 0 {
        let x = p.x - 0.244;
        let t = sat((5.65 - p.y)/3.2);
        let phase = seconds()*2.17 + dot(basePos.xz, vec2f(0.093, 0.054));
        let pull = sin(phase - t*5.36);
        let ripple = sin(x*12.0 + t*8.0 - phase*1.41);
        let tail = select(1.0, 1.54, part == 3);
        p.x -= t*t*tail*(0.61 + 0.185*pull + 0.12*ripple);
        p.z += t*tail*(0.325 + 0.214*pull + 0.103*ripple + 0.055*sin(x*24.0 - phase*3.1));
        p.y += t*t*(0.14 + 0.073*ripple + 0.08*pull);
    }
    // The standard in the second section is carried lower.
    if bearing.w >= line[344].y*floor(0.5*line[344].z) {
        let grip = vec3f(0.244, 0.83, -0.196);
        p = grip + (p - grip)*0.80;
    }
    return p;
}

fn ranksVertex(position: vec3f, normal: vec3f, paint: vec4f, joint: f32, basePos: vec4f, bearing: vec4f) -> RanksVertex {
    let output = RanksVertex(vec4f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), 0, 0);
    output.kind = i32(paint.w*255.0 + 0.5);
    output.part = i32(joint + 0.5);
    let p = position;
    let n = normal;
    output.localPos = p;
    output.pigment = paint.rgb;
    if drawData.variant.x == 0 {
        let pose1 = restPose(p, n, output.part);
        p = pose1.p; n = pose1.n;
    }
    if drawData.variant.x == 2 {
        p = fieldSign(p, output.part);
    }
    let facing = mat2f(bearing.y, -bearing.x, bearing.x, bearing.y);
    let shift2 = facing*p.xz;
    p.x = shift2.x; p.z = shift2.y;
    let shift3 = facing*n.xz;
    n.x = shift3.x; n.z = shift3.y;
    output.worldPos = basePos.xyz + basePos.w*p;
    output.surfaceNormal = n;
    output.position = clipPoint(output.worldPos);
    return output;
}
