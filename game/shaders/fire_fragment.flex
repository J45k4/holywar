fn fireFragment(pixel: FireVertex) -> vec4f {
    let color = vec4f(0.0);
    let power = 0.0;
    if pixel.style == 0 || pixel.style == 2 {
        let r = length(pixel.uv);
        let bell = max(0.0, exp(-3.55*r*r) - 0.029);
        power = select(bell*(0.24*exp(-3.8*r) + exp(-11.0*r)), bell*exp(-1.78*r), pixel.style == 2);
    } else {
        power = exp(-pixel.uv.y*pixel.uv.y*(select(6.0, 4.0, pixel.style == 1)));
        if pixel.style == 1 {
            power *= 1.0 - pow(abs(pixel.uv.x), 5.0);
        } else if pixel.style != 4 {
            power *= 1.0 - smoothstep(0.38, 1.0, abs(pixel.uv.x));
        }
    }
    color = vec4f(pixel.glow*power, 0.0);
    return color;
}
