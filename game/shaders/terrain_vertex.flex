struct TerrainVertex {
    position: vec4f,
    surface: vec3f,
    soilNormal: vec3f,
    churn: vec2f,
    verticalSpeed: f32
}

fn terrainVertex(grid: vec4u, vertex_index: u32) -> TerrainVertex {
    let tile = vec3f(grid.xyz);
    let output = TerrainVertex(vec4f(0.0), vec3f(0.0), vec3f(0.0), vec2f(0.0), 0.0);
    let offset = vec2i(i32(vertex_index)%33, i32(vertex_index)/33);
    if tile.z > 48.0 {
        let ij = vec2i(tile.xy)*32 + offset;
        let xz = vec2f(ij - vec2i(512))*1.6 + vec2f(0.0, 10.0);
        let dx = hillNode(ij + vec2i(1, 0)) - hillNode(ij - vec2i(1, 0));
        let dz = hillNode(ij + vec2i(0, 1)) - hillNode(ij - vec2i(0, 1));
        output.soilNormal = normalize(vec3f(-dx, 3.2, -dz));
        output.churn = vec2f(0.0);
        output.verticalSpeed = 0.0;
        output.surface = vec3f(xz.x, hillNode(ij), xz.y);
        output.position = clipPoint(output.surface);
        return output;
    }
    // Undamaged tiles need four cells across while the ground is moving.
    let stepSize = i32(tile.z);
    if u[367].x > 0.0 {
        stepSize = min(8, stepSize);
    }
    let ij = vec2i(tile.xy)*32 + offset*stepSize;
    let xz = vec2f(ij - vec2i(512, 462))*0.2;
    // The undisturbed perimeter spans the last few metres to the fog plane.
    if line[2].x < 0.5 {
        if ij.x == 0 {
            xz.x = -375.0;
        }
        if ij.x == 1024 {
            xz.x = 375.0;
        }
        if ij.y == 0 {
            xz.y = -375.0;
        }
        if ij.y == 1024 {
            xz.y = 375.0;
        }
    }
    let h = 0.0;
    output.soilNormal = vec3f(0.0, 1.0, 0.0);
    output.churn = vec2f(0.0);
    output.verticalSpeed = 0.0;
    if tile.z < 2.0 || u[367].x > 0.0 {
        let cellData = texture_load(heights, ij, 0);
        let motion = motionAt(vec2f(ij));
        h = elevation(cellData) + motion.x;
        output.verticalSpeed = motion.y;
        output.churn = cellData.ba;
        if ij.x > 0 && ij.y > 0 && ij.x < 1024 && ij.y < 1024 {
            let dx = heightNode(ij + vec2i(1, 0)) - heightNode(ij - vec2i(1, 0));
            let dz = heightNode(ij + vec2i(0, 1)) - heightNode(ij - vec2i(0, 1));
            // Convert the 1.6 m wave slopes to the same 40 cm span.
            output.soilNormal = normalize(vec3f(-dx - motion.z*0.25, 0.4, -dz - motion.w*0.25));
        }
    }
    output.surface = vec3f(xz.x, h, xz.y);
    output.position = clipPoint(output.surface);
    return output;
}
