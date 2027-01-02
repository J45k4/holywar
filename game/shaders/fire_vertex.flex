struct FireVertex {
    position: vec4f,
    uv: vec2f,
    style: i32,
    glow: vec3f
}

// Screen-aligned splashes, tracers, and light scattered in the rain. The
// endpoints are actual world positions so opaque geometry occludes the effects.
fn blob(output: FireVertex, p: vec3f, radius: f32, rgb: vec3f, shape: i32) -> FireVertex {
    let c = clipPoint(p);
    if c.w < 0.04 || radius <= 0.0 {
        return output;
    }
    c.z -= 0.000036*c.w;
    let shift1 = output.uv*radius*focal()*vec2f(1.0/aspect(), 1.0);
    c.x += shift1.x; c.y += shift1.y;
    output.position = c;
    output.glow = rgb;
    output.style = shape;
    return output;
}

fn streak(output: FireVertex, a: vec3f, b: vec3f, width: f32, rgb: vec3f, shape: i32) -> FireVertex {
    let ca = clipPoint(a);
    let cb = clipPoint(b);
    // Keep the visible part of a near miss as the head crosses the eye.
    if ca.w < 0.07 && cb.w < 0.07 {
        return output;
    }
    if ca.w < 0.07 {
        ca = mix(ca, cb, (0.07 - ca.w)/(cb.w - ca.w));
    }
    if cb.w < 0.07 {
        cb = mix(cb, ca, (0.07 - cb.w)/(ca.w - cb.w));
    }
    let delta = (cb.xy/cb.w - ca.xy/ca.w)*viewport();
    let tangent = delta/max(0.0001, length(delta));
    let side = vec2f(-tangent.y, tangent.x);
    let c = mix(ca, cb, output.uv.x*0.5 + 0.5);
    let shift1 = side*output.uv.y*max(width*focal(), 2.1*c.w/viewport().y)*vec2f(1.0/aspect(), 1.0);
    c.x += shift1.x; c.y += shift1.y;
    c.z -= 0.000008*c.w;
    output.position = c;
    output.glow = rgb;
    output.style = shape;
    return output;
}

fn fleck(output: FireVertex, p: vec3f, t: f32, k: f32, size: f32, rgb: vec3f) -> FireVertex {
    let a = hash(k)*6.283;
    let spread = hash(k*4.0)*0.83;
    let h = hash(k*1.3);
    let speed = vec3f(cos(a)*spread, h + 0.07, sin(a)*spread)*size;
    let start = p + speed*t;
    start.y -= t*t*size*0.85;
    if start.y < -2.4 {
        return output;
    }
    output = streak(output, start, start + vec3f(speed.x, speed.y - t*1.7*size, speed.z)*0.061, size*0.006, rgb*max(0.0, 1.0 - t)*(0.4 + h), 1);
    return output;
}

// Short-lived sparks originate at the precise armor contact.
fn armorStrike(output: FireVertex, unitPose: vec4f, spark: i32, seed: f32) -> FireVertex {
    let t = -1.0 - unitPose.w;
    if t > 0.31 {
        return output;
    }
    let p = unitPose.xyz;
    let metal = vec3f(1.0, 0.61, 0.28);
    if spark == 0 {
        output = blob(output, p, 0.83 + t*2.0, metal*2.7*exp(-23.0*t), 2);
    } else {
        let v = vec3f(hash(seed*6.0), hash(seed*4.0) + 0.24, hash(seed*11.0))
            - 0.5;
        v *= 6.0 + 5.0*hash(seed);
        let start = p + v*t - vec3f(0.0, 4.905*t*t, 0.0);
        if start.y < groundAt(start.xz) {
            return output;
        }
        let tail = start - (v - vec3f(0.0, 9.81*t, 0.0))*0.019;
        output = streak(output, tail, start, 0.008, metal*(0.57 + hash(seed))*exp(-8.0*t), 1);
    }
    return output;
}

