fn airframeFragment(pixel: AirframeVertex) -> vec4f {
    let color = vec4f(0.0);
    let n = normalize(pixel.surfaceNormal);
    let v = normalize(eye() - pixel.worldPos);
    let d = distance(eye(), pixel.worldPos);
    if drawData.variant.x == 1 {
        let c = engine_lit(pixel.worldPos,n,pixel.pigment,0.39,0.34);
        if pixel.kind == 7 {
            c = vec3f(1.0, 0.51, 0.13);
        }
        color = vec4f(mix(c, fogTint(), 0.42*mistAmount(pixel.worldPos, d)), 1.0);
        return color;
    }
    let veil = smoothstep(83.0, 137.0, pixel.worldPos.y);
    if veil > 0.0 && veil >= hash2(pixelXY(pixel.position)) {
        discard;
    }
    let p = pixel.localPos;
    let burn = boreFinish(pixel.ship, p);
    if burn.w < 0.0 {
        discard;
    }
    let uv = p.xz + p.yy*vec2f(0.34, 1.14) + p.zy*vec2f(0.53, 0.43);
    let plates = sample(mud, uv*vec2f(0.135, 0.182));
    let wear = sample(storm, uv*vec2f(0.34, 0.72));
    let slot = hullSlot(pixel.ship);
    let scar = hulls[slot];
    let damage = hulls[slot + 1];
    let torn = damage.x >= 1.0;
    let thrust = traffic[1 + 2*pixel.ship].w;
    let ice = vec3f(0.4, 0.754, 1.0);
    n = normalize(n + (vec3f(plates.rg, wear.b) - 0.5)*0.127);
    let edge = pow(1.0 - sat(dot(n, v)), 3.0);
    let hull = pixel.pigment*mix(0.8, 1.05, hash(f32(pixel.ship) + 0.55))*(0.67 + 0.26*plates.b + 0.22*wear.r);
    let shelter = smoothstep(0.15, 2.4, p.y);
    let glass = pixel.kind == 2;
    let dye = select(hull,vec3f(0.045,0.066,0.092),glass);
    let finish = select(0.34 + 0.22*plates.a,0.14,glass);
    let c = engine_display(engine_radiance(pixel.worldPos,n,dye,finish,0.44,
                            select(0.14,0.83,glass),0.68 + 0.32*shelter));
    // Cold spill from the lift jets and a warmer bounce from the hot exhaust.
    let nearJet = length(abs(p.xz) - vec2f(5.36, 1.98));
    c += ice*thrust*exp(-nearJet*0.65)*0.32*(1.0 - smoothstep(0.75, 2.0, p.y));
    if pixel.kind == 3 {
        c = vec3f(1.0, 0.168, 0.021)*(0.4 + 2.0*shipFlash(pixel.ship));
    }
    if pixel.kind == 4 {
        c = vec3f(1.0, 0.88, 0.665)*1.48;
    }
    if pixel.kind == 5 {
        c = mix(vec3f(0.052), ice*1.94, thrust);
    }
    if pixel.kind == 6 {
        c = mix(vec3f(0.976, 0.167, 0.04), vec3f(0.12, 1.0, 0.659), hulls[600 + pixel.ship].x);
    }
    if damage.x > 0.0 {
        let r = distance(pixel.worldPos, scar.xyz);
        let heat = exp(-scar.w*5.0);
        let charred = smoothstep(0.35, 0.76, wear.b*0.59 + plates.r*0.63);
        if torn {
            c *= 0.39 + 0.32*charred;
            if pixel.kind >= 3 && pixel.kind != 8 {
                c = hull*0.17;
            }
            if pixel.kind == 8 {
                let ribs = pow(abs(sin(p.x*7.4)*cos(p.y*6.6)), 4.0);
                c = vec3f(0.041, 0.032, 0.031) + vec3f(1.0, 0.232, 0.026)*exp(-damage.z*0.225)*(0.07 + charred*0.72 + ribs);
            }
            c += vec3f(0.92, 0.178, 0.017)*exp(-damage.z*0.42)*pow(edge, 0.63)*charred;
        } else {
            c *= 1.0 - 0.91*exp(-r*0.54)*damage.x;
        }
        c += vec3f(1.0, 0.34, 0.073)*heat*exp(-r*0.37)*2.0;
    }
    c = c*burn.w + burn.rgb;
    let depth = d*(0.0069 + 0.0087*exp(-pixel.worldPos.y*0.22));
    let layer = pixel.worldPos.xy*vec2f(0.018, 0.04) + pixel.worldPos.zy*vec2f(0.012, 0.017)
        + seconds()*0.009;
    let vapor = sample_level(storm, layer, 1.0).r;
    let fade = exp(-depth*(0.64 + 0.58*vapor))*(1.0 - smoothstep(66.0, 144.0, pixel.worldPos.y));
    if pixel.kind >= 3 {
        fade = sqrt(fade);
    }
    let fog = fogTint() - vec3f(0.14, 0.13, 0.11)*smoothstep(5.0, 64.0, pixel.worldPos.y)
        + (vapor - 0.5)*0.122;
    if calm() > 0.0 {
        c = mix(c, roadMist(pixel.worldPos, d, c), calm());
    }
    color = vec4f(mix(fog, c, fade), 1.0);
    return color;
}
