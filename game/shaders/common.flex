struct DrawData { variant: vec4i, transform: mat4f }
struct Outfit { visible: bool, mat: i32, point: vec3f }
struct JointPose { p: vec3f, n: vec3f }
struct DepthPixel { color: vec4f, depth: f32 }
uniform drawData: DrawData binding(8);
texture storm binding(0);
texture mud binding(1);
texture passColor binding(2);
texture font binding(3);
texture heights binding(4);
texture tremors binding(5);
texture portraits binding(6);
texture hills binding(7);

fn pixelXY(at: vec4f) -> vec2f {
    if origin_top_left() {return vec2f(at.x, viewport().y - at.y);}
    return at.xy;
}

// Y up, metres. All shaders operate on the same simulated instant.
//  0..3 camera + time, aspect, focal, aim
//  4..6 gait / reload, damageState, age & damage flash / resolution, hp & HUD
//  7..9 sensor, hull profile, sweeping gun, dodges, shield blocks and hit damageState
// 10..29 swivel + feed status, initial aim, target + burst, tip + time since firing
// 30..32 rifle hit, view kick + pressure, HUD size + plant progress + shake
// 33..39 latest impacts per cannon, pressure origin + age, charge + fuse seconds
// 40..279 simulated tracer head + status, previous head + launch tick
// 280..359 last sixteen soil impacts for each cannon
// 360 fracture counts and peak, 361..366 strengths of 24 hull impacts
// 367 peak displacement in mm, head pitch and roll in millidegrees, dents
// 368 active mud plumes, total hard hits, displacement at feet, head offset
// 369 air transit (s), blast front Y (m), speed inside the hull (m/s), lifted bodies
// 370 plume tip Y, charge crater radius, live crater floor Y (m), overhead view
// 371 aboard, hatch fraction, run to the field, altitude in metres
// 372..383 squad XZ, ground Y, phase, or hit XYZ and -(1 + seconds since hit)
// 384..719 fourteen rigid poses per unit, each centre + radius and quaternion
// 720..731 last hard contact with the mud per suit and time since landing
// 732..971 up to 80 rigid hull and gun poses: centre + radius, quaternion,
//           local mass centre + clearance. 972..995 impact sites and ages.
// In transit 732..955 are eight standing suits, 956..963 are their roots,
// 964 cabin time, flight time, thrust, launch light. 965 impact, side, age, hit Z.
// 966 current and preceding deck height in the descent view.
// Before collapse 967 counts additional closing ports in 972..995.
// 996 moving hull origin + distance from player to the curtain centre,
// 997..1000 rifle strikes, 1001 player feet + half-width of the resisting layer.
// 1002 battle time, immersion, inner side and pulse. 1003 receiver loss,
// breath hold, battle sub-tick and count of outgoing crossings.
// 1004..1008 firing ports and ages, 1009..1022 seven rifle ricochet sweeps.
uniform u: array<vec4f, 1023> binding(0);
// 672 pose vectors, six close grooms of 52 guides, six shape rows,
// six brow/fullness rows, guide base, saturation and role per actor,
// and the four control points of each actor's long braid or scarf.
uniform rear: array<vec4f, 1020> binding(5);
fn soldierShape(id: i32) -> vec4f {return rear[984+id];}
fn soldierBrow(id: i32) -> f32 {return rear[990+id].x;}
fn fibreDetail(joint: f32, copy: u32) -> vec4f {
    if drawData.variant.x<12 {return vec4f(0.0);}
    let code=i32(joint+0.5);
    let d=distance(eye(),drawData.transform[3].xyz);
    // Fade down to zero before the CPU retires this copy from the draw.
    let limit=2.8-0.32*f32(copy);
    let radius=1.0-smoothstep(limit-0.32,limit,d);
    return vec4f(f32(code&127)*0.125,f32(code>>7),f32(copy)+1.0,radius);
}
// A tapered hair can be much thinner than a pixel. Expand its centreline
// across the sightline and pass the physical radius in pixels to the
// fragment shader. The extra margin is the support of the coverage filter.
fn fibreEdge(p: vec3f, axis: vec3f, edge: f32, radius: f32) -> vec4f {
    let ray=p-eye();
    let pixelSize=2.0*dot(ray,forwardDir())/(viewport().y*focal());
    return groom_edge(p,axis,ray,edge,radius*0.001,pixelSize);
}
fn fibreAlpha(uv: vec3f, radius: f32) -> f32 {
    if drawData.variant.x<12 {return 1.0;}
    return groom_coverage(uv.x,radius);
}
fn movingLock(slot: i32, kit: i32, p: vec3f, n: vec3f, tag: vec3f, detail: vec4f) -> LockPose {
    let guide=vec4f(0.0);
    let groomState=rear[996+slot];
    if tag.r>0.25 && groomState.x>0.0 {
        let index=i32(tag.x*255.0+0.5)&63;
        guide=rear[i32(groomState.x)+index];
    }
    let pose=poseLock(p*1000.0,n,tag,guide,1.0,rear[990+(kit&7)].z,groomState.y,detail,!aboard(),kit&7);
    // Length carries wetness. The lighting pass normalises the direction.
    pose.along*=0.5+0.5*groomState.y;
    return pose;
}

