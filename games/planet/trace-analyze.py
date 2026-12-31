import csv,sys,statistics as st
rows=list(csv.DictReader(open(sys.argv[1])))
for r in rows:
    for k in r: r[k]=float(r[k])
T=[r['total'] for r in rows]
def pct(a,p): a=sorted(a); return a[min(len(a)-1,int(len(a)*p/100))]
# only the desktop app measures the time between frames; `planet splat-trace` leaves the column at 0
L=[r.get("loop",0) for r in rows if r.get("loop",0)>0]
if L:
    print("WALL time between frames (ms): mean %.1f p99 %.1f max %.1f; stalls >50 ms: %d, >100 ms: %d"%(st.mean(L)/1000,pct(L,99)/1000,max(L)/1000,sum(1 for x in L if x>50000),sum(1 for x in L if x>100000)))
    for r in sorted(rows,key=lambda r:-r["loop"])[:5]:
        print("   wall %7.1f ms at frame %d (measured phases %5.1f ms, flush_us %d, agl %.0f)"%(r["loop"]/1000,r["frame"],r["total"]/1000,r["flush_us"],r["agl_m"]))
print("frames",len(rows),"total ms: mean %.1f p50 %.1f p90 %.1f p99 %.1f max %.1f"%(st.mean(T)/1000,pct(T,50)/1000,pct(T,90)/1000,pct(T,99)/1000,max(T)/1000))
ph="plan trees fill haze draw merge holes shade copy blit".split()
print("mean ms per phase:",{p:round(st.mean(r[p] for r in rows)/1000,2) for p in ph})
# by segment of 190 frames (height)
print("seg  agl_m   speed   mean  p99   max   | mean new bricks | fill mean | plan mean | draw mean")
for sg in range(0,6):
    rs=[r for r in rows if r['frame']//190==sg]
    if not rs: continue
    t=[r['total'] for r in rs]
    print("%d  %6.0f %7.0f %6.1f %6.1f %6.1f | %6.1f | %6.1f | %6.1f | %6.1f"%(sg,st.mean(r['agl_m'] for r in rs),st.mean(r['speed_mps'] for r in rs),st.mean(t)/1000,pct(t,99)/1000,max(t)/1000,st.mean(r['bricks_new'] for r in rs),st.mean(r['fill'] for r in rs)/1000,st.mean(r['plan'] for r in rs)/1000,st.mean(r['draw'] for r in rs)/1000))
print("top 8 frames:")
for r in sorted(rows,key=lambda r:-r['total'])[:8]:
    print(" frame %4d total %6.1f ms | plan %5.1f trees %5.1f fill %6.1f haze %4.1f draw %5.1f merge %4.1f holes %4.1f shade %5.1f copy %4.1f | new bricks %3d new trees %4d deferred %d agl %6.0f"%(r['frame'],r['total']/1000,r['plan']/1000,r['trees']/1000,r['fill']/1000,r['haze']/1000,r['draw']/1000,r['merge']/1000,r['holes']/1000,r['shade']/1000,r['copy']/1000,r['bricks_new'],r['tree_cells_new'],r['deferred'],r['agl_m']))
import math
# correlation of total with new bricks
xs=[r['bricks_new'] for r in rows]; ys=T
mx,my=st.mean(xs),st.mean(ys)
c=sum((x-mx)*(y-my) for x,y in zip(xs,ys))/math.sqrt(sum((x-mx)**2 for x in xs)*sum((y-my)**2 for y in ys)+1e-9)
print("corr(total, new bricks) = %.2f ; frames over 50ms: %d, of which with new bricks>0: %d"%(c,sum(1 for t in T if t>50000),sum(1 for r in rows if r['total']>50000 and r['bricks_new']>0)))