fn lineLight(output: FireVertex, i: i32) -> FireVertex {
    if i < 192 {
        let b = 420 + 3*(i/16);
        let at = line[b];
        let normalHit = line[b + 2];
        let t = at.w;
        if t > 0.28 {
            return output;
        }
        let j = i%16;
        let blue = vec3f(0.39, 0.75, 1.0);
        let gold = vec3f(1.0, 0.53, 0.194);
        if j == 0 {
            let radius = select(mix(0.325, 0.52, smoothstep(9.0, 29.0, distance(at.xyz, eye()))), 0.142, normalHit.w >= 2.0);
            output = blob(output, at.xyz, radius, blue*1.64*exp(-t*15.0), 0);
            return output;
        }
        let seed = f32(i)*9.13;
        let noise = vec3f(hash(seed), hash(seed + 7.0), hash(seed + 10.0)) - 0.5;
        let vel = (normalHit.xyz*0.39 + noise)*(2.7 + hash(seed + 41.0)*3.1);
        let p = at.xyz + vel*t - vec3f(0.0, 6.1*t*t, 0.0);
        output = streak(output, p - vel*0.017, p, 0.005, mix(blue, gold, hash(seed + 2.0))*exp(-t*11.0)*1.89, 1);
        return output;
    }
    if i >= 368 {
        if line[4].z <= 0.0 {
            return output;
        }
        let spot = line[select(922, 921, i < 392)];
        let age = spot.w;
        if age > 0.59 {
            return output;
        }
        let seed = f32(i)*17.21;
        let power = select(1.0, 0.63, i < 392);
        let lateral = vec2f(hash(seed), hash(seed + 14.0)) - 0.5;
        let velocity = vec3f(lateral.x, hash(seed + 6.0)*0.53 + 0.21, lateral.y)*4.1*power;
        let at = spot.xyz + velocity*age - vec3f(0.0, age*age*4.9, 0.0);
        if at.y < spot.y - 0.018 {
            return output;
        }
        let tail = at - (velocity - vec3f(0.0, 9.8*age, 0.0))*0.019;
        output = streak(output, tail, at, 0.004*power, vec3f(0.52, 0.69, 0.83)*exp(-age*3.1), 1);
        return output;
    }
    if i >= 352 {
        let hit = line[7];
        let age = hit.w;
        if age > 0.18 {
            return output;
        }
        if i == 352 {
            output = blob(output, hit.xyz, 0.091, vec3f(2.4, 1.36, 0.41)*exp(-age*41.0), 2);
            return output;
        }
        let seed = f32(i)*11.8;
        let dir = vec3f(hash(seed) - 0.56, hash(seed + 1.0) - 0.32, hash(seed + 7.0) - 0.5);
        let v = dir*(3.3 + 3.5*hash(seed + 3.0));
        let p = hit.xyz + v*age - vec3f(0.0, age*age*4.9, 0.0);
        output = streak(output, p, p + v*0.014, 0.0021, vec3f(1.0, 0.49, 0.12)*exp(-age*17.0)*2.21, 1);
        return output;
    }
    // Individual drops spill off the five nearest metal brims.
    let id = (i - 192)/32;
    if fogLift() < 0.18 || line[9 + 2*id].z > 0.0 {
        return output;
    }
    let root = line[8 + 2*id];
    // Reserve half the drops for the last real heel strike. Leave
    // them at the touchdown point as the fighter moves away.
    if i%32 < 16 {
        let at = line[975 + 2*id];
        if at.w < 0.31 {
            output = fleck(output, at.xyz, at.w*2.7, f32(i)*31.41, 0.63, vec3f(0.31, 0.38, 0.45)*fogLift());
        }
        return output;
    }
    let q = f32(i)*7.61;
    let t = fract(seconds()*1.9 + hash(q)*4.3);
    if t > 0.58 {
        return output;
    }
    let shift = vec2f(cos(q), sin(q))*0.29;
    let rig = 890 + 5*id;
    let brim = jointTurn(line[rig], vec3f(shift.x, 0.792, shift.y));
    brim += vec3f(0.0, 0.932, 0.0) + line[rig + 4].xyz;
    let sc = line[9 + 2*id].xy;
    let shift1 = mat2f(sc.y, -sc.x, sc.x, sc.y)*brim.xz;
    brim.x = shift1.x; brim.z = shift1.y;
    let drop = root.xyz + root.w*brim;
    drop += vec3f(-0.044*t, -t*(0.13 + t*1.22), 0.02*t);
    output = streak(output, drop, drop + vec3f(0.002, 0.016 + 0.045*t, 0.0), 0.002, vec3f(0.25, 0.34, 0.43)*(0.65 - t)*fogLift(), 1);
    return output;
}

