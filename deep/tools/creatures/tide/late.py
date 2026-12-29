"""LATER. Map mineral deposition and hook wear onto the existing fitted cloth and cuticle."""
from pathlib import Path
import json
import numpy as np
from shift import unit, ramp, Y
from colony import amber_guard, lit_vertices

path=Path("game/models/creatures/host.looks.json")


def assign():
    data=json.loads(path.read_text())
    regular={r["name"]:r for r in data["looks"] if r["name"].isdigit()}
    data["looks"]=[r for r in data["looks"] if "trade" not in r.get("parts",{})]
    # Slots are numbered by kind after co-op scaling. Append the new choices
    # at zero weight, leaving the old indices, rolls and persistent names alone.
    routes=[("topside","RigFight","storm",[[10,3],[8,4],[2]]),
            ("l5_engine","FightSeparator","stamp",[[5,4,8,3,2],[6,1]]),
            ("l5_engine","FightSeparatorBack","stamp",[[8,4,5,2],[6,3,10]])]
    fixed=data["fixed"]
    fixed["topside"]={"Play/RigFight/Host0":"storm5"}
    fixed["l5_engine"]={}
    for level,zone,trade,waves in routes:
        for n,crew in enumerate(waves,1):
            for i,cut in enumerate(crew,1):
                fixed[level][f"Play/{zone}/wave/{n}/{i}"]=trade+str(cut)
    labels=sorted(set(fixed["topside"].values())|set(fixed["l5_engine"].values()))
    for name in labels:
        cut=name[5:]
        row=regular[cut]
        data["looks"].append(dict(row,name=name,weight=0,model="miner_"+name,
            parts=dict(row["parts"],cut=cut,trade=name[:5])))
    # Preserve the formatting of the original hand-written placement table.
    old=path.read_text()
    prefix=old.split(',\n\t\t"topside":')[0].split('\n\t},\n\t"looks":')[0]
    for level in ("topside","l5_engine"):
        lines=[f'\t\t\t"{key}": "{value}"' for key,value in fixed[level].items()]
        prefix+=',\n\t\t"'+level+'": {\n'+',\n'.join(lines)+'\n\t\t}'
    rows=[json.dumps(r,separators=(",",":")).replace(',"parts"',',\n\t\t "parts"') for r in data["looks"]]
    path.write_text(prefix+'\n\t},\n\t"looks": [\n\t\t'+',\n\t\t'.join(rows)+'\n\t]\n}\n')
    assert data==json.loads(path.read_text())
    print(*labels)


def salt_denim(kit):
    """Sun-bleached canvas and oil drawn down the legs. Change only vertex dye."""
    suit = kit.base["suit"]
    x, y, z = suit["v"].T
    # Leave the belt, the wound, and the boot tops in the original materials.
    belt = ramp(.978, 1.022, z) * ramp(1.141, 1.088, z)
    wound = np.exp(-((x+.085)/.07)**4-((z-1.255)/.094)**4) * ramp(.052, .079, y)
    cloth = ramp(.147, .265, z) * ramp(1.605, 1.555, z) * (1-belt) * (1-wound)
    # A slight change of blue along the warp. The surface shader divides
    # by a minimum value of .14 in linear light. Keep the worn dye below it.
    leg = ramp(1.04, .967, z)
    warp = .007*np.sin(32*x+19*y) + .005*np.cos(28*z+83*x)
    fade = .024*ramp(.041, .125, abs(x)) + .017*ramp(.041, .104, y)
    dye = (.249 + fade + warp + .016*leg)[:, None] * [1., 1.025, 1.035]
    # Fingers slide in from the outer seam. A longer, thinner dribble runs
    # from each pocket, with one side rubbed further down than the other.
    front = ramp(-.021, .067, y)
    path = abs(x) - .125 - (.866-z)*.075 + .009*np.sin(13*z+23*y)
    path += .012*np.sign(x) + .004*np.cos(17*z+36*y)
    palm = np.exp(-(path/np.where(path>0, .024, .048))**2)
    fingers = np.exp(-((path+.046)/.012)**2) + .81*np.exp(-((path-.038)/.014)**2)
    trail = front*ramp(.976, .872, z)*ramp(.43, .717, z+.048*np.sign(x))
    rub = trail*(.70*palm+.41*fingers)
    hem = ramp(.425, .225, z+warp+.025*np.sin(73*x+3*z))
    dye *= 1 - (.29*rub+.31*hem)[:, None]
    dye += rub[:, None]*[.014, -.004, -.022]
    suit["rgb"] += cloth[:, None]*(dye-suit["rgb"])
    # The bottom four percent of retain grades the common soot texture.
    # Wipe the thighs and leave the accumulation low around the hems.
    retain = .014*(1-leg) + .29*hem
    suit["retain"] += cloth*(retain-suit["retain"])
    # The bib is a separate six by eleven panel on the first cloth swatch.
    for panel in kit.parts["body"]:
        uv = panel["uv"]
        if len(uv) == 66 and uv[:, 0].min() > .965 and uv[:, 1].max() < .125:
            rgb = panel["rgb"]
            rgb[:] = rgb.mean(axis=1, keepdims=True)*[.93, .955, .97]


