struct GuardVertex {
    position: vec4f,
    localPos: vec3f,
    worldPos: vec3f,
    surfaceNormal: vec3f,
    pigment: vec3f,
    kind: i32,
    part: i32,
    wearer: i32
}

uniform bones: array<vec4f, 800> binding(7);

// outrider, rank, ally blade, first person
// The last 245 mm of the curved blade in tools/wardens.py. Work back
// along the bevel as it slips under the film, keeping the visible entry
// point fixed to the moving joint even with weapon and world FOVs apart.
fn edgePoint(t: f32) -> vec3f {
    return normalize(vec3f(-0.575, 0.092, -0.813))*(0.092 + 0.245*t) - normalize(vec3f(0.0, 0.813, 0.092))*(0.043*t*t);
}

fn playerHand(output: GuardVertex, p: vec3f, n: vec3f) -> GuardVertex {
    let hand = line[3];
    let stow = 1.0 - hand.x;
    let reach = smoothstep(0.0, 1.0, hand.z);
    let press = hand.y;
    let block = smoothstep(0.0, 1.0, hand.w);
    reach *= 1.0 - block;
    let elapsed = (1.0 - line[2].w)*54.0;
    let recoil = smoothstep(0.0, 5.0, elapsed)*(1.0 - smoothstep(6.0, 22.0, elapsed))*(1.0 - block);
    let strain = sin(helmetTime()*45.0)*press*(1.0 - smoothstep(0.85, 1.0, press));
    let bob = u[4].y*sin(u[4].x);
    let idle = sin(helmetTime()*1.9);
    // Cock the wrist as the point comes out of the belt. Reverse
    // smoothly into the guard and yield briefly after steel contact.
    let draw = sin(PI()*hand.x);
    let bind = line[7].w;
    let yieldHit = block*smoothstep(0.026, 0.093, bind)*(1.0 - smoothstep(0.093, 0.263, bind));
    let sweep = sin(PI()*reach)*(1.0 - block);
    let carry = (1.0 - reach)*(1.0 - block);
    let touch = edgePoint(1.0 - bladeFeed());
    let angle = vec3f(-0.192 - stow*1.02 - block*0.94 - 0.269*reach - 0.05*press + 0.01*strain
        + 0.192*recoil, -stow*0.42 + 0.054*reach + 0.106*press - 0.35*recoil + block*0.32, 0.118*reach + 0.51*block - 0.74*stow + 0.058*press + 0.134*recoil);
    angle += vec3f(-0.44, 0.32, 0.31)*draw + vec3f(0.29, -0.23, -0.09)*sweep;
    angle += vec3f(-0.21, 0.09, 0.13)*yieldHit + vec3f(0.071, -0.059, 0.026)*bob*carry;
    let shift1 = rot(angle.x)*p.xy;
    p.x = shift1.x; p.y = shift1.y;
    let shift2 = rot(angle.x)*n.xy;
    n.x = shift2.x; n.y = shift2.y;
    let shift3 = rot(angle.x)*touch.xy;
    touch.x = shift3.x; touch.y = shift3.y;
    let shift4 = rot(angle.y)*p.xz;
    p.x = shift4.x; p.z = shift4.y;
    let shift5 = rot(angle.y)*n.xz;
    n.x = shift5.x; n.z = shift5.y;
    let shift6 = rot(angle.y)*touch.xz;
    touch.x = shift6.x; touch.z = shift6.y;
    let shift7 = rot(angle.z)*p.yz;
    p.y = shift7.x; p.z = shift7.y;
    let shift8 = rot(angle.z)*n.yz;
    n.y = shift8.x; n.z = shift8.y;
    let shift9 = rot(angle.z)*touch.yz;
    touch.y = shift9.x; touch.z = shift9.y;
    let handPos = vec3f(0.252 + 0.008*bob, -0.169 + 0.004*idle + 0.006*u[4].y*cos(2.0*u[4].x), -0.421 + 0.004*idle);
    handPos += vec3f(0.082, -0.32, 0.16)*stow + vec3f(-0.056, 0.063, -0.043)*draw;
    handPos += carry*vec3f(0.018*bob, -0.009*u[4].y, 0.021*bob + 0.005*idle);
    if reach > 0.0 {
        let c = camera(knifeContact().xyz - eye());
        let depth = 0.676 + 0.13*smoothstep(0.6, 1.24, c.z) + 0.018*press;
        let axis = clamp(c.xy/max(0.24, c.z), vec2f(-0.26), vec2f(0.26));
        let anchor = vec3f(axis*depth*focal()/1.945, -depth);
        handPos = mix(handPos, anchor - touch, reach);
        handPos += vec3f(0.076, -0.049, 0.057)*sweep;
    }
    handPos += vec3f(0.077, 0.061, 0.118)*recoil + vec3f(0.042, -0.031, 0.076)*yieldHit;
    let catchBlade = smoothstep(45.0, 58.0, line[4].x)*(1.0 - smoothstep(61.0, 77.0, line[4].x));
    handPos += vec3f(-0.168 - 0.222*catchBlade, 0.065 + line[6].z, 0.016)*block;
    p += handPos;
    let basis = mat3f(rightDir(), upDir(), -forwardDir());
    output.worldPos = eye() + basis*p;
    output.surfaceNormal = basis*n;
    output.position = project(vec3f(p.xy, -p.z));
    let shift10 = vec2f(mix(1.945/focal(), 1.0, block));
    output.position.x *= shift10.x; output.position.y *= shift10.y;
    return output;
}

