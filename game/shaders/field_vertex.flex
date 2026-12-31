struct FieldVertex {
    position: vec4f,
    pos: vec3f,
    fieldNormal: vec3f,
    angle: f32,
    shellSide: f32
}

fn fieldVertex(vertex_index: u32) -> FieldVertex {
    let output = FieldVertex(vec4f(0.0), vec3f(0.0), vec3f(0.0), 0.0, 0.0);
    // Vertically extruded curtain with a smoothly rounded crown and open foot.
    let ring = i32(vertex_index)/6;
    let k = i32(vertex_index)%6;
    let side = ring%144 + (select(0, 1, (k == 1 || k == 2 || k == 4)));
    let top = select(0, 1, (k == 2 || k == 4 || k == 5));
    let level = ring/144 + top;
    output.angle = f32(side)*(2.0*PI()/144.0);
    let a = vec2f(sin(output.angle), cos(output.angle));
    output.shellSide = 0.0;
    if ring/144 >= 25 {
        output.shellSide = select(1.0, -1.0, (ring/144 == 25));
        let xz = spire().xz + a*(u[8].w + output.shellSide*fieldContact().w);
        output.pos = vec3f(xz.x, fieldContact().y + (select(-4.0, 7.0, top == 1)), xz.y);
        output.fieldNormal = vec3f(a.x, 0.0, a.y);
        output.position = clipPoint(output.pos);
        return output;
    }
    let crown = max(0.0, f32(level - 1))*(PI()*0.5/24.0);
    let base = u[8].x + u[8].y*0.78;
    let cap = u[8].y*0.22 + 4.0;
    let h = select(base + sin(crown)*cap, -3.0, (level == 0));
    output.pos = vec3f(spire().x + a.x*fieldRadius(h), h, spire().z + a.y*fieldRadius(h));
    output.fieldNormal = normalize(vec3f(a.x*cos(crown), sin(crown)*u[8].w/cap, a.y*cos(crown)));
    output.position = clipPoint(output.pos);
    return output;
}
