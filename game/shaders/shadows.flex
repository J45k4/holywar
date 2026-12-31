// Ask the colour vertex functions for their final world-space positions.
// An unequipped item or a retired body can explicitly reject a vertex.
// Leave ordinary off-screen geometry intact so it can still cast a shadow.
fn castPoint(clip: vec4f, point: vec3f) -> EngineDepth {
    if clip.w == 1.0 && clip.z == 2.0 { return EngineDepth(clip, 1.0); }
    return engine_shadow_vertex(point);
}
fn kitShadow(p: vec3f, n: vec3f, paint: vec4f, joint: f32, instance_index: u32) -> EngineDepth {
    let v = meshVertex(p,n,paint,joint,instance_index);
    return castPoint(v.position, v.worldPos);
}
fn shipShadow(p: vec3f, n: vec3f, paint: vec4f, joint: f32, instance_index: u32) -> EngineDepth {
    let v = airframeVertex(p,n,paint,joint,instance_index);
    return castPoint(v.position, v.worldPos);
}
fn guardShadow(p: vec3f, n: vec3f, paint: vec4f, joint: f32, instance_index: u32) -> EngineDepth {
    let v = guardVertex(p,n,paint,joint,instance_index);
    return castPoint(v.position, v.worldPos);
}
fn troopShadow(p: vec3f, n: vec3f, paint: vec4f, joint: f32, instance_index: u32) -> EngineDepth {
    let v = transportVertex(p,n,paint,joint,instance_index);
    return castPoint(v.position, v.worldPos);
}