// Absolute thigh, shin and boot rotations. Share rest pivots with
// skinLeg so a strike on a moving foot lights the correct surface.
fn stepLeg(p: vec3f, n: vec3f, id: i32, leg: i32, shift: vec3f) -> JointPose {
    let start = 923 + 6*id + leg*3;
    let thigh = line[start];
    let shin = line[start + 1];
    let foot = line[start + 2];
    let side = select(1.0, -1.0, leg == 0);
    let hip = vec3f(0.102*side, 0.912, 0.0);
    let knee = vec3f(0.169*side, 0.508, -0.055*side);
    let ankle = knee - vec3f(0.0, 0.408, 0.0);
    let k = hip + jointTurn(thigh, knee - hip);
    let a = k + jointTurn(shin, ankle - knee);
    let upper = smoothstep(0.444, 0.572, p.y);
    let sole = 1.0 - smoothstep(0.122, 0.17, p.y);
    let calf = k + jointTurn(shin, p - knee);
    let boot = a + jointTurn(foot, p - ankle);
    let legPos = hip + jointTurn(thigh, p - hip);
    p = shift + mix(mix(calf, boot, sole), legPos, upper);
    n = normalize(mix(mix(jointTurn(shin, n), jointTurn(foot, n), sole), jointTurn(thigh, n), upper));
    return JointPose(p, n);
}

fn rankLeg(p: vec3f, n: vec3f, leg: i32, turn: vec2f, gait: vec4f) -> JointPose {
    let upper = mat2f(turn.y, turn.x, -turn.x, turn.y);
    let lower = rot((0.017453293*(gait[leg])));
    let h = vec2f(0.912, select(-0.055, 0.055, leg == 0));
    let k = h - vec2f(0.404, 0.0);
    let a = k - vec2f(0.408, 0.0);
    let knee = h + upper*(k - h);
    let ankle = knee + lower*(a - k);
    let top = smoothstep(0.444, 0.572, p.y);
    let toe = 1.0 - smoothstep(0.122, 0.17, p.y);
    let shift1 = mix(mix(knee + lower*(p.yz - k), ankle + p.yz - a, toe), h + upper*(p.yz - h), top);
    p.y = shift1.x; p.z = shift1.y;
    let shift2 = mix(mix(lower*n.yz, n.yz, toe), upper*n.yz, top);
    n.y = shift2.x; n.z = shift2.y;
    p.y += gait.w;
    return JointPose(p, n);
}

