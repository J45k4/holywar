fn rainFragment(pixel: RainVertex) -> vec4f {
    let color = vec4f(0.0);
    let fade = max(0.0, 1.0 - pixel.uv.x*pixel.uv.x);
    color = vec4f(pixel.glow*exp(-4.0*pixel.uv.y*pixel.uv.y)*fade, 0.0);
    return color;
}
