// Anisotropic wear and individual water beads modify the surface response.
fn equipment(pixel: MeshVertex, n: vec3f, v: vec3f, grad: SurfaceGrad) -> vec3f {
    let surface = pixel.localPos;
    let uv = vec2f(surface.z + surface.y*0.68, surface.x + surface.y*0.61);
    let dx = grad.dx.zx + grad.dx.yy*vec2f(0.68,0.61);
    let dy = grad.dy.zx + grad.dy.yy*vec2f(0.68,0.61);
    let scale = vec2f(0.48,1.42);
    let grain = sample_grad(storm,uv*scale,dx*scale,dy*scale);
    scale = vec2f(0.29,0.41);
    let weather = sample_grad(mud,uv*scale,dx*scale,dy*scale);
    let cloth = select(0.0, 1.0, pixel.kind == 2);
    let sheen = smoothstep(0.525, 0.693, grain.g);
    let drops = uv*217.0;
    let baseCell = floor(drops);
    let center = vec2f(hash2(baseCell), hash2(baseCell + 114.35))*0.56 + 0.22;
    let q = fract(drops) - center;
    let size = 0.078 + 0.186*hash2(baseCell - 23.0);
    let bead = (1.0 - smoothstep(size*0.57, size, length(q)))*step(0.78, hash2(baseCell - 11.0));
    let rough = mix(0.11, 0.35, cloth);
    let wetN = normalize(n + (vec3f(weather.rg, grain.b) - 0.5)*rough + vec3f(q.x, -q.y, -q.y)*bead*3.0);
    let r = reflect(-v, wetN);
    let rim = 1.0 - sat(dot(v, wetN));
    let patina = smoothstep(0.76, 0.84, weather.a)*(1.0 - cloth);
    let dye = pixel.pigment*(0.68 + 0.54*grain.r + 0.2*grain.b) + vec3f(0.18, 0.15, 0.113)*patina;
    let finish = mix(0.49 - 0.22*sheen, 0.73, cloth) - 0.08*bead;
    let c = engine_display(engine_mapped_radiance(pixel.worldPos,n,wetN,dye*0.89,finish,
                           0.54*(1.0 - cloth),0.09 + 0.56*bead,0.91,0.0));
    if drawData.variant.x==5 && pixel.kind==4 {return pixel.pigment;}
    if drawData.variant.x == 2 {
        c *= 0.77 + 0.30*smoothstep(-0.046, 0.06, surface.y);
        c += fieldRed()*immersion()*(0.061 + 0.33*rim + 0.17*bead + 0.19*pow(abs(r.x), 5.0));
        if pixel.kind == 4 {
            c = mix(vec3f(0.15, 0.55, 0.49), vec3f(0.86, 0.153, 0.045), fieldLoad())*(1.0 - 0.94*interference());
        }
        c += fieldRed()*pulseWave()*(0.018 + 0.12*rim);
    }
    return c;
}