// 0 weather and contact clocks, 1 road basis, 2 hills and blade bounce,
// 3 first-person knife, 4 counter and breach, 5 counts, 6 weapon sling, 7 parry at XYZ and age.
// 8..327 position, scale, facing, fall and world ID for up to 160 nearby fighters.
// 328..344 company layout. 345..356 illuminated roots.
// 357..371 front standards for the wet ground reflections.
// 396..419 escort feet and knife poses.
// 420..455 world impacts. 456..467 attached ripples.
// 468..516 packed near/far draw lists. 517..876 articulated shields.
// 877..888 one record per illuminated wearer. 889 blade contact and limb.
// 890..914 front rank waist, forearms, sword and stance.
// 915..917 knee and hip transforms, 918..920 free sword, 921..922 ripples.
// 923..952 left and right thigh, shin and boot for each front fighter.
// 953..974 soles for five fighters and six allies. 975..996 last two
// touchdown positions and ages for each, in the same character order.
uniform line: array<vec4f, 997> binding(6);

fn knifeContact() -> vec4f {return line[889];}
fn bladeFeed() -> f32 {
    let pressure = line[3].y;
    return 0.34*pressure + 0.14*smoothstep(0.86, 1.0, pressure);
}

fn pressureLight() -> vec3f {
    return mix(vec3f(0.18, 0.72, 1.0), vec3f(1.0, 0.165, 0.046), smoothstep(0.0, 0.28, line[3].y));
}

fn calm() -> f32 {return line[0].x;}
fn fogLift() -> f32 {return line[0].y;}
fn contactTime() -> f32 {return line[0].z;}
fn fieldContact() -> vec4f {return u[1001];}
fn spire() -> vec3f {return u[996].xyz;}
// Each active landing has a position and age, then skid XZ, radius, depth.
uniform landings: array<vec4f, 192> binding(1);

// 0 counts, 1..14 deck origins + thrust and rotations, 15 total launches + infantry launches.
// 16 onward: 24 flights with tip + damageState, velocity + age, field contact +
// age, normal + soil age, up to 32 samples, original tip + source id
// launch velocity + roll, damaged nozzle axis + throttle. Slots 0..5 are ships, 8..11 are shoulder launchers.
// 952..957 two breakers: tip + charge, contact + elapsed,
// power + strain + time since contact + load at the player's suit.
uniform traffic: array<vec4f, 958> binding(2);
fn breakerSlot(id: i32) -> i32 {return 952 + 3*id;}
fn suitMesh() -> bool {return drawData.variant.x%12 == 1 || drawData.variant.x == 5;}

// Damage totals, 11 mass centres, then per transport a contact and
// damage damageState, 11 rigid poses with velocity, two 24-sample plumes and shadow bounds.
// 600..606 hatch, occupant count, time on ground and camera inside. 607 player deck + totals.
// 608..663 suit roots + phase. 664..719 and 720..726 sorted instance
// indices for the soldiers and the ships. 727 nearest solid cabin.
// 728..734 bounds of each squad on the ground, for local shadows.
// 735..790 active boot, impact and landing sites, at most one per suit.
// 791..909 per ship, count and up to eight paths (entry/age, axis/part).
// 910..965 active smoke sources (ship and shot) in render order.
// 966..1021 floor crossing and age, or a negative age until contact.
uniform hulls: array<vec4f, 1022> binding(3);

fn boreBase(i: i32) -> i32 {
    return 791 + 17*i;
}

fn boreCount(i: i32) -> i32 {
    return i32(hulls[boreBase(i)].x);
}

fn hullSlot(i: i32) -> i32 {
    return 12 + 84*i;
}

fn jointSlot(i: i32, joint: i32) -> i32 {
    return hullSlot(i) + 2 + 3*joint;
}

fn lostShip(i: i32) -> bool {
    return hulls[hullSlot(i) + 1].x >= 1.0;
}

