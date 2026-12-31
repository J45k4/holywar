fn hudFragment(pixel: HudVertex) -> vec4f {
    let color = vec4f(0.0);
    let a = select(smoothstep(0.10, 0.87, sample(font, pixel.st).r), 1.0, pixel.st.x < 0.0);
    color = vec4f(pixel.ink.rgb, pixel.ink.a*a);
    return color;
}
