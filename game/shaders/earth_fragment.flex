fn earthFragment(pixel: EarthVertex) -> vec4f {
    let color = vec4f(0.0);
    let n = normalize(cross(dpdx(pixel.p), dpdy(pixel.p)));
    if origin_top_left() {n = -n;}
    let dirt = sample(mud, pixel.p.xz*0.482);
    n = normalize(n + (dirt.rgb - 0.5)*0.49);
    let thrown = pixel.tone < 0.0;
    let shade = select(pixel.tone, -1.0 - pixel.tone, thrown);
    let loam = vec3f(0.186,0.134,0.097)*(0.81 + 0.32*shade + 0.24*dirt.a);
    let base = engine_lit(pixel.p,n,loam,select(0.67,0.64,thrown),0.0);
    base *= 0.53 + 0.47*smoothstep(-0.01, 0.024, pixel.p.y - groundAt(pixel.p.xz));
    let d = distance(pixel.p, eye());
    let soil = mix(base, fogTint(), 1.0 - exp(-d*(select(0.027, 0.015, thrown))));
    if calm() > 0.0 {
        soil = mix(soil, roadMist(pixel.p, d, base), calm());
    }
    color = vec4f(soil, 1.0);
    return color;
}