fn jointTurn(q: vec4f, p: vec3f) -> vec3f {
    return p + 2.0*cross(q.xyz, cross(q.xyz, p) + q.w*p);
}

fn shipTotal() -> i32 {
    return i32(traffic[0].x);
}

fn flightTotal() -> i32 {
    return i32(traffic[0].y);
}

fn flightSlot(i: i32) -> i32 {
    return 16 + i*39;
}

fn shipTurn(i: i32, p: vec3f) -> vec3f {
    let q = traffic[i*2 + 2];
    return jointTurn(q, p);
}

fn shipPoint(i: i32, p: vec3f) -> vec3f {
    return traffic[i*2 + 1].xyz + shipTurn(i, p);
}

fn shipVector(i: i32, v: vec3f) -> vec3f {
    let q = traffic[i*2 + 2];
    let shift1 = -q.xyz;
    q.x = shift1.x; q.y = shift1.y; q.z = shift1.z;
    return jointTurn(q, v);
}

fn deckPoint(i: i32, p: vec3f) -> vec3f {
    return shipVector(i, p - traffic[i*2 + 1].xyz);
}

fn eye() -> vec3f {return u[0].xyz;}
fn helmetTime() -> f32 {return u[0].w;}
fn seconds() -> f32 {return u[1002].x;}
fn fieldLoad() -> f32 {return u[1002].y;}
fn innerSide() -> f32 {return u[1002].z;}
fn pulseWave() -> f32 {return u[1002].w;}
fn interference() -> f32 {return u[1003].x;}
fn holdingBreath() -> f32 {return u[1003].y;}
fn battleFraction() -> f32 {return u[1003].z;}
fn rightDir() -> vec3f {return u[1].xyz;}
fn aspect() -> f32 {return u[1].w;}
fn upDir() -> vec3f {return u[2].xyz;}
fn focal() -> f32 {return u[2].w;}
fn forwardDir() -> vec3f {return u[3].xyz;}
fn ads() -> f32 {return u[3].w;}
fn viewport() -> vec2f {return u[6].xy;}
fn planting() -> f32 {return u[32].z;}
fn shockStrength() -> f32 {return u[32].w;}
fn chargePos() -> vec3f {return u[39].xyz;}
fn fuseSeconds() -> f32 {return u[39].w;}
fn collapsed() -> bool {return (u[7].w < 0.5);}
fn blasting() -> bool {return (u[369].x > 0.0);}
fn blastTime() -> f32 {return u[5].z;}
fn blastFront() -> f32 {return u[369].y;}
fn plumeTop() -> f32 {return u[370].x;}
fn pitRadius() -> f32 {return u[370].y;}
fn pitFloor() -> f32 {return u[370].z;}
fn overheadView() -> bool {return (u[370].w > 0.5);}
fn aboard() -> bool {return (u[371].x > 0.5);}
fn hatch() -> f32 {return u[371].y;}
fn runOut() -> f32 {return u[371].z;}
fn cabinTime() -> f32 {return u[964].x;}
fn hullHit() -> f32 {return u[965].x;}
fn ruptureTime() -> f32 {return (blastTime() - u[369].x);}
fn hullCount() -> i32 {return i32(u[360].x);}
fn wreckCount() -> i32 {return i32(u[360].y);}
fn impactPower(i: i32) -> f32 {
    return u[361 + i/4][i%4];
}

fn PI() -> f32 {return 3.14159265;}
fn fogTint() -> vec3f {return vec3f(0.542, 0.560, 0.595);}
fn hot() -> vec3f {return vec3f(1.0, 0.317, 0.127);}
fn arc() -> vec3f {return vec3f(0.145, 0.409, 1.0);}
fn fieldRed() -> vec3f {return vec3f(1.0, 0.026, 0.018);}
fn fieldProximity() -> f32 {
    return select(1.0 - smoothstep(0.0, 4.0, u[996].w - fieldContact().w), 0.0, (collapsed() || aboard()));
}

fn immersion() -> f32 {
    if collapsed() || aboard() || distance(eye().xz, fieldContact().xz) > 0.4 {
        return 0.0;
    }
    return 1.0 - smoothstep(-0.08, 0.12, u[996].w - fieldContact().w);
}

fn sun() -> vec3f {return engine_sun_direction();}
fn teamSize() -> i32 {return 12;}
fn sat(v: f32) -> f32 {
    return clamp(v, 0.0, 1.0);
}

fn sq(v: f32) -> f32 {
    return v*v;
}