fn enamel(pixel: MeshVertex, n: vec3f, p: vec3f) -> vec3f {
    let a = atan2(pixel.localPos.z, pixel.localPos.x);
    let uv = vec2f(a*0.94, (select(p.y, pixel.localPos.y, collapsed()))*0.16);
    let brushed = sample(storm, uv*vec2f(1.63, 0.37));
    let weather = sample(storm, uv*0.19);
    let wetN = normalize(n + vec3f(brushed.bg - 0.5, 0.0)*0.086);
    let face = sat(dot(n, sun())*0.54 + 0.5);
    let paint = select(pixel.pigment, vec3f(0.30, 0.326, 0.371), drawData.variant.x == 4);
    let enamelDye = paint*(0.72 + 0.21*weather.g + 0.135*brushed.b);
    let base = engine_display(engine_radiance(p,wetN,enamelDye,0.37 + 0.21*brushed.r,0.74,0.21,0.88));
    // Fine vertical, staggered panel joins on the six larger revolved skins.
    let cell = vec2f(a*(10.0/PI()), pixel.localPos.y*0.391);
    cell.x += floor(cell.y)*0.5;
    let seam = abs(fract(cell.x) - 0.5)/max(fwidth(cell.x), 0.0001);
    if pixel.group == 0 {
        base *= 1.0 - 0.112*exp(-seam*1.35);
        base += 0.01*(hash2(floor(cell)) - 0.5);
    }
    if pixel.group == 16 && u[7].w > 0.0 && pixel.pigment.r > 0.72 {
        base = vec3f(1.0, 0.34, 0.22)*(0.74 + 0.26*sin(seconds()*2.7));
    }
    if pixel.group == 17 && u[7].w > 0.0 {
        base = vec3f(0.975, 0.53, 0.18);
    }
    if (pixel.group >= 1 && pixel.group <= 5) || (pixel.group >= 11 && pixel.group <= 15) {
        let i = select(pixel.group - 1, pixel.group - 11, pixel.group > 10);
        let powered = u[10 + i].w;
        base *= 0.32 + powered*0.68;
        if pixel.pigment.r > 0.9 && powered > 0.0 {
            base += hot()*(0.7 + gunFlash(i));
        }
    }
    if !collapsed() {
        for i in 0..5 {
            base *= 1.0 - 0.30*exp(-sq(distance(u[10 + i].xyz, p))*0.62);
        }
    }
    if collapsed() {
        let travel = timeSinceRupture(pixel.localPos.y);
        let t = max(0.0, travel);
        let heat = exp(-t*4.0);
        // The two sides of a tear share the same coordinates in the
        // original solid. Its burnt ribs and conduits travel with the cut.
        let endFace = pixel.group > 20;
        let faceUV = pixel.localPos.xz + pixel.localPos.y*vec2f(0.31, 0.67);
        let scorch = select(uv*vec2f(0.48, 1.3), faceUV*0.22, endFace);
        let dx = dpdx(scorch);
        let dy = dpdy(scorch);
        let q = pixel.localPos;
        let grain = vec2f(q.x*0.74 + q.z*0.56, q.y + q.z*0.43);
        let gx = dpdx(grain);
        let gy = dpdy(grain);
        if travel < 0.0 {return base;}
        let slag = sample_grad(storm, scorch*0.72, dx*0.72, dy*0.72);
        let torn = slag.r*0.76 + sample_grad(mud, scorch*1.6, dx*1.6, dy*1.6).a*0.24;
        base *= 0.52 + 0.63*torn;
        base += hot()*heat*(0.10 + 0.59*smoothstep(0.45, 0.7, torn));
        base += hot()*0.42*smoothstep(0.60, 0.74, torn)*exp(-t*0.63);
        if endFace {
            let rad = length(pixel.localPos.xz);
            let ring = abs(fract(rad*2.1 + 0.05) - 0.5);
            let ribs = pow(abs(cos(a*12.0)), 23.0);
            let vent = exp(-abs(rad - 2.7)*9.0) + exp(-abs(rad - 1.42)*12.0);
            let spacing = abs(fract(pixel.localPos.y*1.41) - 0.5);
            let plate = smoothstep(0.012, 0.065, spacing);
            let steel = vec3f(0.139, 0.15, 0.167)*(0.44 + 0.5*slag.g + 0.61*ribs)*(0.55 + face*0.6);
            steel *= 1.0 - 0.54*smoothstep(0.33, 0.46, ring);
            let live = exp(-t*0.41)*(0.55 + 0.55*slag.b);
            let spill = (0.6 + 1.6*torn)*exp(-rad*rad*1.21);
            let fissure = smoothstep(0.548, 0.664, torn);
            let core = 1.15*vent*(0.11 + 0.8*plate)*smoothstep(0.31, 0.6, slag.g) + 1.44*spill
                + fissure*0.98
                + 0.65*(1.0 - plate);
            base = steel*(0.42 + 0.58*plate) + hot()*(live*core + heat*(0.32 + 1.61*torn));
            base += vec3f(0.9, 0.22, 0.022)*exp(-t*0.13)*pow(1.0 - plate, 3.0)*fissure;
        }
        if drawData.variant.x == 4 {
            let edge = min(pixel.pigment.x, min(pixel.pigment.y, pixel.pigment.z))*10.2;
            let dents = sample_grad(mud, grain*0.62, gx*0.62, gy*0.62);
            let bands = vec2f(4.0, 1.4);
            let rough = sample_grad(storm, grain*bands, gx*bands, gy*bands);
            let pitting = rough.b*0.48 + dents.a*0.52;
            let lip = edge + (0.49 - pitting)*0.18;
            let heatLine = exp(-max(0.0, lip)*15.0);
            let slagBand = 1.0 - smoothstep(0.06, 0.32, lip);
            let flecks = smoothstep(0.4, 0.68, dents.g*0.39 + rough.b*0.61);
            base *= 0.58 + 0.57*dents.g + 0.32*rough.g;
            base *= 1.0 - slagBand*0.68;
            base += vec3f(0.39, 0.405, 0.42)*rough.g*exp(-abs(lip - 0.096)*48.0)*(0.25 + face);
            base += vec3f(1.0, 0.218, 0.041)*heatLine*(0.31 + 2.7*flecks)*exp(-t*0.22);
            base += hot()*slagBand*flecks*(0.29 + heat*0.86);
            base += vec3f(0.59, 0.195, 0.074)*exp(-t*0.47)*max(0.0, -n.y)*(0.24 + torn);
        }
    }
    return base;
}

