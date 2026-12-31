struct GlanceVertex {
    position: vec4f,
    eventData: vec3f,
    firstPart: i32
}

// A conservative screen bound for one illuminated warrior. The actual
// surface and depth come from its moving joints in the fragment stage.
fn glanceVertex(vertex_index: u32) -> GlanceVertex {
    let output = GlanceVertex(vec4f(0.0), vec3f(0.0), 0);
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    let j = i32(vertex_index)/6;
    let k = i32(vertex_index)%6;
    output.eventData = line[877 + j].xyz;
    output.firstPart = 517 + j*30;
    let root = line[345 + j];
    let corner = vec2f(select(-1.0, 1.0, (k == 1 || k == 2 || k == 4)), select(-1.0, 1.0, (k == 2 || k == 4 || k == 5)));
    let c = camera(root.xyz + vec3f(0.0, root.w, 0.0) - eye());
    if c.z < -1.32 {
        return output;
    }
    let centre = c.xy/max(0.14, c.z);
    let radius = (vec2f(0.81, 1.19) + abs(centre)*1.32)*root.w/max(0.1, c.z - 1.11);
    output.position = vec4f(clamp((centre + corner*radius)*focal()*vec2f(1.0/aspect(), 1.0), vec2f(-1.0), vec2f(1.0)), 0.0, 1.0);
    return output;
}