fn timeSinceRupture(localHeight: f32) -> f32 {
    return ruptureTime() - localHeight/u[369].z;
}

fn hash(n: f32) -> f32 {
    let a = fract(vec3f(n)*vec3f(0.1031, 0.1030, 0.0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.x + a.y)*a.z);
}

fn hash2(v: vec2f) -> f32 {
    let p = fract(v.xyx*0.1031);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y)*p.z);
}

fn rot(a: f32) -> mat2f {
    let c = cos(a);
    let s = sin(a);
    return mat2f(c, s, -s, c);
}

fn camera(v: vec3f) -> vec3f {
    return vec3f(dot(v, rightDir()), dot(v, upDir()), dot(v, forwardDir()));
}

fn project(v: vec3f) -> vec4f {
    return vec4f(v.x*focal()/aspect(), v.y*focal(), v.z*1.00024 - 0.06001, v.z);
}

fn clipPoint(p: vec3f) -> vec4f {
    return project(camera(p - eye()));
}

fn worldRay(screen: vec2f) -> vec3f {
    return normalize(forwardDir()*focal() + rightDir()*screen.x*aspect() + upDir()*screen.y);
}

// Shared storm bank. Integrate the veil up to each surface so the
// nearest hats, then the bodies and finally the ranks resolve in depth.
fn rainBank(ray: vec3f) -> vec3f {
    let side = line[1].xy;
    let x = dot(ray.xz, side);
    let forward = dot(ray.xz, line[1].zw);
    let q = vec2f(x - forward*0.32, ray.y + forward*0.07);
    let uv = q*vec2f(0.34, 0.58) + vec2f(seconds()*0.004, 0.23) + eye().xz*0.0008;
    let cloud = sample_level(storm, uv, 1.4).rg;
    let soft = sample_level(storm, uv*2.37 + cloud*0.063 + vec2f(0.017*seconds(), 0.0), 1.8).r;
    let folds = sample_level(storm, uv*vec2f(4.0, 8.0) + vec2f(0.026*seconds(), 0.13), 2.1).g;
    let height = smoothstep(-0.06, 0.51, ray.y);
    let base = mix(vec3f(0.478, 0.551, 0.608), vec3f(0.409, 0.511, 0.605), height);
    base += 0.32*(cloud.x - 0.48) + 0.148*(soft - 0.49) + 0.061*(folds - 0.52);
    let silver = exp(-4.3*sq(x - 0.25) - 8.7*sq(ray.y - 0.42));
    base += vec3f(0.27, 0.294, 0.31)*silver;
    let embers = exp(-26.0*sq(x + 0.752) - 7.2*sq(ray.y - 0.128));
    base += vec3f(0.44, 0.19, 0.037)*embers;
    return base;
}

fn roadMist(v: vec3f, d: f32, base: vec3f) -> vec3f {
    let ray = (v - eye())/max(0.001, d);
    let uv = (v.xz + vec2f(0.37, 0.02)*seconds())*0.032 + v.yy*vec2f(-0.017, 0.082);
    let billow = sample_level(storm, uv, 1.5).rg;
    // A thin veil of spray across the plain. Keep the distant
    // companies readable from the crest, then dissolve into rain.
    let low = exp(-sq((v.y - 0.66 + (billow.x - 0.5)*0.49)*1.76));
    let lowBank = low*(0.37 + 0.97*billow.y);
    let air = 0.00355 + 0.0021*(billow.y - 0.42) + 0.0023*(1.0 - fogLift());
    let path = max(0.0, d - 1.0);
    let bankDepth = smoothstep(160.0, 244.0, d);
    let haze = 1.0 - exp(-path*(air + 0.0033*lowBank) - bankDepth*2.7);
    haze = mix(haze, 1.0, smoothstep(210.0, 243.0, d));
    let bank = rainBank(ray) + lowBank*0.037*sat(d*0.28)*(1.0 - bankDepth);
    return mix(base, bank, haze);
}

fn mistAmount(v: vec3f, d: f32) -> f32 {
    let groundFog = exp(-max(v.y, 0.0)*0.095);
    return 1.0 - exp(-d*(0.0048 + 0.039*groundFog));
}

fn mist(v: vec3f, d: f32, base: vec3f) -> vec3f {
    let haze = mistAmount(v, d);
    let column = sample_level(storm, v.xy*vec2f(0.012, 0.036) + v.zy*vec2f(0.011, 0.013) + vec2f(seconds()*0.009, 0.0), 1.8).r;
    let veil = 1.0 - exp(-d*0.005*smoothstep(0.33, 0.9, column));
    let tint = fogTint() - vec3f(0.15, 0.128, 0.10)*smoothstep(5.0, 68.0, v.y);
    let normalView = mix(base, tint + (column - 0.5)*0.11, haze + (1.0 - haze)*veil);
    if calm() > 0.0 {
        return mix(normalView, roadMist(v, d, base), calm());
    }
    return normalView;
}

