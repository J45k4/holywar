struct HudVertex {
    position: vec4f,
    ink: vec4f,
    st: vec2f
}

fn hudVertex(vertex: vec2i, texel: vec2i, tint: vec4f) -> HudVertex {
    let output = HudVertex(vec4f(0.0), vec4f(0.0), vec2f(0.0));
    output.position = vec4f((vec2f(vertex)/u[32].xy*2.0 - 1.0)*vec2f(1.0, -1.0), 0.0, 1.0);
    output.ink = tint;
    output.st = vec2f(texel)/vec2f(1024.0, 512.0);
    return output;
}
