"""Visual regressions which successful shaders or gl.getError cannot catch."""
from math import cos, sin, tau
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageStat


def read(name):
    if "--webgpu" in sys.argv and name.startswith("web-"):
        name="webgpu-"+name[4:]
    elif "--gpu" in sys.argv and name.startswith("web-"):
        name="gpu-"+name[4:]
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


def check_beams(play,rest,host):
    # The browser sprint widens the view. Follow each projected beam
    # between the carrier and the field, well away from both flares.
    lines=((.33,.456,.819,.782),(.595,.75,.669,.791))
    if host=="web":
        lines=((.33,.456,.794,.76),(.595,.75,.649,.755))
    for x1,x2,y1,y2 in lines:
        def coverage(im):
            xs=range(round(x1*im.width),round(x2*im.width))
            white=amber=0
            for x in xs:
                y=round((y1+(y2-y1)*(x/im.width-x1)/(x2-x1))*im.height)
                samples=[im.getpixel((x,j)) for j in range(y-6,y+7)]
                white+=any(r>240 and g>195 and b>85 for r,g,b in samples)
                amber+=any(r>216 and r>g+19 and g>b+20 for r,g,b in samples)
            return white/len(xs),amber/len(xs)
        core,edge=coverage(play)
        assert core>.9 and edge>.58, f"Missing shield breaker beam at {x1} on {host}"
        assert coverage(rest)[0]<.5, f"Shield breaker beam stayed on at {x1} on {host}"


def check_sheets():
    sheets=sorted(Path("build/Enfeil-Sheets").glob("0[1-6]-*.png"))
    assert len(sheets)==6
    for path in sheets:
        with Image.open(path) as png:
            sheet=png.convert("RGB")
        background=Image.new("RGB",sheet.size,sheet.getpixel((0,0)))
        mask=ImageChops.difference(sheet,background)
        heads=[]
        soles=[]
        for a,b in ((0,1040),(1040,1440),(1440,1840),(1840,2880)):
            bounds=mask.crop((a,0,b,1000)).getbbox()
            assert bounds, f"Missing view in {path} at {a}"
            x,y,r,t=bounds
            assert min(x,y,b-a-r,1000-t)>8 and t-y>890, (path,bounds)
            assert (900<r-x<1030 if b-a>400 else 165<r-x<260), (path,bounds)
            heads.append(y)
            soles.append(t)
        assert max(heads)-min(heads)<=4 and max(soles)-min(soles)<=1, f"Scale changed in {path}"