// Position, heading and phase of infantry advancing around the exclusion zone.
fn soldier(id: i32) -> vec4f {
    return u[372 + id];
}

fn gunFlash(i: i32) -> f32 {
    // Both the hot core and the afterglow start on a real launch.
    let age = u[25 + i].w;
    let fired = floor((seconds() - age)*60.0 + 0.5);
    let intensity = mix(0.8, 1.14, hash(fired + f32(i)*17.0));
    return intensity*(0.73*exp(-age*31.0) + 0.64*exp(-age*11.0));
}

fn fieldRadius(h: f32) -> f32 {
    let z = max(h - u[8].x - u[8].y*0.78, 0.0)/(u[8].y*0.22 + 4.0);
    return u[8].w*sqrt(max(0.0, 1.0 - z*z));
}

fn elevation(data: vec4f) -> f32 {
    let rg = floor(data.rg*255.0 + 0.5);
    return (rg.x + 256.0*rg.y - 65536.0*step(128.0, rg.y))*0.001;
}

fn hillNode(id: vec2i) -> f32 {
    return elevation(texture_load(hills, clamp(id, vec2i(0), vec2i(1024)), 0));
}

fn heightNode(id: vec2i) -> f32 {
    return elevation(texture_load(heights, id, 0));
}

// Red/green hold signed tenths of a mm, blue/alpha hold signed mm/s.
// Interpolate the same two triangles as the collision field.
fn motionNode(id: vec2i) -> vec2f {
    let data = texture_load(tremors, id, 0);
    return vec2f(elevation(data)*0.1, elevation(data.barg));
}

// Height, velocity and the two height differences across this triangle.
fn motionAt(node: vec2f) -> vec4f {
    if u[367].x < 0.5 {
        return vec4f(0.0);
    }
    let grid = clamp(node*0.125, vec2f(0.0), vec2f(128.0));
    let ij = min(vec2i(grid), vec2i(127));
    let f = grid - vec2f(ij);
    let b = 1.0 - f.x - f.y;
    let r = motionNode(ij + vec2i(1, 0));
    let d = motionNode(ij + vec2i(0, 1));
    if b >= 0.0 {
        let a = motionNode(ij);
        return vec4f(a*b + r*f.x + d*f.y, r.x - a.x, d.x - a.x);
    }
    let c = motionNode(ij + vec2i(1, 1));
    return vec4f(-c*b + d*(1.0 - f.x) + r*(1.0 - f.y), c.x - d.x, c.x - r.x);
}

// A capsule's two end caps and sides share the displaced mud. Favour the
// forward bank in an oblique impact. All lengths in the packet are metres.
fn mudBank(furrow: vec4f, outward: vec2f, scatter: f32) -> vec2f {
    let along = dot(outward, furrow.xy)/max(0.01, length(furrow.xy));
    return furrow.xy*smoothstep(-0.42, 0.42, along + scatter*0.35) + outward*furrow.z*(0.68 + scatter*0.27);
}

fn groundAt(xz: vec2f) -> f32 {
    let node = xz*5.0 + vec2f(512.0, 462.0);
    if (node.x < 0.0 || node.y < 0.0) || (node.x >= 1024.0 || node.y >= 1024.0) {
        if line[2].x < 0.5 {
            return 0.0;
        }
        node = (xz - vec2f(0.0, 10.0))*0.625 + 512.0;
        let a = vec2i(floor(node));
        let f = fract(node);
        let r = hillNode(a + vec2i(1, 0));
        let d = hillNode(a + vec2i(0, 1));
        let b = 1.0 - f.x - f.y;
        if b >= 0.0 {
            return hillNode(a)*b + r*f.x + d*f.y;
        }
        return -hillNode(a + vec2i(1, 1))*b + d*(1.0 - f.x) + r*(1.0 - f.y);
    }
    let a = vec2i(node);
    let f = fract(node);
    let r = heightNode(a + vec2i(1, 0));
    let d = heightNode(a + vec2i(0, 1));
    let b = 1.0 - f.x - f.y;
    let offset = motionAt(node).x;
    if b >= 0.0 {
        return offset + heightNode(a)*b + r*f.x + d*f.y;
    }
    return offset - heightNode(a + vec2i(1, 1))*b + d*(1.0 - f.x) + r*(1.0 - f.y);
}

