fn splashFragment(pixel: SplashVertex) -> vec4f {
    let color = vec4f(0.0);
    let key = pixel.surface.x;
    let age = pixel.surface.y;
    let alpha = pixel.surface.z;
    let clay = mix(vec3f(0.073, 0.051, 0.041), vec3f(0.247, 0.197, 0.159), key);
    let wreck = pixel.jet > 1.5 || pixel.jet < 0.0;
    let glint = 0.0;
    // Stretched striations become separate rivulets, then perforate as
    // the jet thins. Noise is anchored to the water instead of the screen.
    let st = pixel.uv*vec2f(0.085, 0.18) + vec2f(key, key*0.41);
    let n = sample(storm, st);
    let grit = sample(storm, st*vec2f(2.2, 0.72));
    if pixel.jet > 0.5 {
        let edge = abs(pixel.uv.x + 0.51*(n.g - 0.5)) + 0.79*sq(pixel.uv.y);
        let fullness = select(1.09, 0.97, wreck);
        let mask = fullness - edge + 1.12*(n.b - 0.5) + 0.73*(grit.b - 0.5) - age*(select(1.21, 0.73, wreck));
        alpha *= smoothstep(-0.052, 0.13, mask)*smoothstep(0.0, 0.09, pixel.uv.y)*(1.0 - smoothstep(0.86, 1.0, pixel.uv.y));
        clay *= 0.43 + 0.75*n.g + 0.42*grit.b;
        glint = smoothstep(0.59, 0.95, grit.b + 0.14*n.a)*(0.14 + 0.97*edge);
    } else {
        let rim = length(vec2f(pixel.uv.x, 2.0*pixel.uv.y - 1.0));
        alpha *= 1.0 - smoothstep(0.52, 1.0, rim);
        glint = (0.13 + 0.54*step(0.68, key))*smoothstep(-0.01, 1.0, pixel.uv.x + pixel.uv.y);
    }
    if wreck {
        clay *= vec3f(0.82, 0.76, 0.70);
        glint *= select(1.19, 0.7, pixel.jet > 1.5);
    }
    let wet = clay + vec3f(0.71, 0.81, 0.94)*glint + hot()*exp(-age*15.0)*(0.19 + glint*1.35);
    color = vec4f(mix(wet, fogTint(), pixel.surface.w), alpha);
    return color;
}
