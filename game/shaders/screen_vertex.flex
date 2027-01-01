struct ScreenVertex {
    position: vec4f,
    screen: vec2f,
    flashOrigin: vec2f
}

fn screenVertex(vertex_index: u32) -> ScreenVertex {
    let output = ScreenVertex(vec4f(0.0), vec2f(0.0), vec2f(0.0));
    output.screen = vec2f(select(-1.0, 3.0, i32(vertex_index) == 1), select(-1.0, 3.0, i32(vertex_index) == 2));
    output.position = vec4f(output.screen, 0.0, 1.0);
    return output;
}

fn postVertex(vertex_index: u32) -> ScreenVertex {
    let output = screenVertex(vertex_index);
    if u[30].w < 0.3 {
        // Centre of the split tip in tools/rifle.py, including recoil.
        let tip = riflePose(vec3f(0.0,0.0171,-0.495),vec3f(0.0),12,1);
        let clip = rifleClip(tip.p);
        output.flashOrigin = clip.xy/clip.w;
    }
    return output;
}
