struct TransportVertex {
    position: vec4f,
    localPos: vec3f,
    skinPos: vec3f,
    worldPos: vec3f,
    surfaceNormal: vec3f,
    pigment: vec3f,
    kind: i32,
    kit: i32,
    group: i32,
    bay: i32,
    carrier: i32,
    coverage: f32
}

uniform front: array<vec4f, 896> binding(4);

fn rider(idx: i32) -> vec4f {
    if idx < 896 {
        return front[idx];
    }
    return rear[idx - 896];
}

// Ship 07 is also drawn in cabin coordinates before the player exits.
// Keep each passenger's face and helmet tied to the same seat in both views.
fn passengerKit(ship: i32, seat: i32) -> i32 {
    if ship==6 && seat<6 {return i32(rear[1002+seat].z);}
    return fieldKit(6+seat+3*ship);
}

fn transportVertex(position: vec3f, normal: vec3f, paint: vec4f, joint: f32, instance_index: u32) -> TransportVertex {
    let output = TransportVertex(vec4f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), 0, 0, 0, 0, 0, 1.0);
    let p = position;
    let n = normal;
    output.kit = 0;
    output.bay = i32(instance_index);
    output.kind = i32(paint.w*255.0 + 0.5);
    output.group = i32(joint + 0.5);
    output.pigment = paint.rgb;
    output.localPos = position;
    output.skinPos = position;
    let part = drawData.variant.x%3;
    let fleet = drawData.variant.x%12 >= 3;
    let farView = drawData.variant.x%12 >= 6;
    let fibres = drawData.variant.x>=12;
    if fibres {
        output.group=1;
        output.bay=drawData.variant.x/12-7;
    }
    output.carrier = -1;
    let gate = hatch();
    if fleet {
        if part == 1 {
            let id = 48+output.bay;
            if !fibres {id=i32(hulls[select(664 + output.bay, 719 - output.bay, farView)].x);}
            output.carrier = id/8;
            output.bay = id%8;
            output.kit = passengerKit(output.carrier, output.bay);
            let outfit = wearKit(output.kit, output.kind, p, output.group, 6+output.bay);
            output.kind = outfit.mat; p = outfit.point;
            if !outfit.visible {
                output.position = vec4f(0.0, 0.0, 2.0, 1.0);
                return output;
            }
            if !farView && output.kind == 16 && output.group == 1 {
                let face=animateFace(output.kit,id,position,normal,paint.rgb);
                p=face.p; n=face.n;
                output.localPos=faceMapping(position,paint.rgb);
                output.pigment.x=min(paint.r,0.5);
            }
            let k = 2*(id*14 + output.group);
            let q = rider(k + 1);
            if output.kind==17 && output.group==1 {
                let lock=movingLock(6+output.bay,output.kit,p,n,paint.rgb,fibreDetail(joint,instance_index));
                p+=lock.offset*0.001;n=lock.n;
                output.pigment=jointTurn(q,lock.along);
                if lock.fibre.z>0.5 {output.localPos=lock.fibre.xyz;}
                if fibres {output.coverage=lock.fibre.w;}
            }
            p = jointTurn(q, p) + rider(k).xyz;
            n = jointTurn(q, n);
        } else {
            let count = select(2, 6, part == 0);
            let idx = output.bay/count;
            output.carrier = i32(hulls[select(720 + idx, 726 - idx, farView)].x);
            output.bay = output.bay%count;
            gate = hulls[600 + output.carrier].x;
            // A sealed hull only exposes the weather face of its hatch.
            if gate == 0.0 && hulls[600 + output.carrier].w < 0.5 && !lostShip(output.carrier) && boreCount(output.carrier) == 0 && (part == 0 || output.bay != 0) {
                output.position = vec4f(0.0, 0.0, 2.0, 1.0);
                return output;
            }
        }
    } else if part == 1 {
        if !fibres {output.bay = (output.bay + 4)%8;}
        output.kit = passengerKit(6, output.bay);
        let outfit = wearKit(output.kit, output.kind, p, output.group, 6+output.bay);
        output.kind = outfit.mat; p = outfit.point;
        if !outfit.visible {
            output.position = vec4f(0.0, 0.0, 2.0, 1.0);
            return output;
        }
        if output.kind == 16 && output.group == 1 {
            let face=animateFace(output.kit,48+output.bay,position,normal,paint.rgb);
            p=face.p; n=face.n;
            output.localPos=faceMapping(position,paint.rgb);
            output.pigment.x=min(paint.r,0.5);
        }
        let slot = 732 + 2*(output.bay*14 + output.group);
        let q = u[slot + 1];
        if output.kind==17 && output.group==1 {
            let lock=movingLock(6+output.bay,output.kit,p,n,paint.rgb,fibreDetail(joint,instance_index));
            p+=lock.offset*0.001;n=lock.n;
            output.pigment=jointTurn(q,lock.along);
            if lock.fibre.z>0.5 {output.localPos=lock.fibre.xyz;}
        }
        p = jointTurn(q, p) + u[slot].xyz;
        n = jointTurn(q, n);
    }
    if part != 1 {
        // The near cabin and the field model share fixtures, pivots, leaves
        // and sill. Work in the descent coordinates until the last transform.
        p.y += 0.18;
        if part == 0 {
            p.z += 60.95 + 1.30*f32(output.bay);
            if output.group == 3 {
                let anchor = vec3f(sign(p.x)*0.893, 2.431, 60.95 + 1.3*f32(output.bay) + 0.286);
                let age = select(u[965].z, hulls[hullSlot(output.carrier)].w, fleet);
                let phase = select(cabinTime(), seconds() + f32(output.carrier), fleet);
                let sw = sin(phase*4.7 + f32(output.bay)*1.3)*0.10 + (select(u[965].y*0.58, 0.36, fleet))*sin(age*12.0)*exp(-age*2.7);
                let swing = rot(sw);
                let shift1 = anchor.xy + swing*(p.xy - anchor.xy);
                p.x = shift1.x; p.y = shift1.y;
                let shift2 = swing*n.xy;
                n.x = shift2.x; n.y = shift2.y;
            }
        } else if output.bay == 0 {
            // Telescoping doors nest behind the two outer armour cheeks.
            if output.group == 1 || output.group == 2 {
                p.x = p.x*(1.0 - gate*0.49) + (select(1.0, -1.0, output.group == 1))*1.234*gate;
            }
            if output.group == 4 {
                if gate < 0.001 {
                    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
                    return output;
                }
                p.z *= gate;
                p.y = 0.18 + (p.y - 0.18)*gate;
            }
            p.z += 60.3;
        } else {
            if output.group == 4 {
                output.position = vec4f(0.0, 0.0, 2.0, 1.0);
                return output;
            }
            let shift3 = vec2f(0.0, 68.1) - p.xz;
            p.x = shift3.x; p.z = shift3.y;
            let shift4 = -n.xz;
            n.x = shift4.x; n.z = shift4.y;
        }
        // Sample damage in material space. The door's paint and torn
        // holes travel as one when the two leaves retract.
        output.skinPos = vec3f(-p.x, p.y, 64.5 - p.z);
        if part == 2 && output.bay == 0 && (output.group == 1 || output.group == 2) {
            output.skinPos.x = -position.x;
        }
        if fleet {
            let shift5 = vec2f(0.0, 64.5) - p.xz;
            p.x = shift5.x; p.z = shift5.y;
            let shift6 = -n.xz;
            n.x = shift6.x; n.z = shift6.y;
            if lostShip(output.carrier) {
                // Two pressure frames travel with the hatch, four with the
                // centre shell. The forward bulkhead stays with the nose.
                let piece = select((select(0, 2, output.bay < 2)), (select(1, 2, output.bay == 0)), part == 2);
                let k = jointSlot(output.carrier, piece);
                let q = hulls[k + 1];
                p = hulls[k].xyz + jointTurn(q, p - hulls[1 + piece].xyz);
                n = jointTurn(q, n);
            } else {
                p = shipPoint(output.carrier, p);
                n = shipTurn(output.carrier, n);
            }
        }
    }
    if !fleet && part != 1 {
        p.y += u[966].x;
    }
    if fibres && fleet {
        let edge=fibreEdge(p,output.pigment,output.localPos.x,output.coverage);
        p=edge.xyz;output.coverage=edge.w;
    }
    output.worldPos = p;
    output.surfaceNormal = n;
    output.position = clipPoint(p);
    return output;
}