fn guardVertex(position: vec3f, normal: vec3f, paint: vec4f, joint: f32, instance_index: u32) -> GuardVertex {
    let output = GuardVertex(vec4f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), 0, 0, 0);
    output.kind = i32(paint.w*255.0 + 0.5);
    output.part = i32(joint + 0.5);
    output.pigment = paint.rgb;
    output.localPos = position;
    output.wearer = -1;
    let p = position;
    let n = normal;
    if drawData.variant.x == 3 {
        output = playerHand(output, p, n);
        return output;
    }
    if drawData.variant.x == 2 {
        let k = 396 + 4*i32(instance_index);
        let hand = line[k + 1];
        if hand.w <= 0.01 {
            output.position = vec4f(0.0, 0.0, 2.0, 1.0);
            return output;
        }
        output.wearer = -2 - i32(instance_index);
        output.worldPos = hand.xyz + jointTurn(line[k + 2], p);
        output.surfaceNormal = jointTurn(line[k + 2], n);
        output.position = clipPoint(output.worldPos);
        return output;
    }
    let slot = select(159 - i32(instance_index), i32(instance_index), drawData.variant.x == 0);
    let id = i32(line[468 + slot/4][slot%4]);
    let root = line[8 + id*2];
    let pose = line[9 + id*2];
    output.wearer = i32(pose.w + 0.5);
    let seed = hash(f32(output.wearer)*13.71 + 3.1);
    let fall = pose.z;
    if output.part == 14 && fall > 0.0 && line[918].w > 0.0 {
        // Rotate the rigid sword from the orientation at release onto
        // its two simulated ends. Preserve the roll of the cutting edge.
        let butt = vec3f(-0.220, 1.028, 0.060);
        let axis = jointTurn(line[920], normalize(vec3f(-0.655, -0.799, 0.370)));
        let dir = normalize(line[919].xyz - line[918].xyz);
        let turn = normalize(vec4f(cross(axis, dir), 1.0 + dot(axis, dir)));
        output.worldPos = line[918].xyz + root.w*jointTurn(turn, jointTurn(line[920], p - butt));
        output.surfaceNormal = jointTurn(turn, jointTurn(line[920], n));
        output.position = clipPoint(output.worldPos);
        return output;
    }
    let first = id*5;
    let stepPose = bones[first + 4];
    let sash = sin(seconds()*2.7 + seed*17.0);
    // Forearm, sword and shoulder use the same local pivots as skinPoint.
    let jointId = output.part;
    let rig = 890 + 5*id;
    if jointId >= 12 {
        if jointId == 14 {
            if id < 5 {
                let hilt = vec3f(-0.34, 0.881, 0.128);
                p = hilt + jointTurn(line[rig + 3], p - hilt);
                n = jointTurn(line[rig + 3], n);
            }
            jointId = 12;
        }
        jointId -= 10;
        if id < 5 {
            let elbow = vec3f(select(0.288, -0.288, jointId == 2), 1.124, 0.016);
            let turn = line[rig + jointId - 1];
            p = elbow + jointTurn(turn, p - elbow);
            n = jointTurn(turn, n);
        }
    }
    if jointId >= 1 && jointId <= 3 {
        let pivot = select(vec3f(select(0.214, -0.214, jointId == 2), 1.399, 0.0), vec3f(0.0, 1.5, 0.0), jointId == 1);
        let q = bones[first + jointId - 1];
        p = pivot + jointTurn(q, p - pivot);
        n = jointTurn(q, n);
    } else if output.part == 4 || output.part == 5 {
        if id < 5 {
            let pose1 = stepLeg(p, n, id, output.part - 4, line[rig + 4].xyz);
            p = pose1.p; n = pose1.n;
        } else {
            let pose2 = rankLeg(p, n, output.part - 4, select(bones[first + 3].zw, bones[first + 3].xy, output.part == 4), stepPose);
            p = pose2.p; n = pose2.n;
        }
    } else if output.part >= 6 {
        let f = sat((0.956 - p.y)*1.46);
        p.x += f*f*(0.026*sin(seconds()*4.0 + p.y*6.0 + seed*21.0 + f32(output.part))
            - 0.039);
        if id < 5 {
            // Carry each half of the split coat with the associated
            // thigh. The weighted hem trails at a fraction of its turn.
            let side = smoothstep(-0.086, 0.086, p.x);
            let l = jointTurn(line[923 + 6*id], vec3f(0.0, -0.404, 0.055));
            let r = jointTurn(line[926 + 6*id], vec3f(0.0, -0.404, -0.055));
            let drift = mix(l, r, side) + vec3f(0.0, 0.404, 0.0);
            let shift3 = drift.xz*f*0.79;
            p.x += shift3.x; p.z += shift3.y;
            p.y += drift.y*f*0.43;
            p.z += f*f*0.021*sash;
        } else {
            p.z += f*f*0.023*sash;
        }
    }
    if output.part != 4 && output.part != 5 {
        if id < 5 {
            if jointId <= 3 {
                let pivot = vec3f(0.0, 0.932, 0.0);
                p = pivot + jointTurn(line[rig], p - pivot);
                n = jointTurn(line[rig], n);
            }
            p += line[rig + 4].xyz;
        } else {
            let above = select(smoothstep(0.39, 1.35, p.y), 1.0, jointId >= 1 && jointId <= 3);
            let shift4 = stepPose.zw*vec2f(above, 1.0);
            p.x += shift4.x; p.y += shift4.y;
        }
    }
    if fall > 0.0 {
        let k = 2;
        let pivot = 0.930;
        if output.part == 4 || output.part == 5 {
            k = select(1, 0, p.y < 0.509);
            pivot = select(0.509, 0.093, k == 0);
        } else if output.part >= 6 && output.part < 12 {
            k = 1;
            pivot = 0.509;
        }
        let bend = line[915 + k];
        let r = mat2f(bend.y, bend.x, -bend.x, bend.y);
        let link = r*(p.yz - vec2f(pivot, 0.0)) + bend.zw;
        let shift5 = select(link, mix(p.yz, link, smoothstep(0.103, 0.251, p.y)), k == 0);
        p.y = shift5.x; p.z = shift5.y;
        let shift6 = r*n.yz;
        n.y = shift6.x; n.z = shift6.y;
    }
    let facing = mat2f(pose.y, -pose.x, pose.x, pose.y);
    let shift7 = facing*p.xz;
    p.x = shift7.x; p.z = shift7.y;
    let shift8 = facing*n.xz;
    n.x = shift8.x; n.z = shift8.y;
    output.worldPos = root.xyz + root.w*p;
    output.surfaceNormal = n;
    output.position = clipPoint(output.worldPos);
    return output;
}
