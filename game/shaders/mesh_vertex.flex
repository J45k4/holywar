struct MeshVertex {
    position: vec4f,
    localPos: vec3f,
    worldPos: vec3f,
    surfaceNormal: vec3f,
    pigment: vec3f,
    kind: i32,
    kit: i32,
    group: i32,
    coverage: f32
}

fn swing(v: vec3f, axis: vec3f, c: f32) -> vec3f {
    // Rodrigues rotation between the rest and target barrel directions.
    return v + cross(axis, v) + cross(axis, cross(axis, v))/max(0.0001, 1.0 + c);
}

fn spin(v: vec3f, q: vec4f) -> vec3f {
    return v + 2.0*cross(q.xyz, cross(q.xyz, v) + q.w*v);
}

// Camera-space pose shared by the hands, the prop and the projected
// flash at its tip. The firing ray continues to come from the camera.
fn riflePose(position: vec3f, normal: vec3f, part: i32, finish: i32) -> JointPose {
    let p = position;
    let n = normal;
    // The sight channel sits just below the centre ray at full aim.
    // Group 12 is the same rigid prop used by the soldiers above.
    let phase = u[4].x;
    let run = u[4].z;
    let walk = u[4].y;
    let kick = sq(u[4].w);
    let swap = min(u[5].x, 1.0 - u[5].x);
    let change = smoothstep(0.0, 0.32, swap);
    let bob = sin(phase)*walk;
    let lift = cos(phase*2.0)*walk;
    let idle = sin(helmetTime()*2.15)*(1.0 - holdingBreath());
    let freeHand = 1.0 - ads();
    // The hand reaches the cell before the two travel down its rake.
    let pull = smoothstep(0.286, 0.482, swap);
    if part == 12 && finish == 3 {
        p.y -= 0.194*pull;
        p.z += 0.172*pull;
    }
    let cuff = vec3f(-0.071,-0.065,-0.076);
    if part == 2 || part == 3 {
        if part == 3 {p = cuff;}
        let reach = smoothstep(0.018, 0.26, swap);
        let wrist = rot(-0.74*reach);
        let grip = vec2f(-0.045,-0.099);
        let hand = wrist*(p.yz-grip) + grip;
        let normalTurn = wrist*n.yz;
        n.y = normalTurn.x; n.z = normalTurn.y;
        p.y = hand.x - 0.068*reach - 0.194*pull;
        p.z = hand.y + 0.126*reach + 0.172*pull;
        p.x -= 0.05*sin(PI()*reach);
    }
    let pitch = freeHand*(-0.123 + lift*0.012 + 0.0037*idle - 0.106*run + 0.134*change)
        + kick*0.035;
    let yaw = freeHand*(-0.042 + 0.013*bob + 0.091*run - 0.51*change);
    let roll = freeHand*(bob*0.035 - run*0.34 - change*0.74);
    // The field rattles the weapon around its grip. Bracing the
    // stock reduces the excursion and never perturbs the shot ray.
    let tension = fieldLoad()*(0.16 + 0.84*freeHand);
    pitch += tension*(0.009*sin(helmetTime()*94.0) + 0.005*sin(helmetTime()*137.0));
    yaw += tension*(0.007*sin(helmetTime()*113.0) + 0.004*sin(helmetTime()*79.0));
    roll += tension*(0.013*sin(helmetTime()*83.0) + 0.021*interference());
    let shift1 = rot(roll)*p.xy;
    p.x = shift1.x; p.y = shift1.y;
    let shift2 = rot(roll)*n.xy;
    n.x = shift2.x; n.y = shift2.y;
    let shift3 = rot(pitch)*p.yz;
    p.y = shift3.x; p.z = shift3.y;
    let shift4 = rot(pitch)*n.yz;
    n.y = shift4.x; n.z = shift4.y;
    let shift5 = rot(yaw)*p.xz;
    p.x = shift5.x; p.z = shift5.y;
    let shift6 = rot(yaw)*n.xz;
    n.x = shift6.x; n.z = shift6.y;
    p += mix(vec3f(0.166 + 0.011*bob + 0.002*idle - 0.025*change,
                   -0.194 + 0.005*lift + 0.095*change - 0.002*run, -0.446),
             vec3f(0.0, -0.0612, -0.192), ads());
    p.z += 0.047*kick;
    let lower = smoothstep(0.0, 0.21, planting()) + smoothstep(4.62, 5.0, fuseSeconds());
    if calm() > 0.0 {
        lower += line[6].x + 0.095*(1.0 - smoothstep(0.0, 0.69, contactTime()))*calm()*(1.0 - ads());
    }
    if aboard() {
        lower = 1.0 - smoothstep(0.54, 0.975, runOut());
    }
    p.y -= lower*0.46;
    p.x += lower*0.11;
    if part == 3 {
        // The hand turns with the cell. Pivot the sleeve at the wrist
        // so the elbow stays below the camera throughout the reach.
        let rest = normalize(vec3f(-0.155,-0.164,0.310));
        let arm = normalize(vec3f(-0.11,-0.43-lower*0.46,-0.19) - p);
        let axis = cross(rest,arm);
        let c = dot(rest,arm);
        p += swing(position-cuff,axis,c);
        n = swing(normal,axis,c);
    }
    return JointPose(p,n);
}

fn rifleClip(p: vec3f) -> vec4f {
    let clip = project(vec3f(p.xy, -p.z));
    let scale = mix(1.945, 2.44, ads())/focal();
    clip.x *= scale;
    clip.y *= scale;
    return clip;
}

