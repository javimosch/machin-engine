# one-off generator for alley.dec (decor has no loops); output is the source of truth, committed.
import random
R=random.Random(20)
O=(2000.0,2000.0)   # scene origin in world metres; scene x = wx-2000 (east), z = 2000-wy (north)
def at(x,z): return "at=%.2f,%.2f"%(O[0]+x,O[1]-z)
L=[]
L.append("# alley: a market lane in the neon-rain district. Local frame: x east, z north (from world %d,%d); lane half-width 2.4 m."%O)
L.append("world ../data/world\nseed 7\nstyle cyberpunk-night\ntime 22:30 day 12 season autumn\nclock 60\n")
L.append("asset smoke_a flipbook ../data/fx/smoke_a\nasset ped model ../data/glb/ped_coat.glb\nasset shop_a model ../data/glb/shop_a.glb\nasset shop_b model ../data/glb/shop_b.glb\n")
L.append("weather\n  at 19:30 clouds=0.8 rain=0.3 visibility=900\n  at 22:00 clouds=0.9 rain=0.6 visibility=450\n  at 02:00 clouds=0.7 rain=0.4 visibility=700\n")
L.append("preset pixel render_scale=0.25 filter=nearest budget.emitters=40 budget.crowd=40\n")
L.append("# hero camera: decor has no camera statement, so it is a prop (place is accepted by compose)")
L.append("place prop camera %s yaw=0 pitch=-1.2 h=1.5"%at(0.1,-1.8))
L.append("# explicit instances (decor spec section 4: place). compose lists them in skipped[] until decor implements place; eng-read reads them from this source.")
for s,name in ((-1,'L'),(1,'R')):
    z=-3.0; i=0
    while z<62:
        w=R.uniform(4.5,7.5); h=R.uniform(9,17); d=6.0; tone=R.randrange(6)
        L.append("place prop house %s yaw=0 size=%.1f,%.1f,%.1f tone=%d side=%s"%(at(s*(2.45+d/2),z+w/2),w,h,d,tone,name))
        # floors of lit windows are drawn by the reader from tone/size
        if R.random()<0.75 and z>14:
            L.append("place prop stall %s yaw=0 size=%.1f,2.3,1.6 tone=%d side=%s"%(at(s*1.55,z+w/2),min(w-0.6,3.6),R.randrange(6),name))
            if R.random()<0.7: L.append("place prop steam %s y=1.2 size=%.1f"%(at(s*1.45,z+w/2),R.uniform(1.2,2.0)))
            L.append("place prop crate %s yaw=%d size=0.5,0.45,0.5 tone=%d"%(at(s*1.9,z+0.4),R.randrange(90),R.randrange(6)))
            L.append("place prop stool %s"%at(s*0.95,z+w/2+R.uniform(-0.7,0.7)))
            L.append("place prop lantern %s y=2.55 col=%d"%(at(s*0.9,z+w/2),R.randrange(4)))
        vertical=R.random()<0.45
        hz=z+R.uniform(0.5,w-0.5)
        sz=(0.6,2.2) if vertical else (1.8,0.95)
        if hz>7.5: L.append("place prop sign %s y=%.1f size=%.1f,%.1f col=%d face=z"%(at(s*R.uniform(1.0,2.0),hz),R.uniform(3.6,5.6) if not vertical else R.uniform(4.2,6.4),sz[0],sz[1],R.randrange(5)))
        L.append("place prop sign %s y=%.1f size=%.1f,%.1f col=%d side=%s"%(at(s*2.38,z+R.uniform(0.5,w-0.5)),R.uniform(3.2,6.2),1.5,0.8,R.randrange(5),name))
        if R.random()<0.8: L.append("place prop neon %s y=%.1f len=%.1f col=%d"%(at(s*2.4,z+w/2),R.uniform(2.7,3.3),min(w-0.6,3.0),R.randrange(5)))
        z+=w+0.2; i+=1