def main():
    if "--all" in sys.argv and "--webgpu" not in sys.argv:
        check_sheets()
    for screen in ("web-title","web-pause","check-finish"):
        assert pixel(read(screen),.065,.585)==(255,187,126), f"Missing menu in {screen}"
    def sparks(im):
        return sum(r>235 and g>125 and b<126 for r,g,b in colors(region(im,(.18,.14,.40,.48))))
    def electric(frame,box):
        return sum(b>212 and b>r+55 and g>r+24 for r,g,b in colors(region(frame,box)))
    def ivory(frame,box):
        return sum(r>205 and r>g+2 and g>b+14 and b>102 for r,g,b in colors(region(frame,box)))
    def fireball(frame,box):
        return sum(r>234 and r>g+19 and g>b+43 for r,g,b in colors(region(frame,box)))

    # The rally is quiet. Shots of the same approach on either side of
    # the lip must show a hill against sky, then ranks across both wings
    # of the plain. Measure local horizontal contrast across the silhouettes,
    # independent of the broad gradients of the storm or the wet ground.
    for name in ("check-line","web-line","web-rally"):
        line=read(name)
        assert ivory(line,(.51,.63,.75,.893))>.001*line.width*line.height, \
            f"Missing drawn knife at the rally point on {name}"

    def edges(frame,box):
        area=region(frame,box)
        values=[p[1] for p in colors(area)]
        step=round(frame.width*.0037)
        diff=[abs(values[i]-values[i-step]) for i in range(len(values)) if i%area.width>=step]
        return sum(diff)/len(diff)

    # The native replay looks down the slope. The WebGL run keeps its
    # camera level throughout, placing the ranks lower in the frame.
    for host,lip,row,flat in (("check",.583,.473,.487),("web",.425,.622,.505)):
        climb,ridge,plain=(read(host+"-"+name) for name in ("climb","ridge","plain"))
        sky=ImageStat.Stat(region(climb,(.36,lip-.075,.64,lip-.026)))
        bank=ImageStat.Stat(region(climb,(.36,lip+.022,.64,lip+.071)))
        assert sky.mean[1]-bank.mean[1]>45, f"Missing foreground hillside on {host}"
        for x in (.095,.285,.37,.46,.55,.728):
            ranks=edges(ridge,(x,row-.014,x+.08,row+.014))
            behind=edges(ridge,(x,row-.091,x+.08,row-.064))
            assert ranks>7 and ranks>1.55*behind, f"Missing ranks past the crest on {host} at {x}"
        # On the flat the skyline drops. Windblown standards should
        # remain visible on both flanks and in the central company.
        for x in (.045,.35,.645):
            sky=region(plain,(x,flat-.083,x+.28,flat+.002))
            flags=sum(r>g+20 and r>b+6 and r<191 for r,g,b in colors(sky))
            assert flags>65, f"Missing standards on the plain on {host} at {x}"

    # A quick cut lights the chest and raised forearm. The field must
    # stay dark below the belt. The slow thrust glows at the ivory tip.
    # The geometry and timing are checked in blades.flex.
    for host in ("check","web"):
        field,knife,thrust=(read(f"{host}-{name}") for name in ("personal","knife","thrust"))
        area=field.width*field.height
        torso=(.41,.345,.59,.65)
        assert electric(field,torso)>.00045*area and electric(knife,torso)<.00012*area, \
            f"Missing personal shield or lingering flare on {host}"
        assert electric(field,(.43,.65,.54,.79))<.00014*area, \
            f"A blade hit lit the whole body on {host}"
        assert ivory(knife,(.51,.63,.75,.893))>.001*area, f"Missing blade on {host}"
        def heat(box):
            return sum(r>222 and r>g+92 and r>b+89 for r,g,b in colors(region(thrust,box)))
        contact=heat((.44,.38,.56,.61))
        assert contact>.002*area and contact>.78*heat((.33,.2,.66,.68)) and \
            ivory(thrust,(.46,.44,.57,.59))>.0005*area, f"Detached blade or diffuse pressure on {host}"

    # The hand can occlude the contact. Gold reflections should still
    # reach both blades in the frame immediately after the block.
    crossed=region(read("check-parry"),(.34,.353,.474,.571))
    glints=sum(r>213 and r>g+18 and g>b+42 for r,g,b in colors(crossed))
    assert glints>.003*crossed.width*crossed.height, "No visible parry behind the glove"

    # Six uncovered heads in the rain. Check the distinguishing fittings
    # on the actual articulated squad independently of the offline editor.
    def blue_eyes(im,box):
        return sum(b>g+22 and b>r+33 and b>75 for r,g,b in colors(region(im,box)))
    cast=read("check-enfeil")
    for x,y in ((130,214),(326,172),(598,132),(788,205),(984,191),(1152,223)):
        box=((x-24)/1280,(y-6)/720,(x+24)/1280,(y+6)/720)
        assert blue_eyes(cast,box)>=5, f"Missing blue eyes at {x},{y}"
    # Check the playing model as well as the editor. The wet curls rise
    # above the close-fitting scalp but leave sky above the loose tips.
    crown=region(cast,(.444,.1,.493,.125))
    sky=region(cast,(.443,.028,.496,.065))
    assert sum(max(rgb)<116 for rgb in colors(crown))>.58*crown.width*crown.height, "Missing raised crown"
    assert sum(min(rgb)>110 for rgb in colors(sky))>.55*sky.width*sky.height, "Cropped hair silhouette"
    def patch(box):
        return colors(region(cast,box))
    assert sum(r>140 and r>b+28 and g>b+11 for r,g,b in patch((.442,.404,.496,.485)))>950, "Missing palm"
    assert sum(min(rgb)>154 for rgb in patch((.368,.335,.413,.385)))>1250, "Missing pale shoulder"
    assert sum(r>g+26 and r>b+21 and r>77 for r,g,b in patch((.162,.446,.184,.494)))>92, "Missing veteran crest"
    assert sum(78<r<176 and b>76 for r,g,b in patch((.089,.25,.123,.271)))>320, "Missing silver curls"
    assert sum(r>130 and g>110 and r>b+12 for r,g,b in patch((.019,.582,.052,.637)))>520, "Missing medic wraps"
    assert sum(r>93 and r>b+35 and g>b+11 for r,g,b in patch((.59,.407,.64,.512)))>210, "Missing copper clasps"
    assert sum(r>85 and r>b+46 and g>b+25 for r,g,b in patch((.815,.463,.85,.525)))>535, "Missing recruit bands"
    assert sum(r>65 and r>g+30 and r>b+18 for r,g,b in patch((.858,.357,.922,.415)))>940, "Missing scout scarf"

    # Follow the bronze casing from low ready to a lit, shouldered shot.
    ready,shot=read("check-breaker-ready"),read("check-breaker")
    assert sum(36<=r<110 and r>b+7 for r,g,b in colors(region(ready,(.58,.674,.68,.77))))>3900, \
        "Missing lowered shield breaker"
    assert sum(r>213 and g>165 and b<169 for r,g,b in colors(region(shot,(.655,.395,.745,.439))))>95, \
        "Missing charge lights on the raised shield breaker"
    assert sum(min(rgb)>220 for rgb in colors(region(shot,(.874,.376,.959,.487))))>4200, \
        "Missing close shield breaker discharge"

    # The same cabin and door geometry must survive both GL hosts. Count
    # overhead lights apart from the door and amber sparks apart from the HUD.
    for host in ("check","web"):
        cabin,strike,hatch=(read(f"{host}-{name}") for name in ("cabin","strike","hatch"))
        bay=(.04,.08,.96,.46)
        red_lights=sum(r>169 and r>g+75 and r>b+78 for r,g,b in colors(region(cabin,bay)))
        green_lights=sum(g>149 and g>r+65 for r,g,b in colors(region(hatch,bay)))
        assert red_lights>3000 and green_lights>6000, f"Missing deployment lights in {host}"
        # The leader and Izem stand closest to us. Check both as the
        # camera rolls during the first strike.
        for moment in (cabin,strike):
            shoulder=region(moment,(.086,.468,.206,.581))
            assert sum(r>120 and g>95 and b>92 for r,g,b in colors(shoulder))>.108*shoulder.width*shoulder.height, \
                f"Missing leader's pauldron in {host}"
            assert blue_eyes(moment,(.154,.358,.258,.402))>4, f"Missing leader in {host}"
            collar=region(moment,(.714,.427,.864,.497))
            assert sum(r>67 and r>b+23 and b>g for r,g,b in colors(collar))>.073*collar.width*collar.height, \
                f"Missing scout scarf in {host}"
        assert sparks(strike)>sparks(cabin)+100, f"Missing hull impact in {host}"
        pierce,breach,smoke=(read(f"{host}-{name}") for name in ("pierce","breach","smoke"))
        # The hot flash precedes the cooler holes. Smoke disperses up
        # across the dark, still-closed hatch before the landing lights.
        vents=(.44,.32,.56,.47)
        floor=(.391,.61,.619,.73)
        assert fireball(pierce,(.43,.34,.57,.60))>900, f"Missing incoming belt in {host}"
        def hot_rim(im):
            return sum(r>222 and 100<g<226 and b<106 for r,g,b in colors(region(im,floor)))
        assert hot_rim(breach)>hot_rim(smoke)+.00009*breach.width*breach.height, f"Missing hot floor exits in {host}"
        def haze(im):
            return ImageStat.Stat(region(im,vents)).mean[2]
        assert haze(smoke)>haze(cabin)+10, f"Missing haze over the torn hatch in {host}"
        door=(.46,.395,.54,.56)
        assert ImageStat.Stat(region(cabin,door)).mean[1]<50, f"Unsealed cabin in {host}"
        assert ImageStat.Stat(region(hatch,door)).mean[1]>80, f"Missing field beyond hatch in {host}"
        # The port transport stays airborne while the starboard transport
        # loses thrust and breaks up. Two rockets burst left of the shield.
        play,shield,missiles=(read(f"{host}-{name}") for name in ("play","shield","missiles"))
        check_beams(play,missiles,host)
        salvo=read(f"{host}-salvo")
        assert electric(salvo,(.08,.2,.34,.6))>salvo.width*salvo.height*.00065, f"Missing port transport in {host}"
        starboard=(.67,.14,.96,.58)
        assert fireball(play,starboard)>1400 and electric(play,starboard)<50, f"Missing ship breakup in {host}"
        assert fireball(missiles,starboard)<100, f"Stationary airburst in {host}"
        assert electric(shield,(.385,.27,.615,.69))>1400, f"Missing shield response in {host}"
        # The lower cannon fires through a luminous rim. Sample eight
        # directions so a tracer or a solid flash cannot stand in for it.
        w,h=missiles.size
        x,y=round(w*.467),round(h*.386)
        core=min(missiles.getpixel((x,y)))
        rim=0
        for i in range(8):
            angle=tau*i/8
            ray=((x+round(cos(angle)*r),y+round(sin(angle)*r))
                 for r in range(round(h*.006),round(h*.017)+1))
            rim+=max(min(missiles.getpixel(p)) for p in ray)>max(180,core+48)
        assert rim>=6, f"Missing open firing port in {host}"
        for box in ((0,.57,.125,.92),(.145,.57,.38,.92)):
            assert fireball(salvo,box)>750, f"Missing missile detonation in {host}"
        assert fireball(missiles,(.7,.57,1,.95))>2000, f"Missing fast shoulder rocket impact in {host}"
        # Both teal rear marks should flank the aim ray, even in the
        # browser capture taken during recoil against the glowing shield.
        aim=read(f"{host}-aim")
        for x in (.45,.55):
            mark=region(aim,(x-.019,.51,x+.019,.56))
            lit=sum(88<g<172 and g>b+3 and b>r+38 for r,g,b in colors(mark))
            assert lit>.02*mark.width*mark.height, f"Missing rifle sight at {x} on {host}"
    # Ride inside ship 03 while the deck is still hidden from outside
    # cameras. Check the same hatch after landing, followed by the two
    # guards on 04 and the player's team seen from the ramp in WebGL.
    team,opened,guards=(read(f"check-{name}") for name in ("team","open","guards"))
    assert sum(r>160 and r>g+76 and r>b+78 for r,g,b in colors(team))>7000, "Missing red cabin in 03"
    seal=(.46,.43,.54,.57)
    assert ImageStat.Stat(region(team,seal)).mean[1]<40, "Open or misted hatch before touchdown"
    assert ImageStat.Stat(region(opened,seal)).mean[1]>75, "The doors of 03 failed to part"
    manifest=read("web-manifest")
    for name,frame in (("03",opened),("04",guards),("07",manifest)):
        lamps=sum(g>140 and g>r+55 and g>b+10 for r,g,b in colors(frame))
        assert lamps>4000, f"Missing open bay lights in {name}"
    for x in (.15,.66):
        helmet=region(guards,(x,.22,x+.19,.55))
        assert sum(g>106 and b>135 and g>r+22 and b>g+8 for r,g,b in colors(helmet))>42, \
            f"Missing helmet in 04 at {x}"
    visor=region(guards,(.242,.333,.288,.382))
    assert sum(r>75 and r>b+14 and g>78 for r,g,b in colors(visor))<20, "Exposed face under a closed visor"
    assert blue_eyes(guards,(.767,.333,.813,.382))>10, "Missing eyes under raised visor"
    # In 07 the nearest pair have fallen across the previously clear aisle.
    # Kesra's silver hair and the recruit's gold bands remain behind them.
    curls=region(manifest,(.326,.353,.35,.375))
    assert sum(r>85 and g>124 and b>110 for r,g,b in colors(curls))>.4*curls.width*curls.height, "Missing medic in 07"
    # With the stock braced, the two stripes on the aisle-side upper arm
    # face the camera. The outer arm turns under the green bay light.
    bands=region(manifest,(.61,.45,.63,.49))
    assert sum(r>g-33 and b<g-27 and g>89 and r>57 for r,g,b in colors(bands))>12, "Missing recruit in 07"
    # Look for both fallen passengers. The veteran's cord curves over his
    # silver backplate. Rukan's shaved head lies lower, against the floor.
    cord=region(manifest,(.471,.677,.522,.744))
    assert sum(r>94 and r>g+20 and r>b+14 for r,g,b in colors(cord))>.04*cord.width*cord.height, \
        "Missing veteran's cord across the aisle"
    plate=region(manifest,(.473,.729,.506,.784))
    assert sum(min(rgb)>104 and max(rgb)-min(rgb)<31 for rgb in colors(plate))>.52*plate.width*plate.height, \
        "Missing veteran's fallen armour in 07"
    # The long shroud lies across the old sightline to Rukan's head.
    # Check the blue-grey metal, then the strip of skin in its shadow.
    shroud=region(manifest,(.42,.91,.445,.936))
    assert sum(b>r+7 and b>g+1 for r,g,b in colors(shroud))>.45*shroud.width*shroud.height, \
        "Missing fallen rifle in 07"
    head=region(manifest,(.443,.926,.466,.956))
    assert sum(r>30 and r>g+9 and r>b+10 for r,g,b in colors(head))>.15*head.width*head.height, \
        "Missing charge carrier under the veteran in 07"
    boots=region(manifest,(.311,.83,.393,.90))
    assert sum(g<55 for r,g,b in colors(boots))>.65*boots.width*boots.height, "Missing legs across the aisle"
    play=read("web-play")
    # The HUD is scaled with the viewport. Rasterization can move this
    # thin bar by one row. Require a continuous bright run across it.
    bar=region(play,(.038,.964,.101,.976))
    assert any(all(min(bar.getpixel((x,y)))>200 for x in range(bar.width))
               for y in range(bar.height)), "Health bar missing in the browser"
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
    assert sum(r>220 and r-g>55 and r-b>55 for r,g,b in colors(stream))>200, "Missing browser burst"
    assert sum(r>g+15 and r>b+15 and g<107 and r<175 for r,g,b in colors(plume))>plume.width*plume.height*.36, "Missing burst spray"
    assert sum(r>245 and g>166 and b<169 for r,g,b in colors(mouth))>mouth.width*mouth.height*.13, "Missing tracer flash"
    # The two-metre layer lights both sides of the view and the ground.
    # Check each side separately, keeping clear of the HUD and weapon.
    def red_fraction(frame,box):
        area=region(frame,box)
        return sum(r>g+57 and r>b+54 for r,g,b in colors(area))/(area.width*area.height)
    for host in ("check","web"):
        crossing=read(f"{host}-crossing")
        plant=read(f"{host}-plant")
        for box in ((.10,.18,.35,.57),(.65,.18,.90,.57),(.19,.60,.71,.83)):
            assert red_fraction(crossing,box)>.18, f"Missing red shield layer in {host}"
            assert red_fraction(plant,box)<.05, f"Shield glow followed player in {host}"
        pixels=region(plant,(.3,.15,.7,.98))
        assert sum(r>190 and g>120 and b<120 for r,g,b in colors(pixels))>180, f"Missing charge in {host}"
        # On the arming frame the camera still looks down at the charge.
        # Sample each of the seven countdown sectors away from the centre lamp.
        armed=read(f"{host}-armed")
        for x,y in ((.5,.732),(.564,.683),(.574,.586),(.531,.518),(.469,.518),(.426,.586),(.436,.683)):
            sector=region(armed,(x-.012,y-.016,x+.012,y+.016))
            lit=sum(r>190 and g>125 and b<156 for r,g,b in colors(sector))
            assert lit>sector.width*sector.height*.35, f"Unlit charge sector in {host} at {x},{y}"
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
    for x in (.28,.59):
        def spray_fraction(frame):
            area=region(frame,(x,.335,x+.12,.505))
            mud=sum(r>g+3 and r>b+4 and g<85 and r<140 for r,g,b in colors(area))
            return mud/(area.width*area.height)
        assert spray_fraction(landing)>.40, "Missing mud from heavy landing"
        assert max(map(spray_fraction,(approach,rut)))<.12, "Wreckage spray timing"
    # The far lip catches the sky and the inner wall falls into shadow.
    # Both changes outlast the spray.
    def light(frame,box):
        return ImageStat.Stat(region(frame,box)).mean[0]
    lip=(.41,.454,.49,.465)
    wall=(.49,.47,.54,.49)
    assert light(rut,lip)-light(approach,lip)>15 and light(approach,wall)-light(rut,wall)>15, \
        "Missing exposed soil after the plate bounced away"
    parked,crash=map(read,("check-parked","check-crash"))
    pod=(.335,.18,.59,.69)
    assert fireball(crash,pod)>fireball(parked,pod)+1500, "Missing fragment strike on the parked ship"
    print("Rendered transport, guards, disembarkation, hull strike, perforations, cabin smoke, open hatch, transport breakups, shield breakers, deflections and crossings, missile impacts, HUD, terrain, tracer, splash, charge, rising blast, crown, crater, broken spire, heavy impact, waiting ranks, blade draw, quick-cut deflection, parry, slow thrust and victory passed")


if __name__=="__main__":
    main()
