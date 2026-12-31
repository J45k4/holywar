fn ink(r: f32, w: f32, aa: f32) -> f32 {
    return 1.0 - smoothstep(w - aa, w + aa, abs(r));
}

fn silk(p: vec2f, dye: vec3f, aa: f32) -> vec3f {
    // Gold broken lozenge above a long taper. A double border rounds
    // the lashing at the top and continues down the split tails.
    let y = p.y - 1.02;
    let diamond = p.x + 0.63*abs(y);
    let ring = ink(diamond - 0.46, 0.047, aa)*smoothstep(0.018, 0.083, p.x);
    let centre = 1.0 - smoothstep(0.178 - aa, 0.178 + aa, p.x + abs(y)*0.49);
    let point = ink(p.x, 0.047, aa)*smoothstep(0.09, 0.24, y)*(1.0 - smoothstep(0.87, 1.35, y));
    let trim = max(ink(p.x - 0.565, 0.021, aa), ink(p.y - 0.116, 0.031, aa));
    let gold = vec3f(0.97, 0.772, 0.405);
    return mix(dye, gold, sat(ring + centre + point + trim*0.76));
}

fn ranksFragment(pixel: RanksVertex) -> vec4f {
    let color = vec4f(0.0);
    let view = eye() - pixel.worldPos;
    let d = length(view);
    view /= max(0.001, d);
    let n = normalize(pixel.surfaceNormal);
    let cloth = cross(dpdx(pixel.worldPos), dpdy(pixel.worldPos));
    let p = vec2f(abs(pixel.localPos.x - 0.244), 5.65 - pixel.localPos.y);
    let aa = clamp(0.48*fwidth(p.x) + 0.31*fwidth(p.y), 0.002, 0.13);
    let base = pixel.pigment;
    if drawData.variant.x == 2 && pixel.part > 0 {
        n = normalize(cloth);
        if pixel.part != 3 {
            base = silk(p, base, aa);
        }
    }
    if dot(n, view) < 0.0 {
        n = -n;
    }
    let armour = pixel.kind == 1 || pixel.kind == 3 || pixel.kind == 4;
    if drawData.variant.x == 1 && pixel.part == 1 {
        base *= 0.63;
    }
    if pixel.kind == 4 {base = mix(base,vec3f(0.57,0.65,0.73),0.49);}
    base = engine_lit(pixel.worldPos,n,base,select(0.61,0.36,armour),select(0.0,0.38,armour));
    if drawData.variant.x == 2 && pixel.part > 0 {
        // Light bleeds through the thin wet fabric from the sky behind.
        base += pixel.pigment*(0.31 + 0.46*abs(dot(n, sun())));
    } else {
        base *= mix(0.69, 1.0, smoothstep(0.0, 0.53, pixel.localPos.y));
        if pixel.part == 1 && pixel.localPos.y < 1.726 {
            base *= 0.69;
        }
    }
    color = vec4f(roadMist(pixel.worldPos, d, base), 1.0);
    return color;
}