// A central ray and two fine, winding filaments. Pin both ends to the
// measured emission and contact points, even when viewing from the side.
fn filament(start: vec3f, end: vec3f, f: f32, phase: f32) -> vec3f {
    let a = phase + 21.3*f;
    let width = sin(f*PI())*(0.105 + 0.051*sin(phase + f*14.0));
    let right = normalize(cross(end-start,vec3f(0.0,1.0,0.0)));
    let up = normalize(cross(right,end-start));
    return mix(start,end,f) + width*(right*cos(a) + up*sin(a));
}

fn breakerLight(output: FireVertex, id: i32, j: i32) -> FireVertex {
    let slot = breakerSlot(id);
    let source = traffic[slot];
    if source.w <= 0.0 {return output;}
    let hit = traffic[slot+1];
    let power = traffic[slot+2].x;
    let amber = vec3f(1.0,0.471,0.102);
    let white = vec3f(1.0,0.854,0.542);
    let t = hit.w;
    if j == 0 {return blob(output,source.xyz,0.14+source.w*0.23,white*source.w*3.1,0);}
    if j == 1 {return blob(output,source.xyz,0.58+source.w*0.52,amber*source.w*0.68,2);}
    if power <= 0.0 {return output;}
    if j == 2 {return streak(output,source.xyz,hit.xyz,0.089,white*1.93*power,4);}
    if j == 3 {return streak(output,source.xyz,hit.xyz,0.38,amber*0.54*power,4);}
    if j == 4 {return blob(output,hit.xyz,0.93,white*2.7*power,0);}
    if j == 5 {return blob(output,hit.xyz,3.8,amber*(0.42+0.59*exp(-9.0*t))*power,2);}
    if j < 46 {
        let u = f32((j-6)%20)/20.0;
        let phase = -t*24.0 + select(0.0,PI(),j>=26);
        let a = filament(source.xyz,hit.xyz,u,phase);
        let b = filament(source.xyz,hit.xyz,u+0.05,phase);
        return streak(output,a,b,0.021,amber*power*0.73,4);
    }
    // Hot fragments shed back off the stressed cells into the rain.
    let key = f32(j+82*id);
    let age = fract(t*2.7 + hash(key));
    let angle = hash(key*7.7)*6.283;
    let reach = 0.86 + 1.72*hash(key*8.6);
    let v = reach*vec3f(sin(angle),cos(angle),0.18+0.69*hash(key*1.6));
    let pt = hit.xyz + v*age - vec3f(0.0,age*age*1.22,0.0);
    return streak(output,pt,pt+(v-vec3f(0.0,2.44*age,0.0))*0.082,0.019,
                  amber*power*1.47*(1.0-age),1);
}

