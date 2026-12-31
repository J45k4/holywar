// Premultiplied output. Light adds to the scene and smoke also obscures it.
fn airFxFragment(pixel: AirFxVertex) -> vec4f {
    let color = vec4f(0.0);
    let r = dot(pixel.uv, pixel.uv);
    if pixel.style == 0 {
        color = pixel.glow*max(0.0, exp(-4.3*r) - 0.013)*(0.41 + exp(-19.0*r)*1.04);
        return color;
    }
    let t = pixel.uv.y*0.5 + 0.5;
    let x = abs(pixel.uv.x);
    if pixel.style == 1 {
        let band = 0.95 + 0.142*sin(t*24.0 - seconds()*48.0);
        let jet = exp(-sq(x)*3.2)*sq(1.0 - t)*band;
        let core = vec3f(0.681, 0.81, 0.89)*exp(-sq(x)*15.0)*sq(1.0 - t)*0.62;
        color = vec4f(pixel.glow.rgb*jet + core*sat(pixel.glow.b + pixel.glow.g), 0.0);
        return color;
    }
    if pixel.style == 3 {
        color = pixel.glow*exp(-sq(x)*4.3)*(1.0 - sq(pixel.uv.y));
        return color;
    }
    if pixel.style == 4 {
        color = pixel.glow*exp(-sq(x)*3.7)*sq(1.0 - t);
        return color;
    }
    if pixel.style == 5 {
        let haze = pixel.glow.a*exp(-sq(x)*4.1);
        color = vec4f(pixel.glow.rgb*haze, haze);
        return color;
    }
    if r > 1.0 {
        discard;
    }
    let scroll = vec2f(pixel.seed*0.719, pixel.seed*0.39 - seconds()*0.064);
    let warp = sample_level(storm, pixel.uv*0.24 + scroll, 1.0).rg - 0.5;
    let vapor = sample_level(storm, pixel.uv*0.34 + warp*0.18 + scroll, 1.4);
    let grain = vapor.r*0.5 + vapor.g*0.32 + vapor.b*0.18;
    let density = pixel.glow.a*(1.0 - smoothstep(0.04, 1.0, r));
    if pixel.style == 2 {
        let opacity = density*smoothstep(0.26, 0.65, grain);
        let c = pixel.glow.rgb*(0.78 + 0.38*grain + 0.07*pixel.uv.y);
        color = vec4f(c*opacity, opacity);
    } else {
        let f = smoothstep(0.21, 0.89, grain + 0.34*density - 0.24*r);
        let opacity = density*f;
        let c = pixel.glow.rgb*f + vec3f(0.41, 0.64, 0.48)*pow(f, 7.0);
        color = vec4f(c*opacity, opacity*0.93);
    }
    return color;
}
