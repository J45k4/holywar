// An impact can release a supported aircraft before momentum is transferred.
// Keep the two hulls separate until their last attachment has broken.
fn cacheWreck(i){return destruction_cache(sectionWorld,i,cell(i));}
fn touchWreck(a,b){return destruction_touch(sectionWorld,a,b);}
fn hullPairs(rate){
    destruction_begin_pairs(sectionWorld,rate);
    let pair=destruction_next_pair(sectionWorld);
    while pair {
        let a=load64(pair);let b=load64(pair+8);
        if a>=wreckLimit || b>=wreckLimit {strikeAirframe(a,b);}
        if !attachedHull(a) && !attachedHull(b) {destruction_join(sectionWorld,section(a),section(b));}
        wreckCollisions=wreckCollisions+1;
        pair=destruction_next_pair(sectionWorld);
    }
}
