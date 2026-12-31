fn cloudscape(ray: vec3f) -> vec3f {
    // Layer low banks over a slower, darker cloud ceiling. Project on a tilted
    // dome, so turning a full circle has no texture seam at the horizon.
    let p = ray.xz/(0.41 + abs(ray.y)*0.86);
    p += ray.xy*vec2f(0.043, 0.061) + eye().xz*0.001;
    let wind = vec2f(seconds()*0.0064, seconds()*0.0016);
    let uv = vec2f(0.335, 0.665)*p + vec2f(0.3, 0.4);
    let scroll = sample(storm, uv*0.5 + wind).rg - 0.5;
    let soft = sample(storm, uv + wind + scroll*0.062).r;
    let curl = sample(storm, uv*1.9 + wind*2.0 + scroll*0.095).r;
    let wisps = sample(storm, vec2f(0.47, 1.5)*uv + wind*1.5).g;
    let turbulence = sample(storm, uv*vec2f(1.7, 3.8) + wind*1.7).r;
    let clouds = soft*0.46 + curl*0.20 + wisps*0.27 + turbulence*0.07;
    let high = smoothstep(0.03, 0.93, ray.y);
    let grey = mix(vec3f(0.335, 0.347, 0.382), vec3f(0.128, 0.152, 0.192), high);
    grey += vec3f(0.41, 0.389, 0.362)*(clouds - 0.44);
    grey += vec3f(0.098, 0.076, 0.064)*pow(sat(dot(ray, sun())), 6.0);
    let bank = exp(-max(0.0, ray.y)*(4.6 + 2.7*(wisps - 0.5)));
    let low = fogTint() + (soft - 0.5)*0.153 + (turbulence - 0.5)*0.052;
    let sky = mix(grey, low, bank);
    if blasting() && blastTime() < 2.0 {
        // The vent lights the cloud bank above the old roof line.
        let vent = smoothstep(u[8].x + u[8].y, u[8].x + u[8].y + 22.0, plumeTop());
        let head = vec3f(spire().x, plumeTop() - 10.0, spire().z) - eye();
        let angle = max(0.0, 1.0 - dot(ray, normalize(head)));
        let scatter = vent*exp(-angle*18.0)*(1.0 - smoothstep(0.85, 1.88, blastTime()));
        sky += vec3f(0.39, 0.119, 0.039)*scatter*(0.14 + clouds*0.65 + turbulence*0.42);
    }
    if calm() > 0.0 {
        sky = mix(sky, rainBank(ray), calm());
    }
    return sky;
}

fn stormFragment(pixel: ScreenVertex) -> DepthPixel {
    let color = vec4f(0.0);
    let depth = 1.0;
    depth = 1.0;
    color = vec4f(cloudscape(worldRay(pixel.screen)), 1.0);
    return DepthPixel(color, depth);
}