# --- hero foreground composition (z 2..12): reference nb-crowd
H=[]
H.append("# hero set: left stall + tarp + crates, right noodle counter, bike with rider facing the camera, umbrella walkers")
H.append("place prop stall %s yaw=0 size=3.0,2.3,1.6 tone=1 side=L"%at(-1.55,4.6))
H.append("place prop tarp %s side=L w=3.6 y1=3.5 y2=2.1 tone=0"%at(-1.6,4.6))
H.append("place prop walker %s yaw=0 coat=1 umbrella=-1 speed=0.0 phase=0.0"%at(-2.05,4.6))
H.append("place prop crate %s yaw=20 size=0.5,0.45,0.5 tone=2"%at(-1.95,2.9))
H.append("place prop crate %s yaw=-10 size=0.5,0.45,0.5 tone=3"%at(-1.9,3.5))
H.append("place prop crate %s yaw=35 size=0.5,0.45,0.5 tone=4"%at(-1.95,3.15))
H.append("place prop lantern %s y=2.4 col=0"%at(-0.9,4.6))
H.append("place prop stall %s yaw=0 size=3.2,2.3,1.6 tone=2 side=R"%at(1.55,7.4))
H.append("place prop tarp %s side=R w=3.8 y1=3.4 y2=2.0 tone=1"%at(1.6,7.4))
H.append("place prop walker %s yaw=0 coat=4 umbrella=-1 speed=0.0 phase=0.0"%at(2.0,7.2))
H.append("place prop steam %s y=1.1 size=2.0"%at(1.5,6.7))
H.append("place prop steam %s y=1.3 size=2.4"%at(1.4,8.0))
H.append("place prop lantern %s y=2.3 col=1"%at(0.85,7.4))
H.append("place prop lantern %s y=2.5 col=3"%at(0.9,5.6))
for zz in (6.1,7.0,8.1):
    H.append("place prop stool %s"%at(0.95,zz))
H.append("place prop bike %s yaw=180 speed=1.25"%at(-0.55,9.8))
for z0,s0 in ((3.5,-1),(6.0,1),(9.5,-1),(11,1),(15,1)):
    H.append("place prop ac %s y=%.1f side=%s"%(at(s0*2.3,z0),R.uniform(4.2,7.5),'L' if s0<0 else 'R'))
for z0 in (2.2,5.3,8.9,12.4):
    H.append("place prop pipe %s side=%s h=9"%(at(-2.33,z0),'L'))
    H.append("place prop pipe %s side=%s h=9"%(at(2.33,z0+1.4),'R'))
for bz,bs in ((2.6,1),(11.8,-1),(16.5,1)):
    H.append("place prop barrel %s"%at(bs*1.9,bz))
L.extend(H)
# pignon shophouses (place prop glb ... model=shop_a|shop_b) are kept out of the default alley: ~half the static triangles, invisible from the lane
for hz in (3.2,5.4,8.0,11.0):
    L.append("place prop wire %s y=%.1f sag=%.2f"%(at(0,hz),R.uniform(3.6,4.4),R.uniform(0.25,0.5)))
for k in range(9):
    z=2+k*7+R.uniform(-1.5,1.5)
    L.append("place prop wire %s y=%.1f sag=%.2f"%(at(0,z),R.uniform(6.0,9.0),R.uniform(0.3,0.7)))
# pedestrians in three lanes (x metres): same speed per lane, spacing = span/n, so nobody overlaps at any tick
SPAN=80.0
def lane(x,dirn,n,z0,umb_p,tag,spd=1.3):
    for i in range(n):
        zz=-3.0+((z0+3.0+i*SPAN/n)%SPAN)
        umb=R.randrange(6) if R.random()<umb_p else -1
        L.append("place prop walker %s yaw=%d coat=%d umbrella=%d speed=%.2f phase=%.2f"%(at(x,zz),dirn,R.randrange(6),umb,spd,R.random()))
lane(-0.55,180,8,9.8+SPAN/16,0.8,'L',1.25)    # toward the camera, with the bike in between
lane(0.55,0,8,6.0,0.8,'R',1.45)               # away
lane(0.0,180,4,12.0,0.0,'C',1.0)
open('games/alley/alley.dec','w').write("\n".join(L)+"\n")
print(len(L),"lines")
