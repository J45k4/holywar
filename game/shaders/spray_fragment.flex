fn sprayFragment(pixel: SprayVertex) -> vec4f {
    let color = vec4f(0.0);
    let n = sample(storm, pixel.uv*0.19 + pixel.seed);
    if pixel.seed.x < 0.0 {
        color = vec4f(pixel.tint.rgb, pixel.tint.a*(1.0 - smoothstep(0.07, 1.0, dot(pixel.uv, pixel.uv))));
        return color;
    }
    let edge = 1.0 - smoothstep(0.12, 1.0, length(pixel.uv) + (n.r - 0.43)*0.67);
    color = vec4f(pixel.tint.rgb*(0.82 + 0.39*n.g), pixel.tint.a*edge*edge*(0.47 + n.b*0.89));
    return color;
}
