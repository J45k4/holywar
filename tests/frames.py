"""Visual regressions which successful shaders or gl.getError cannot catch."""
from math import cos, sin, tau
from pathlib import Path
from PIL import Image, ImageStat


def read(name):
    with Image.open(Path("build") / f"{name}.png") as im:
        return im.convert("RGB")


def region(image,box):
    return image.crop(tuple(round(a*b) for a,b in zip(box,image.size*2)))


def pixel(image,x,y):
    return image.getpixel((round(image.width*x),round(image.height*y)))


def colors(image):
    if hasattr(image,"get_flattened_data"):
        return image.get_flattened_data()
    return image.getdata()


def main():
    for screen in ("web-title","web-pause","check-finish"):
        assert pixel(read(screen),.065,.585)==(255,187,126), f"Missing menu in {screen}"
    play=read("web-play")
    assert min(pixel(play,.05,.97))>200, "Health bar missing in WebGL"
    mud=region(play,(.3,.935,.5,.984))
    assert 20<min(ImageStat.Stat(mud).median)<125, "Terrain below the horizon is missing"

    before=read("check-tracer")
    impact=read("check-contact")
    splash=read("check-splash")
    after=read("check-crater")
    flight=(.54,.25,.66,.436)
    def red(image):
        return sum(r>185 and r-g>55 and r-b>55 for r,g,b in colors(region(image,flight)))
    assert red(before)>60 and red(after)<8, "Missing or lingering tracer"
    center=(.448,.485,.552,.565)
    def brightness(image):
        return ImageStat.Stat(region(image,center)).mean[0]
    assert brightness(impact)>brightness(before)+100, "Missing flash at contact"
    assert abs(brightness(before)-brightness(after))>4, "Missing crater floor"
    # Look above the cavity, away from the muzzle flash and the weapon.
    # A curtain of dark, warm soil should rise and then fall out of frame.
    def airborne_mud(image):
        area=region(image,(.42,.39,.58,.468))
        return sum(r>g+8 and r>b+8 and g<80 and r<131 for r,g,b in colors(area))/(area.width*area.height)
    assert airborne_mud(splash)>.52, "Missing muddy spray above tracer contact"
    assert max(map(airborne_mud,(before,impact,after)))<.10, "Premature or lingering splash"
    # The browser strafes right. Look left of the reticle for the incoming
    # tracer, its glowing contact and the spray trailing down the trench.
    web=read("web-splash")
    stream=region(web,(.265,.33,.32,.475))
    plume=region(web,(.355,.39,.45,.53))
    mouth=region(web,(.255,.525,.34,.625))
    assert sum(r>220 and r-g>55 and r-b>55 for r,g,b in colors(stream))>200, "Missing WebGL burst"
    assert sum(r>g+15 and r>b+15 and g<107 and r<175 for r,g,b in colors(plume))>plume.width*plume.height*.36, "Missing burst spray"
    assert sum(r>245 and g>166 and b<169 for r,g,b in colors(mouth))>mouth.width*mouth.height*.13, "Missing tracer flash"
    for screen in ("check-plant","web-plant"):
        pixels=region(read(screen),(.3,.15,.7,.98))
        assert sum(r>190 and g>120 and b<120 for r,g,b in colors(pixels))>180, f"Missing charge in {screen}"
    for screen in ("check-ignition","web-ignition"):
        assert min(ImageStat.Stat(read(screen)).mean)>220, f"Missing detonation flash in {screen}"
    # As the whiteout recedes the base should still be incandescent,
    # and visibly brighter than the top of the machine.
    rising=read("check-rise")
    base=ImageStat.Stat(region(rising,(.43,.62,.57,.76))).mean
    tip=ImageStat.Stat(region(rising,(.43,.04,.57,.18))).mean
    assert min(base)>180 and sum(base)>sum(tip)+160, "Missing upward blast at the base"
    # Once the pressure front exits the hull, glowing gas must reach the
    # open sky. A frame filled with white glare cannot satisfy this check.
    for screen in ("check-crown","web-crown"):
        crown=region(read(screen),(.405,0,.595,.15))
        fire=sum(r>230 and g>145 and b>45 for r,g,b in colors(crown))
        assert .05<fire/(crown.width*crown.height)<.52, f"Missing breakout in {screen}"
    # Look down into the charge crater. Sample a range of radii along
    # each spoke so a passing fragment can obscure a sector of the wall.
    for screen in ("check-pit","web-pit"):
        pit=read(screen)
        floor=ImageStat.Stat(region(pit,(.475,.495,.525,.56))).median
        lit=0
        for i in range(24):
            dx=cos(i*tau/24)*pit.height/pit.width
            dy=sin(i*tau/24)
            for step in range(15,31):
                r,g,b=pixel(pit,.5+dx*step/100,.526+dy*step/100)
                if r>125 and r>g+56 and g>b+4:
                    lit+=1
                    break
        assert lit>=16 and max(floor)<82, f"Missing circular excavation in {screen}"
    # The wider end camera now frames the plume above the hull and the
    # blast below it. Sample the upper, middle and lower hull in between.
    # This rejects a missing draw, an intact hull and a lingering whiteout.
    for screen in ("check-wreck","web-wreck"):
        blast=read(screen)
        for top in (.055,.26,.465):
            part=region(blast,(.25,top,.75,top+.205))
            hot=sum(r>116 and r>g+37 and g>b+3 for r,g,b in colors(part))
            assert .006<hot/(part.width*part.height)<.70, f"Missing broken hull in {screen}"
    # The same plate hits the same patch of mud in these three frames.
    # Measure each side of its crown, away from the flying hull.
    approach,landing,rut=map(read,("check-mud-before","check-mud","check-rut"))
    for x in (.18,.69):
        def spray_fraction(frame):
            area=region(frame,(x,.21,x+.14,.415))
            mud=sum(r>g+3 and r>b+4 and g<85 and r<140 for r,g,b in colors(area))
            return mud/(area.width*area.height)
        assert spray_fraction(landing)>.40, "Missing mud from heavy landing"
        assert max(map(spray_fraction,(approach,rut)))<.12, "Wreckage spray timing"
    bed=(.37,.49,.64,.55)
    soil_change=ImageStat.Stat(region(rut,bed)).mean[0]-ImageStat.Stat(region(approach,bed)).mean[0]
    assert soil_change>19, "Missing exposed soil after the plate bounced away"
    print("Rendered HUD, terrain, tracer, splash, charge, rising blast, crown, crater, broken spire, heavy impact and victory passed")


if __name__=="__main__":
    main()
