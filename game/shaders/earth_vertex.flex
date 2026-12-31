struct EarthVertex {
    position: vec4f,
    p: vec3f,
    tone: f32
}

// Scattered low clods break the grazing-angle reflection at puddle edges.
// Snap the placement grid to the world, so individual rocks never slide.
fn earthVertex(vertex_index: u32) -> EarthVertex {
    let output = EarthVertex(vec4f(0.0), vec3f(0.0), 0.0);
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    output.p = vec3f(0.0);
    output.tone = 0.0;
    let id = vec2i((i32(vertex_index)/18)%152, (i32(vertex_index)/18)/152);
    let grid = floor(eye().xz/0.215) + vec2f(id - 76);
    let k = hash2(grid);
    let m = hash2(grid + 47.0);
    let xz = (grid + vec2f(k, m))*0.215;
    if (fuseSeconds() > 0.0 || planting() > 0.6) && distance(xz, chargePos().xz) < 0.38 {
        return output;
    }
    let d = distance(eye().xz, xz);
    if d > 16.0 {
        return output;
    }
    let lo = sample_level(storm, xz*0.055, 0.0);
    let wr = sample_level(storm, xz*0.171 + lo.gg*0.033, 0.0);
    let level = lo.g*0.33 + wr.g*0.23 + 0.215;
    let dirt = smoothstep(0.419, 0.539, level);
    let size = (0.018 + 0.093*k*k)*dirt*(1.0 - calm()*0.63);
    if size < 0.012 {
        return output;
    }
    size *= 1.0 - smoothstep(10.0, 16.0, d);
    let triangle = (i32(vertex_index)%18)/3;
    let corner = i32(vertex_index)%3;
    let i = (triangle + (select(0, 1, corner == 1)))%6;
    let angle = f32(i)*PI()/3.0 + m*6.28;
    let n = hash2(grid + 17.0 + f32(i)*0.721);
    let high = hash2(grid + 146.0);
    let offset = vec2f(cos(angle), sin(angle)*(0.61 + high*0.41))*size*(0.84 + 0.77*n);
    let node = xz + offset;
    if corner == 2 {
        node = xz + vec2f(k - 0.5, m - 0.5)*size;
    }
    let dy = select(-0.014, size*(0.17 + high*0.54), corner == 2);
    output.p = vec3f(node.x, groundAt(node) + dy, node.y);
    output.tone = high;
    output.position = clipPoint(output.p);
    return output;
}