// Intersect the actual liner, weather face and internal fittings with
// the same jagged tunnel. A negative multiplier means open air. Other
// values give the remaining diffuse light plus a cooling, torn steel lip.
fn boreFinish(ship: i32, p: vec3f) -> vec4f {
    let result = vec4f(0.0, 0.0, 0.0, 1.0);
    let n = boreCount(ship);
    for j in 0..16 {
        if j >= n {break;}
        let k = boreBase(ship) + 1 + j*2;
        let shot = hulls[k];
        let axis = hulls[k + 1].xyz;
        if p.y < 0.24 && abs(p.x) < 1.72 && p.z > -3.60 && p.z < 4.2 && shot.y > 0.24 && axis.y < 0.0 {
            let exitSite = hulls[966 + ship*8 + j];
            if exitSite.w < 0.0 {
                continue;
            }
            shot = exitSite;
        }
        let rel = p - shot.xyz;
        let along = dot(rel, axis);
        if along < -0.56 || along > 2.65 + shot.w*128.0 {
            continue;
        }
        let off = rel - axis*along;
        let r2 = dot(off, off);
        if r2 > 0.1225 {
            continue;
        }
        let side = normalize(cross(axis, select(vec3f(1.0, 0.0, 0.0), vec3f(0.0, 1.0, 0.0), abs(axis.y) < 0.9)));
        let face = vec2f(dot(off, side), dot(off, cross(axis, side)));
        let r = sqrt(r2);
        let ray = face/max(r, 0.0001);
        let seed = f32(k)*0.716;
        // Irregular radial tears line up across consecutive armour plies.
        let torn = sample_level(storm, ray*0.31 + seed, 1.0).r;
        let fleck = sample_level(storm, face*0.86 + seed, 1.0).rgb;
        let scale = mix(0.62, 1.0, smoothstep(0.2, 0.8, p.y));
        let rim = scale*(0.088 + 0.021*hash(f32(k)) + 0.083*(torn - 0.5) + 0.041*(fleck.r - 0.5));
        let gap = r - rim;
        if gap < 0.0 {
            return vec4f(0.0, 0.0, 0.0, -1.0);
        }
        let metal = 1.0 - smoothstep(0.004, 0.022, gap);
        let charred = smoothstep(0.02, 0.15 + 0.09*fleck.g, gap);
        let heat = exp(-1.72*shot.w)*(1.0 - smoothstep(0.004, 0.04, gap));
        result.w = min(result.w, 0.12 + 0.88*charred);
        let shift1 = vec3f(0.36, 0.405, 0.46)*metal*(0.38 + 0.78*fleck.b) + vec3f(1.86, 0.43, 0.045)*heat*(0.24 + fleck.g);
        result.r += shift1.x; result.g += shift1.y; result.b += shift1.z;
    }
    return result;
}

// The warning lamps follow the two 200 ms calls of the overhead horn.
fn warningPulse() -> f32 {
    if !aboard() || boreCount(6) == 0 || u[964].w > 0.5 {
        return 0.0;
    }
    let age = hulls[boreBase(6) + 1].w - 0.10;
    if age < 0.0 {
        return 0.0;
    }
    let t = mod(age, 0.8);
    return 1.0 - smoothstep(0.058, 0.136, min(abs(t - 0.10), abs(t - 0.36667)));
}

// The emergency circuit stays on as a strike knocks down the ceiling lamps.
fn cabinPower() -> f32 {
    let age = u[965].z;
    let dip = (0.58 + 0.22*sin(age*45.0))*hullHit();
    return max(0.084, 0.94 + 0.052*sin(cabinTime()*2.7) - dip - 0.34*warningPulse());
}

fn baySignal() -> vec3f {
    let ready = vec3f(0.17, 1.0, 0.53);
    let red = vec3f(1.0, 0.135, 0.038)*(0.92 + 0.08*cos(cabinTime()*4.2));
    red += vec3f(1.38, 0.054, 0.009)*warningPulse();
    return mix(red, ready, u[964].w);
}

fn shipFlash(id: i32) -> f32 {
    let t = fract(seconds()*0.83 + f32(id)*0.346);
    return exp(-t*40.0) + exp(-abs(t - 0.15)*61.0);
}

// The low three bits select a portrait. Rear ranks wear a lifted or
// sealed helm, while the six leads go bareheaded in the bay and field.
fn fieldKit(id: i32) -> i32 {
    if id<6 {return i32(rear[996+id].z);}
    return select(16,8,id%3==0)+id%6;
}