fn meshFragment(pixel: MeshVertex) -> vec4f {
    let grad = surfaceGrad(pixel.localPos);
    let color = vec4f(0.0);
    if drawData.variant.x<12 && pixel.coverage < 1.0 && pixel.coverage <= fract(52.982*fract(dot(pixelXY(pixel.position), vec2f(0.06711, 0.00584)))) {
        discard;
    }
    let n = normalize(pixel.surfaceNormal);
    let v = normalize(eye() - pixel.worldPos);
    let d = distance(eye(), pixel.worldPos);
    if drawData.variant.x == 2 {
        if pixel.kind == 13 {
            color = vec4f(fieldSuit(pixel.kind,pixel.pigment,pixel.localPos,0,n,pixel.worldPos,d,grad),1.0);
        } else {
            color = vec4f(equipment(pixel,n,v,grad),1.0);
        }
        return color;
    }
    if drawData.variant.x == 3 {
        let shell = equipment(pixel,n,v,grad)*1.12;
        let pulse = exp(-fract(-fuseSeconds()*(select(1.0, 4.0, fuseSeconds() < 1.6)))*5.0);
        if pixel.kind == 4 {
            let lit = select(step(f32(pixel.group), planting()*7.0), step(f32(pixel.group), ceil(fuseSeconds())), fuseSeconds() > 0.0);
            shell = mix(vec3f(0.073, 0.081, 0.099), hot()*(1.4 + pulse), lit);
        }
        color = vec4f(mist(pixel.worldPos, d, shell), 1.0);
        return color;
    }
    let base = vec3f(0.0);
    if !suitMesh() {
        base = enamel(pixel, n, pixel.worldPos);
    }
    if drawData.variant.x == 0 && !collapsed() {
        for i in 0..24 {
            if i >= flightTotal() {break;}
            let hit = traffic[flightSlot(i) + 2];
            if hit.w > 0.61 {
                continue;
            }
            let delta = hit.xyz - pixel.worldPos;
            let spill = exp(-hit.w*7.0)/(1.0 + 0.054*dot(delta, delta));
            base += vec3f(0.118, 0.486, 1.0)*spill*(0.13 + 0.81*sat(dot(n, normalize(delta))));
        }
    }
    if suitMesh() {
        if d < 0.58 {
            discard;
        }
        if pixel.kind==17 {n=fibreNormal(n,pixel.pigment,v,pixel.localPos,grad);}
        if pixel.kind >= 12 {
            base = fieldSuit(pixel.kind,pixel.pigment,pixel.localPos,pixel.kit,n,pixel.worldPos,d,grad);
        } else {
            base = equipment(pixel,n,v,grad);
        }
        for i in 0..24 {
            if i >= flightTotal() {break;}
            let slot = flightSlot(i);
            let t = traffic[slot + 1].w;
            if t > 0.23 || traffic[slot + 36].w < 8.0 {
                continue;
            }
            let rear = traffic[slot + 36].xyz - 1.56*normalize(traffic[slot + 37].xyz);
            let delta = rear - pixel.worldPos;
            let amount = exp(-t*24.0)/(0.46 + dot(delta, delta));
            base += vec3f(0.98, 0.438, 0.17)*amount*(0.18 + sat(dot(n, normalize(delta))));
        }
        base *= 0.83 + 0.17*smoothstep(0.04, 0.69, pixel.worldPos.y);
    }
    color = vec4f(mist(pixel.worldPos, d, base), fibreAlpha(pixel.localPos,pixel.coverage));
    return color;
}
