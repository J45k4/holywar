// The SDK integrates rotation about principal axes. Diagonalise each
// irregular solid once so an off-axis impulse also turns a slanted shard
// correctly. Six independent entries of inertia per unit mass in cm^2:
// xx, yy, zz, yz, zx, xy. Cyclic Jacobi rotations accumulate in q.
fn principalTurn(m,q,i,j,k){
    let cross=load64(m+24+k);
    if ph_lt(ph_abs(cross),0x38d1b717) {return 0;}
    let x=load64(m+i);let y=load64(m+j);
    let tau=ph_div(ph_sub(x,y),ph_add(cross,cross));
    let one=0x3f800000;
    let t=ph_rcp(ph_add(ph_abs(tau),ph_sqrt(ph_add(one,ph_mul(tau,tau)))));
    if ph_lt(tau,0) {t=ph_neg(t);}
    let c=ph_rsqrt(ph_add(one,ph_mul(t,t)));let s=ph_mul(c,t);
    let u=load64(m+24+j);let v=load64(m+24+i);
    store64(m+i,ph_add(x,ph_mul(cross,t)));
    store64(m+j,ph_sub(y,ph_mul(cross,t)));
    store64(m+24+j,ph_add(ph_mul(c,u),ph_mul(s,v)));
    store64(m+24+i,ph_sub(ph_mul(c,v),ph_mul(s,u)));
    store64(m+24+k,0);
    let turn=m+48;ph_vset(turn,0,0,0);
    let half=ph_sqrt(ph_mul(0x3f000000,ph_add(one,c)));
    store64(turn+24,half);store64(turn+k,ph_div(s,ph_add(half,half)));
    ph_qmul(q,q,turn);
    return 1;
}
fn principalAxes(p,m){
    let q=p+160;let k=0;
    while k<48 {store64(m+k,gpu_f32_from_i64(load64(p+112+k)));k=k+8;}
    ph_vset(q,0,0,0);store64(q+24,0x3f800000);
    let pass=0;
    while pass<5 {
        let turns=principalTurn(m,q,0,8,16);
        turns=turns+principalTurn(m,q,8,16,0);
        turns=turns+principalTurn(m,q,16,0,8);
        if !turns {return ph_qnorm(q);}
        pass=pass+1;
    }
    return ph_qnorm(q);
}
fn wreckMoment(m,k,mass){
    // Keep the moment positive at the 1 cm resolution of the integral.
    return ph_mul(mass,ph_mul(ph_max(0x3f800000,load64(m+k)),0x38d1b717));
}