def wear(kit,trade):
    # Artist weights are data on the existing vertices. There is no mesh
    # overlay. Both outfits use the original tongue, hooks, shell and clothes.
    sea=trade=="storm"
    if sea:
        salt_denim(kit)
    for group,pieces in kit.parts.items():
        for a in pieces:
            p=a["v"]
            x,y,z=p.copy().T
            drift=.013*np.cos(z*55+4*np.sin(x*27))+.011*np.sin(61*x-38*z+2*np.cos(y*73))
            tide=.18*np.sin(x*90-z*22)+.23*np.cos(z*167+y*59)+.18*np.sin(127*y+x*74-z*57)
            side=ramp(.057,-.074,x+drift)*ramp(.87,1.061,z+drift)
            band=ramp(1.175,1.126,z)*ramp(.865,1.023,z)
            neck=ramp(1.407,1.55,z)*ramp(1.641,1.54,z)
            shell=a is kit.base["leaves"]
            claw=a is kit.base["claws"]
            back=a is kit.base["back"]
            sleeve=a is kit.base["suit"]
            coat=group=="body" and not sleeve
            face=ramp(.113,.078,abs(x))*ramp(.024,.069,y)*ramp(1.551,1.607,z)*ramp(1.77,1.735,z)
            displacement=np.zeros_like(p)
            if sea:
                # Salt grows in shelves around the lee sleeve and down a
                # pulled seam. The lower edges and the bending side stay dark.
                # Salt forms long narrow runnels below the brow and the
                # collar. Brow and outer edge get the most direct spray.
                runs=np.sin(125*x+10*z+np.cos(47*y+10*z))+.6*np.cos(81*x-7*z+2*y)
                brow=ramp(1.614,1.675,z)*ramp(1.762,1.70,z)
                crust=side*(.654+.27*tide+.118*runs+.206*brow)
                crust*=1-.76*ramp(.33,.44,abs(x))
                if shell:
                    crust=.68+.39*tide+.13*np.sin(125*x+46*y)
                elif group=="arm_hook":
                    crust=.055+.09*tide
                elif not back:
                    grain=(.68+.33*tide+.12*np.sin(125*x+96*y+72*z))
                    bump=grain*side
                    # Thickest at the windward shoulder. Expose old canvas
                    # between bands rather than moving a whole arm sideways.
                    hinge=1-.85*np.exp(-((z-1.209+drift)/.019)**2)
                    shoulder=ramp(1.14,1.35,z)*ramp(1.59,1.468,z)*ramp(-.054,-.168,x)
                    edge=ramp(-.165,-.278,x)*shoulder
                    crust+=.21*edge
                    size=(.009+.013*brow+.033*edge)*hinge*bump
                    if not claw:
                        displacement[:,0]-=size*ramp(-.064,-.178,x)
                        displacement[:,1]+=size*.59*np.tanh(20*y)
                        displacement[:,2]+=size*(.34*shoulder+.29*tide)
                    if sleeve:
                        # Lift a torn return along the existing collar, up to a
                        # hand above the tip of the shoulder on the lee side.
                        edge=ramp(1.395,1.487,z)*ramp(1.555,1.501,z)
                        edge*=ramp(.22,.147,abs(x))*ramp(-.012,-.10,x)*ramp(.108,.009,y)
                        edge*=.78+.22*np.sin(90*x+37*y)-.53*np.exp(-((x+.127)/.012)**2)
                        displacement[:,2]+=.072*edge
                        crust=np.maximum(crust,.97*edge)
                    crust*=hinge
                    if coat:
                        crust=np.maximum(crust,.68*neck)
                if back:
                    crust*=.61
                crust*=1-.85*face
            else:
                # The shoes pressed out the mobile shoulder lip and left a
                # dark fissure running the length of the loaded forearm.
                # A thin veil of powder catches in the canvas and the knee
                # folds. The boot, wet lower shin, face and eyes show through.
                knee=ramp(.327,.465,z)*ramp(.648,.51,z)*ramp(.01,.085,y)
                crust=(.44+.24*tide+.08*np.cos(7*z+14*y)+.07*band)*ramp(.055,.395,z)
                crust+=.32*knee
                if group=="head":
                    crust*=.54
                crust*=1-.78*face
                if claw:
                    tip=ramp(1.45,1.696,z)*ramp(.087,.215,abs(x))
                    displacement[:,2]-=.061*tip
                    displacement[:,0]+=.039*np.sign(x)*tip
                if back:
                    dorsal=ramp(-.249,-.329,y)
                    displacement[:,1]+=.042*dorsal
                    displacement[:,2]-=.055*dorsal
                if a is kit.base["swing"]:
                    d=unit(np.array([.30,.26,-.92]))
                    u=unit(np.cross(d,Y))
                    v=np.cross(u,d)
                    q=p-[.347,-.013,1.216]
                    length=q@d
                    slot=q@u+.014*np.sin(44*length)+.003*np.cos(111*length)
                    grip=ramp(-.035,.052,length)*ramp(.42,.32,length)
                    split=ramp(.032,.002,abs(slot))
                    displacement+=grip[:,None]*(u*.054*np.tanh(slot[:,None]*26)-v*.025*split[:,None])
                    crust=np.maximum(.97*grip,.71*crust)*(1-.94*split)
                    a["rgb"]*=1-.68*(split*grip)[:,None]
                if sleeve:
                    shin=ramp(.025,.074,x)*ramp(.087,.17,z)*ramp(.495,.378,z)
                    turns=np.sin(z*84+2.36*np.arctan2(y+.016,x-.119)+.36*np.cos(48*y))
                    displacement+=unit(np.stack([x-.119,y+.016,0*z],1))*((.027+.022*turns)*shin)[:,None]
                    crust=np.maximum(crust,shin*(.69+.31*turns))
                    shoulder=ramp(1.34,1.474,z)*ramp(1.596,1.485,z)*ramp(.063,.182,abs(x))
                    displacement[:,0]+=.043*np.sign(x)*shoulder
                    displacement[:,2]-=.049*shoulder
            if shell:
                tip=ramp(.149,.301,x)
                notch=np.maximum(0.,np.sin(79*y+53*z))**6
                displacement[:,0]+=tip*((.036 if sea else .066)-.031*notch)
                displacement[:,2]-=tip*(.021 if sea else .041)
                if not sea:
                    displacement[:,1]+=.036*np.sin(15*y+.63)*tip
                    crust=.68+.24*tip+.30*tide-.30*notch
                else:
                    crust-=.31*notch
            if group!="body":
                lock=lit_vertices(a)
                if back:
                    lock|=amber_guard()
                displacement[lock]=0
                crust[lock]=0
            displacement*=np.minimum(1,.077/np.maximum(1.e-7,np.linalg.norm(displacement,axis=1)))[:,None]
            p+=displacement
            value=np.clip(crust,0,1)
            if sea:
                # Transport this direction on the mesh so the trickles follow
                # the sleeve even when the elbow folds. The second component
                # is negative to distinguish it from the positive ore dose.
                track=.61+x+.19*y+.004*np.sin(19*z+.8*np.cos(23*y))+.013*z
                assert track.min()>.01
                if group=="body":
                    # Oxide washed down from the fastener on the bib and
                    # the left return of the belt catch.
                    front=ramp(.059,.106,y)
                    for px,h in [(-.081,1.385),(-.023,1.049)]:
                        drip=np.exp(-((x-px+.004*np.cos(27*z))/.019)**2)
                        drip*=front*ramp(h-.117,h-.04,z)*ramp(h+.018,h-.008,z)
                        a["rgb"]*=1-drip[:,None]*[.03,.42,.71]
                        a["rgb"]+=drip[:,None]*[.26,.067,0.]
                        value*=1-.48*drip
                a["mineral"]=np.stack([value,-track],1)
            else:
                a["mineral"]=np.stack([0*value,value],1)


if __name__=="__main__":
    assign()