fn fireVertex(vertex_index: u32) -> FireVertex {
    let output = FireVertex(vec4f(0.0), vec2f(0.0), 0, vec3f(0.0));
    let k = i32(vertex_index)%6;
    output.uv = vec2f(select(-1.0, 1.0, (k == 1 || k == 2 || k == 4)), select(-1.0, 1.0, (k == 2 || k == 4 || k == 5)));
    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    output.style = 0;
    output.glow = vec3f(0.0);

    let j = (i32(vertex_index)/6);
    let blastStart = 5 + 24*12 + 175*5 + 40 + 66*teamSize() + 12*wreckCount();
    if contactTime() > 0.0 && calm() > 0.0 {
        if j < 448 {
            output = lineLight(output, j);
            return output;
        }
        j -= 448;
    }
    if j >= blastStart {
        // A second fan vents from the roof as the pressure front exits.
        // Keep both seeds stable as the hull inserts its own sparks.
        let index = j - blastStart;
        if index < 14 {
            let slot = 1009 + (index/2)*2;
            let head = u[slot];
            let tail = u[slot + 1].xyz;
            if head.w == 0.0 || head.w == 1.0 {
                return output;
            }
            let age = max(0.0, head.w - 2.0);
            let spark = vec3f(1.0, 0.68, 0.37)*exp(-age*0.082);
            if index%2 == 0 {
                output = streak(output, tail, head.xyz, 0.037, spark*1.56, 1);
            } else {
                output = blob(output, head.xyz, 0.34, spark*1.3, 0);
            }
            return output;
        }
        index -= 14;
        let contacts = i32(hulls[727].y)*24;
        if index < contacts {
            let site = hulls[735 + index/24];
            // Keep each pattern tied to its source as older events expire.
            let key = f32(index%24) + dot(site.xz, vec2f(1.37, 2.1));
            if site.w < 0.0 {
                output = armorStrike(output, site, index%24, key);
            } else {
                output = fleck(output, site.xyz, site.w*2.35, key, 1.33 + hash(key)*0.76, vec3f(0.39, 0.349, 0.32));
            }
            return output;
        }
        index -= contacts;
        let upper = index >= 156;
        let seed = f32(index) + 0.364;
        let t = (select(blastTime(), timeSinceRupture(u[8].y), upper)) - hash(seed*4.77)*(select(0.115, 0.24, upper));
        if t <= 0.0 {
            return output;
        }
        let angle = hash(seed)*6.283;
        let radius = 3.0 + hash(seed*0.341)*(select(14.0, 30.0, upper));
        let speed = select(24.0 + 61.0*hash(seed*4.03), 38.0 + 69.0*hash(seed*4.03), upper);
        let side = vec2f(cos(angle), sin(angle))*radius;
        if !upper {
            side -= (chargePos().xz - spire().xz)*3.0;
        }
        let velocity = vec3f(side.x, speed, side.y);
        let drag = select(1.52, 0.96, upper);
        let travel = (1.0 - exp(-t*drag))/drag;
        let start = select(chargePos(), spire() + vec3f(0.0, u[8].y, 0.0), upper);
        let p = start + velocity*travel - vec3f(0.0, 9.81/drag*(t - travel), 0.0);
        velocity = velocity*exp(-t*drag) - vec3f(0.0, 9.81*travel, 0.0);
        let spark = mix(vec3f(1.0, 0.15, 0.036), vec3f(1.0, 0.74, 0.34), hash(seed*2.7));
        let energy = select(2.1*exp(-t*2.76), 3.5*exp(-t*1.94), upper);
        output = streak(output, p - velocity*(select(0.022, 0.037, upper)), p, 0.015 + 0.027*hash(seed*3.1), spark*energy, 1);
        return output;
    }
    if j == 0 {
        if u[7].w <= 0.0 {
            return output;
        }
        output = blob(output, u[7].xyz + vec3f(0.0, 0.0, 0.13), 1.5, vec3f(1.0, 0.147, 0.06)*(0.77 + 0.21*cos(seconds()*4.0)), 0);
        return output;
    }
    if j < 5 {
        if fuseSeconds() > 0.0 {
            let blink = exp(-fract(-fuseSeconds()*(select(1.0, 4.0, fuseSeconds() < 1.6)))*5.0);
            if j == 1 {
                output = blob(output, chargePos() + vec3f(0.0, 0.22, 0.0), 0.42, hot()*(blink + 0.23), 0);
            }
            if j == 2 {
                output = blob(output, chargePos() + vec3f(0.0, 0.45, 0.0), 0.99, hot()*0.17*blink, 2);
            }
        } else if blasting() && blastTime() < 1.6 {
            let t = blastTime();
            let bottom = chargePos() + vec3f(0.0, 0.28, 0.0);
            let top = spire();
            let front = mix(chargePos(), top, sat(t/u[369].x));
            front.y = plumeTop();
            let bright = vec3f(1.0, 0.72, 0.38);
            if j == 1 {
                output = blob(output, bottom, 9.0 + t*18.0, bright*4.3*exp(-t*5.7), 2);
            }
            if j == 2 {
                let roof = u[8].x + u[8].y;
                // The gas column rises from the case at 132 m/s.
                let breakout = t - (roof - chargePos().y - 1.0)/132.0;
                let vent = smoothstep(roof, roof + 24.0, plumeTop())*(1.0 - smoothstep(0.22, 0.74, breakout));
                front.y -= 10.0*vent;
                output = blob(output, front, 7.0 + min(10.0, t*45.0) + 3.8*u[8].z*vent, bright*3.6*exp(-t*4.0) + hot()*0.88*vent, 2);
            }
            if j == 3 && collapsed() {
                output = blob(output, top, 18.0 + t*12.0, hot()*2.14*exp(-ruptureTime()*4.2), 2);
            }
            if j == 4 {
                output = blob(output, mix(bottom, front, 0.4), 17.0 + t*14.0, hot()*1.52*exp(-t*3.45), 2);
            }
        }
        return output;
    }
    j -= 5;
    if j < 24*12 {
        if !collapsed() {
            return output;
        }
        let index = j/12;
        let age = u[972 + index].w;
        let p = u[972 + index].xyz;
        let power = impactPower(index);
        if power < 0.01 || age > 0.88 {
            return output;
        }
        let key = f32(j) + 115.0;
        if j%12 == 0 {
            output = blob(output, p + vec3f(0.0, 0.55, 0.0), 3.8*power, hot()*power*0.58*exp(-age*9.0), 2);
        } else {
            output = fleck(output, p, age*(1.15 + hash(key*0.67)), key, (5.0 + hash(key*3.0)*4.0)*power, hot()*1.28);
        }
        return output;
    }
    j -= 24*12;
    if j < 5*175 {
        let i = j/175;
        let part = j - i*175;
        let a = u[25 + i].xyz;
        let id = f32(i);
        let heat = gunFlash(i);
        let landed = u[33 + i].w;
        let crater = u[33 + i].xyz;
        let flash = exp(-landed*7.35);
        let seed = f32(j);
        let ember = vec3f(1.0, 0.193, 0.067);
        let whiteHot = vec3f(1.0, 0.585, 0.33);
        if part == 0 {
            output = blob(output, a, 7.3, heat*vec3f(0.39, 0.119, 0.040), 2);
        } else if part == 1 {
            output = blob(output, a, 2.1, heat*(whiteHot*1.34 + 0.1), 0);
        } else if part == 2 {
            output = blob(output, a, 0.64, heat*(whiteHot + 0.4)*2.1, 0);
        } else if part == 3 {
            output = blob(output, crater + vec3f(0.0, 0.24, 0.0), 3.8, hot()*flash*0.66, 2);
        } else if part == 4 {
            output = blob(output, crater + vec3f(0.0, 0.14, 0.0), 1.43, whiteHot*flash*0.93, 0);
        } else if part < 77 {
            // One core, its halo and its point of light belong to the same
            // swept body. A negative status ends on this frame's contact.
            let slot = 40 + i*48 + ((part - 5)/3)*2;
            let head = u[slot];
            if head.w == 0.0 {
                return output;
            }
            let tail = u[slot + 1];
            let delta = head.xyz - tail.xyz;
            if dot(delta, delta) < 1e-8 {
                return output;
            }
            // Resolve fractional battle ticks without moving a tracer
            // beyond the last collision-tested point or its impact.
            if head.w > 0.0 {
                let lag = (1.0 - battleFraction())*sat(fieldLoad()*2.0 + innerSide());
                let shift1 = delta*lag;
                head.x -= shift1.x; head.y -= shift1.y; head.z -= shift1.z;
                let shift2 = delta*lag*step(1.95, seconds()*60.0 - tail.w);
                tail.x -= shift2.x; tail.y -= shift2.y; tail.z -= shift2.z;
            }
            let energy = mix(0.81, 1.18, hash(tail.w*3.1 + id));
            let scale = clamp(length(delta)*0.5, 0.57, 1.21);
            let layer = (part - 5)%3;
            if layer == 0 {
                output = streak(output, tail.xyz, head.xyz, 0.66*scale, vec3f(1.0, 0.089, 0.024)*0.19*energy, 3);
            }
            if layer == 1 {
                output = streak(output, tail.xyz, head.xyz, 0.076*scale, vec3f(1.0, 0.252, 0.145)*energy, 1);
            }
            if layer == 2 {
                // A round coming straight at the camera projects to a dot.
                let front = pow(sat(dot(normalize(delta), normalize(eye() - head.xyz))), 14.0);
                output = blob(output, head.xyz, (0.19 + 0.73*front)*scale, vec3f(1.0, 0.312, 0.15)*energy*(0.89 + front), 0);
            }
        } else if part < 157 {
            // Keep the older impacts alive as the barrage walks across the mud.
            let hit = u[280 + i*16 + (part - 77)/5];
            if hit.w > 0.52 {
                return output;
            }
            output = fleck(output, hit.xyz, hit.w*1.94 + hash(seed)*0.14, seed, 5.1, vec3f(1.0, 0.386, 0.154)*exp(-hit.w*3.9));
        } else {
            if heat < 0.01 {
                return output;
            }
            output = fleck(output, a, fract(seconds()*5.7 + hash(seed)), seed, 2.35, hot()*heat);
        }
        return output;
    }
    j -= 5*175;
    if j < 40 {
        let t = u[30].w;
        if t < 0.36 && u[9].w > 0.0 && u[9].w < 5.0 {
            let p = u[30].xyz;
            if u[9].w == 2.0 {
                if j == 0 {
                    output = blob(output, p, 0.84 + t*4.0, vec3f(0.40, 0.82, 1.0)*1.6*exp(-18.0*t), 0);
                } else {
                    output = fleck(output, p, t*(2.1 + hash(f32(j))), f32(j), 1.95, vec3f(0.32, 0.68, 1.0));
                }
                return output;
            }
            if j == 0 {
                output = blob(output, p, 1.0 + t*6.0, vec3f(1.0, 0.66, 0.35)*1.6*exp(-12.0*t), 0);
            } else {
                output = fleck(output, p, t*(1.9 + hash(f32(j))), f32(j), 1.81, vec3f(1.0, 0.72, 0.38));
            }
        }
        return output;
    }
    j -= 40;
    if j >= teamSize()*66 {
        if !collapsed() {
            return output;
        }
        let index = (j - teamSize()*66)/12;
        if index >= wreckCount() {
            return output;
        }
        let body = u[732 + index*3];
        let origin = u[734 + index*3].xyz + spire();
        let t = timeSinceRupture(origin.y - u[8].x);
        if t < 0.0 {
            return output;
        }
        let key = f32(j);
        if (j - teamSize()*66)%12 == 0 {
            let front = body.xyz + normalize(eye() - body.xyz)*body.w*0.55;
            let pulse = exp(-t*6.5);
            output = blob(output, front, (1.0 + body.w)*1.76, hot()*(0.32 + hash(key))*(0.32*pulse + 0.19*exp(-1.6*t)), 2);
            return output;
        }
        if t > 2.8 {
            return output;
        }
        let dir = vec3f(hash(key*7.7), hash(key*4.1), hash(key*13.0)) - 0.5;
        let v = normalize(vec3f(origin.x - spire().x, 0.8, origin.z - spire().z))*3.6
            + dir*(14.0 + hash(key)*31.0);
        v.y += 10.0 + hash(key*0.67)*15.0;
        let p = origin + v*t - vec3f(0.0, 4.905*t*t, 0.0);
        if p.y < groundAt(p.xz) {
            return output;
        }
        let prev = p - (v - vec3f(0.0, 9.81*t, 0.0))*0.024;
        output = streak(output, prev, p, 0.016 + 0.017*hash(key), hot()*exp(-t*(0.9 + hash(key)))*2.0, 1);
        return output;
    }
    if j < teamSize()*66 {
        let id = j/66;
        let unitPose = soldier(id);
        let seed = f32(j + 861);
        if unitPose.w < 0.0 {
            let spark = j%66;
            if spark >= 31 {
                let landing = u[720 + id];
                if landing.w < 0.38 {
                    output = fleck(output, landing.xyz, landing.w*2.35, seed, 1.35 + hash(seed)*0.83, vec3f(0.39, 0.349, 0.32));
                }
                return output;
            }
            output = armorStrike(output, unitPose, spark, seed);
            return output;
        }
        // Braced carriers use their boot-spray quads for the projector.
        // When hit they follow the same breakup path as every other suit.
        if id == 6 || id == 7 {
            return breakerLight(output,id-6,j%66);
        }
        if id >= 8 {
            return output;
        }
        // Braced launcher crews keep their boots planted.
        let stepAt = u[720 + id];
        if stepAt.w > 0.32 || j%66 >= 28 {
            return output;
        }
        let speed = select(1.04, 0.79, calm() > 0.5);
        output = fleck(output, stepAt.xyz, stepAt.w*2.74, seed, speed, vec3f(0.31, 0.33, 0.36)*(0.72 + 0.44*hash(seed)));
    }
    return output;
}
