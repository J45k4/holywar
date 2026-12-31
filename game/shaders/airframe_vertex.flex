struct AirframeVertex {
    position: vec4f,
    localPos: vec3f,
    worldPos: vec3f,
    surfaceNormal: vec3f,
    pigment: vec3f,
    kind: i32,
    ship: i32
}

fn airframeVertex(position: vec3f, normal: vec3f, paint: vec4f, part: f32, instance_index: u32) -> AirframeVertex {
    let output = AirframeVertex(vec4f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), vec3f(0.0), 0, 0);
    output.ship = i32(instance_index);
    output.kind = i32(paint.w*255.0 + 0.5);
    output.pigment = paint.rgb;
    output.localPos = position;
    if drawData.variant.x == 0 {
        if traffic[1 + 2*output.ship].y > 144.0 {
            output.position = vec4f(0.0, 0.0, 2.0, 1.0);
            return output;
        }
        if lostShip(output.ship) {
            let id = i32(part + 0.5);
            let k = jointSlot(output.ship, id);
            let q = hulls[k + 1];
            output.worldPos = hulls[k].xyz + jointTurn(q, position - hulls[1 + id].xyz);
            output.surfaceNormal = jointTurn(q, normal);
        } else {
            output.worldPos = shipPoint(output.ship, position);
            output.surfaceNormal = shipTurn(output.ship, normal);
        }
    } else {
        let k = flightSlot(output.ship);
        if traffic[k].w > 2.5 {
            output.position = vec4f(0.0, 0.0, 2.0, 1.0);
            return output;
        }
        let axis = -normalize(select(traffic[k + 1].xyz, traffic[k + 38].xyz, traffic[k].w > 1.5));
        let side = normalize(cross(select(vec3f(0.0, 0.0, 1.0), vec3f(0.0, 1.0, 0.0), abs(axis.y) < 0.98), axis));
        let basis = mat3f(side, cross(axis, side), axis);
        let size = select(1.0, 0.45, traffic[k + 36].w >= 8.0);
        let p = position;
        let n = normal;
        if traffic[k].w > 1.5 {
            let roll = rot(traffic[k + 37].w);
            let shift1 = roll*p.xy;
            p.x = shift1.x; p.y = shift1.y;
            let shift2 = roll*n.xy;
            n.x = shift2.x; n.y = shift2.y;
        }
        output.worldPos = traffic[k].xyz + basis*p*size;
        output.surfaceNormal = basis*n;
    }
    output.position = clipPoint(output.worldPos);
    return output;
}
