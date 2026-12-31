// Run game-specific damage and shield responses between SDK solver stages.
fn advanceSections(rates){
    let rate=2;
    while rate<=8 {
        if rates&rate {
            let remaining=rate;
            while remaining {
                hullPairs(rate);
                let first=destruction_solve(sectionWorld);
                if first<0 {return 0;}
                let count=load64(wreckWorld+24);
                if count>first {wreckImpacts(first,count);}
                let i=0;
                while i<rigidCount {
                    let id=rigidId(i);
                    if destruction_moving(sectionWorld,id) {
                        fieldBody(wreckWorld,wreckBody(id));
                        if !destruction_integrate(sectionWorld,id) {return 0;}
                    }
                    i=i+1;
                }
                remaining=remaining-1;
            }
        }
        rate=rate*2;
    }
    return 1;
}
