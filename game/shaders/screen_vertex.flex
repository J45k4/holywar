struct ScreenVertex {
    position: vec4f,
    screen: vec2f
}

fn screenVertex(vertex_index: u32) -> ScreenVertex {
    let output = ScreenVertex(vec4f(0.0), vec2f(0.0));
    output.screen = vec2f(select(-1.0, 3.0, i32(vertex_index) == 1), select(-1.0, 3.0, i32(vertex_index) == 2));
    output.position = vec4f(output.screen, 0.0, 1.0);
    return output;
}