fn wearKit(kit: i32, mat: i32, p: vec3f, jointId: i32, slot: i32) -> Outfit {
    let id=kit&7;
    let layer=mat>>5;
    mat=mat&31;
    if mat>=21 {
        if !issuedTo(id,mat,layer,kit>>3) {return Outfit(false,mat,p);}
        // The pack's bone handle vanishes as its owner's hand draws the
        // knife. Keep the sheath and its belt loops on the backplate.
        if jointId==13 && mat==26 && rear[996+slot].w>0.5 {return Outfit(false,mat,p);}
    } else if jointId==1 {
        let style=kit>>3;
        if layer==1 && style==2 || layer==2 && (style!=0 || id==4) || layer==3 && style==0 || layer==4 && style!=2 || layer==5 && style!=1 {
            return Outfit(false,mat,p);
        }
    }
    let guide=vec4f(0.0);
    if mat==25 || mat==27 {guide=rear[1008+slot];}
    p=fitKit(p,jointId,mat,id,guide,1.0);
    return Outfit(true,mat,p);
}

// The combat and passenger rigs have the same head pivot and blink key.
// A seat retains its phase when it changes between cabin and world space.
fn animateFace(kit: i32, actor: i32, p: vec3f, normal: vec3f, dye: vec3f) -> JointPose {
    let local=p*vec3f(-1000.0,1000.0,-1000.0);
    let id=kit&7;
    let phase=fract(seconds()*(0.219+0.007*f32(actor%7))+0.3185*f32(actor)+0.14);
    let blink=smoothstep(0.915,0.946,phase)*(1.0-smoothstep(0.951,0.999,phase));
    if dye.x>0.1 && dye.x<0.95 {local+=(dye*255.0-vec3f(128.0))*(0.125*blink);}
    let flip=vec3f(-1.0,1.0,-1.0);
    let dims=soldierShape(id);
    let brow=soldierBrow(id);
    let point=sculptPoint(local,dims,brow,id);
    let n=portraitNormal(local,normal*flip,dims,brow,point,id);
    return JointPose(point*flip*0.001,n*flip);
}
fn faceMapping(p: vec3f, dye: vec3f) -> vec3f {
    let rest=portraitAnchor(p*vec3f(-1000.0,1000.0,-1000.0),dye);
    return rest*vec3f(-0.001,0.001,-0.001);
}

fn complexion(id: i32, p: vec3f, d: f32, dye: vec3f) -> vec4f {
    let rest=p*vec3f(-1000.0,1000.0,-1000.0);
    if dye.x<0.1 {
        let gaze=0.15*sin(seconds()*1.7+f32(id)*3.0);
        return portraitEye(rest,gaze,id);
    }
    let level=log2(max(1.0,4200.0*d/(u[6].y*focal())));
    let uv=portraitMap(rest,id,dye.x<=0.56 || dye.x>=0.61);
    let img=sample_level(portraits,uv,level).rgb;
    return vec4f(portraitSkin(img,id,rest)*1.09,0.0);
}

// A fragment quad can straddle armour and skin. Measure the footprint
// before branching so both materials use the same local pixel derivatives.
struct SurfaceGrad { dx: vec3f, dy: vec3f }
fn surfaceGrad(p: vec3f) -> SurfaceGrad {
    return SurfaceGrad(dpdx(p), dpdy(p));
}
fn fibreNormal(n: vec3f, grain: vec3f, v: vec3f, p: vec3f, grad: SurfaceGrad) -> vec3f {
    let fine=smoothstep(0.085,0.65,abs(grad.dx.x)+abs(grad.dy.x));
    return groom_facing(n,grain,v,select(0.84,0.21+0.64*fine,p.z>0.5));
}
fn dyeCoords(p: vec3f) -> vec2f {return p.xy + p.z*vec2f(0.71, 0.32);}
fn suitCoords(p: vec3f) -> vec2f {return p.xy + p.z*vec2f(0.73, 0.22);}