fn meshVertex(position: vec3f, normal: vec3f, paint: vec4f, joint: f32, instance_index: u32) -> MeshVertex {
    let output = MeshVertex(vec4f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), 0, 0, 0, 0.0);
    output.kit = 0;
    output.group = i32(joint + 0.5);
    output.kind = i32(paint.w*255.0 + 0.5);
    output.pigment = paint.rgb;
    output.localPos = position;
    let n = normal;
    let p = position;
    output.coverage = 1.0;
    if suitMesh() {
        let actor=i32(instance_index);
        if drawData.variant.x==5 {actor+=6;}
        if drawData.variant.x>=12 {
            actor=drawData.variant.x/12-1;
            output.group=1;
        }
        // The last four suits exchange the rifle for a launcher and a
        // spare tube. Both follow the physical weapon and pack if dropped.
        output.kit = fieldKit(actor);
        if drawData.variant.x==5 && output.kind==4 {
            let charge = traffic[breakerSlot(i32(instance_index))].w;
            output.pigment *= 0.21 + 1.77*charge;
        }
        let outfit = wearKit(output.kit, output.kind, p, output.group, actor);
        output.kind = outfit.mat; p = outfit.point;
        if !outfit.visible {
            output.position = vec4f(0.0, 0.0, 2.0, 1.0);
            return output;
        }
        if output.kind == 16 && output.group == 1 {
            let face=animateFace(output.kit,actor,position,normal,paint.rgb);
            p=face.p; n=face.n;
            output.localPos=faceMapping(position,paint.rgb);
            output.pigment.x=min(paint.r,0.5);
        }
        let heavy = actor >= 8;
        if (output.group == 12 && heavy) || (output.group >= 14 && !heavy) {
            output.position = vec4f(0.0, 0.0, 2.0, 1.0);
            return output;
        }
        if output.group >= 14 {
            output.group -= 2;
        }
        let slot = 384 + 2*(actor*14 + output.group);
        let q = u[slot + 1];
        if output.kind==17 && output.group==1 {
            let lock=movingLock(actor,output.kit,p,n,paint.rgb,fibreDetail(joint,instance_index));
            p+=lock.offset*0.001;n=lock.n;
            output.pigment=spin(lock.along,q);
            if lock.fibre.z>0.5 {output.localPos=lock.fibre.xyz;}
            if drawData.variant.x>=12 {output.coverage=lock.fibre.w;}
        }
        p = spin(p, q);
        n = spin(n, q);
        p += u[slot].xyz;
    }
    if drawData.variant.x == 2 {
        let pose = riflePose(position,normal,output.group,output.kind);
        let basis = mat3f(rightDir(), upDir(), -forwardDir());
        output.worldPos = eye() + basis*pose.p;
        output.surfaceNormal = basis*pose.n;
        output.position = rifleClip(pose.p);
        return output;
    }
    if drawData.variant.x == 3 {
        if planting() > 0.0 {
            // Carry the case into view and set it down in world space.
            let held = eye() + forwardDir()*0.95 - upDir()*(0.27 + 0.54*(1.0 - smoothstep(0.0, 0.27, planting())));
            p += mix(held, drawData.transform[3].xyz, smoothstep(0.31, 0.88, planting()));
        } else {
            p += drawData.transform[3].xyz;
        }
    }
    if drawData.variant.x == 0 {
        p += drawData.transform[3].xyz;
        if output.group >= 1 && output.group <= 5 {
            let i = output.group - 1;
            let center = u[10 + i].xyz;
            let a = normalize(u[15 + i].xyz);
            let b = normalize(u[25 + i].xyz - center);
            let axis = cross(a, b);
            let c = dot(a, b);
            p = center + swing(p - center, axis, c);
            n = swing(n, axis, c);
        }
    }
    if drawData.variant.x == 4 || (drawData.variant.x == 0 && collapsed()) {
        let id = output.kind;
        if drawData.variant.x == 0 {
            // Replace the intact skin. Each full CAD mount, including
            // its aimed barrel, rotates about its own detached body.
            if (output.group < 1 || output.group > 5) && (output.group < 11 || output.group > 15) {
                output.position = vec4f(0.0, 0.0, 2.0, 1.0);
                return output;
            }
            id = hullCount() + (select(output.group - 1, output.group - 11, output.group > 10));
            p -= drawData.transform[3].xyz;
        }
        let slot = 732 + 3*id;
        // Keep the cutaway readable as a large plate passes through the
        // overhead camera. Restore full opacity before it hits the soil.
        if overheadView() {
            let body = u[slot];
            let gap = distance(eye(), body.xyz) - body.w;
            let nearLens = 1.0 - smoothstep(0.75, 3.8, gap);
            output.coverage = 1.0 - nearLens*smoothstep(0.10, 2.4, u[slot + 2].w);
        }
        let q = u[slot + 1];
        p = u[slot].xyz + spin(p - u[slot + 2].xyz, q);
        n = spin(n, q);
        // A fallen convex plate may straddle the rally point. Keep its
        // exterior, but never render the inside against the player's
        // face. Each planar triangle has a constant signed eye distance.
        if drawData.variant.x == 4 && calm() > 0.0 {
            let gap = dot(eye() - p, n);
            output.coverage *= mix(1.0, smoothstep(0.10, 0.42, gap), smoothstep(0.06, 0.68, calm()));
        }
    }
    if drawData.variant.x>=12 {
        let edge=fibreEdge(p,output.pigment,output.localPos.x,output.coverage);
        p=edge.xyz;output.coverage=edge.w;
    }
    output.worldPos = p;
    output.surfaceNormal = n;
    output.position = clipPoint(p);
    return output;
}