fn uniformDye(mat: i32, dye: vec3f, p: vec3f, kit: i32, d: f32, grad: SurfaceGrad) -> vec4f {
    let iris = 0.0;
    if mat == 16 {
        return complexion(kit&7, p, d,dye);
    }
    if mat == 18 {return vec4f(portraitEar(dye,kit&7),0.0);}
    if mat == 17 {
        let tint=groomTint(kit&7);
        let wet=clamp(2.0*length(dye)-1.0,0.0,1.0);
        let tone=0.76;
        if p.z>0.5 {
            let fibres=lockShade(p,abs(grad.dx.x)+abs(grad.dy.x));
            tone=mix(fibres.x,0.88,smoothstep(1.6,6.0,d));
        }
        return vec4f(tint*tone*(1.08-0.24*wet),iris);
    }
    dye=kitDye(mat,dye,kit);
    let uv = dyeCoords(p);
    let dx = dyeCoords(grad.dx);
    let dy = dyeCoords(grad.dy);
    let wear = sample_grad(storm, uv*2.35, dx*2.35, dy*2.35);
    let dirt = sample_grad(mud, uv*1.43, dx*1.43, dy*1.43);
    // The thin screen-printed kestrel takes up the dye all the way to
    // its edge. It has a matte finish over the harder ceramic plate.
    if mat == 19 {
        return vec4f(dye*vec3f(1.34,1.1,1.02)*(0.94 + 0.13*wear.g),iris);
    }
    if forged(mat) {
        let chalk = 0.914 + 0.47*(wear.g - 0.38) + 0.36*(dirt.r - 0.58);
        let pits = smoothstep(0.579, 0.765, 0.44*wear.b + 0.56*dirt.a);
        let scrape = vec2f(1.7, 23.0);
        let scores = smoothstep(0.64, 0.84, sample_grad(storm, uv*scrape, dx*scrape, dy*scrape).r);
        let seam = smoothstep(0.74, 0.87, dirt.b);
        let base = mix(dye*chalk, vec3f(0.201, 0.164, 0.127), 0.71*pits);
        base=plateWear(base,uv*1000.0,max(length(dx),length(dy))*1000.0);
        return vec4f(base*(1.0 - 0.36*seam) + vec3f(0.143, 0.132, 0.125)*scores, iris);
    }
    return vec4f(dye, iris);
}

// Sky reflection from wet ceramic and cloth. Both the ramp and the
// battlefield render these materials even while a squad is disembarking.
fn fieldSuit(mat: i32, dye: vec3f, p: vec3f, kit: i32, n: vec3f, world: vec3f, d: f32, grad: SurfaceGrad) -> vec3f {
    if mat == 12 {
        return dye*0.97;
    }
    let iris = 0.0;
    let cloth = uniformDye(mat, dye, p, kit, d, grad);
    iris = cloth.a;
    let base = cloth.rgb;
    if mat==17 {
        // The hair varying carries the current fibre direction. Broaden
        // distant highlights as subpixel strands start to merge.
        let wet=clamp(2.0*length(dye)-1.0,0.0,1.0);
        let narrow=select(1.0,smoothstep(0.12,0.81,abs(grad.dx.x)+abs(grad.dy.x)),p.z>0.5);
        let r=0.62-0.17*wet+0.18*narrow+0.16*smoothstep(1.7,7.0,d);
        return engine_display(engine_anisotropic_radiance(world,n,base,r,0.0,0.07*wet*(1.0-narrow),0.92,dye,0.74));
    }
    let uv = suitCoords(p);
    let grit = sample_grad(storm, uv*3.1, suitCoords(grad.dx)*3.1, suitCoords(grad.dy)*3.1);
    let armour = forged(mat);
    let skin = mat == 16 || mat == 18;
    let gloss = select(select(select(0.23, 0.13, skin), 0.85, mat == 20), 0.77, armour);
    let cell = uv*215.0;
    let rnd = hash2(floor(cell));
    let bead = fract(cell) - 0.5 + vec2f(0.45*rnd - 0.22, 0.53*fract(rnd*19.0) - 0.27);
    let water = step(0.603, rnd)*(1.0 - smoothstep(0.055, 0.185, length(bead)))*(1.0 - smoothstep(1.4, 4.5, d));
    n = normalize(n + (grit.rgb - 0.5)*(select(select(0.21, 0.042, skin), 0.133, armour))
        + water*vec3f(bead*1.47, 0.0));
    let metallic = select(0.0, select(0.39,0.59,mat==23 || mat==31), armour);
    let coat = select(0.025, 0.15, armour) + 0.43*water;
    let finish = clamp(0.88 - 0.54*gloss + (grit.g - 0.5)*0.21 - water*0.17, 0.14, 0.88);
    let c = engine_display(engine_radiance(world,n,base,finish,metallic,coat,1.0));
    if skin {
        // A little transmission in the exposed faces. Keep the iris
        // visible under a hood, even during a shield crossing.
        c += base*0.13 + vec3f(0.004, 0.049, 0.159)*iris;
    }
    return c;
}
