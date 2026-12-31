// cpumesh: the page. No WebGL: workers draw bands of rows into plain memory, a 2D canvas shows them.
// ?w=844&h=390&n=2&tri=30000&workers=1 sets the start (n: people, tri: the packed model with the nearest number of triangles each); window.cpumesh.shot(ms) and .bench(n) are for the measuring script.
const code=[...document.scripts].find(s=>s.textContent.startsWith('const WASM=')).textContent;
const body=`${code}\nconst big=v=>typeof v=='number'?BigInt(v):v;\n${program}
let g;onmessage=async({data:d})=>{try{
 if(d.model){g=await program();postMessage({ready:g.put('model',d.model,d.model.length)});return}
 const t=performance.now(),n=g.call('draw',d.w,d.h,d.y0,d.y1,d.ms,d.people),ms=performance.now()-t;
 const px=g.bytes(g.call('frame')+d.y0*d.w*4,(d.y1-d.y0)*d.w*4).slice();
 postMessage({px,y0:d.y0,y1:d.y1,ms,n},[px.buffer])}catch(e){postMessage({error:String(e)})}}`;
const el=i=>document.getElementById(i),ask=new URLSearchParams(location.search),view=el('view'),pen=view.getContext('2d',{alpha:false});
const models=el('data').textContent.trim().split('\n').map(s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0)));
const tris=models.map(m=>new DataView(m.buffer).getUint32(8,true)),nearest=t=>tris.reduce((b,x,i)=>Math.abs(x-t)<Math.abs(tris[b]-t)?i:b,0);
const url=URL.createObjectURL(new Blob([body],{type:'text/javascript'}));
let team=[],W=+ask.get('w')||844,H=+ask.get('h')||390,people=Math.min(8,Math.max(1,+ask.get('n')||2)),which=ask.has('tri')?nearest(+ask.get('tri')):0;
const say=(w,m)=>new Promise((ok,no)=>{w.onmessage=e=>e.data.error?no(Error(e.data.error)):ok(e.data);w.onerror=e=>no(Error(e.message));w.postMessage(m)});
async function crew(n){
 while(team.length>n)team.pop().terminate();
 const more=[];while(team.length+more.length<n)more.push(new Worker(url));
 const r=await Promise.all(more.map(w=>say(w,{model:models[which]})));
 if(r.some(d=>!d.ready))throw Error('the model is not readable');
 team.push(...more)}
async function picture(ms,hash){
 const t=performance.now(),n=team.length;
 if(view.width!=W||view.height!=H){view.width=W;view.height=H}
 const r=await Promise.all(team.map((w,i)=>say(w,{w:W,h:H,y0:Math.floor(H*i/n),y1:Math.floor(H*(i+1)/n),ms,people})));
 for(const d of r)pen.putImageData(new ImageData(d.px,W,d.y1-d.y0),0,d.y0);
 return{draw:Math.max(...r.map(d=>d.ms)),all:performance.now()-t,triangles:r[0].n,hash:hash?sum():''}}
function sum(){                                             // of the canvas, the same as pic_hash in draw.src
 let h=14695981;for(const c of new Uint32Array(pen.getImageData(0,0,W,H).data.buffer))h=Math.imul(h^c&0xffffff,16777619)>>>0;
 return [...h.toString(16).padStart(8,'0')].reverse().join('')}   // hex8 writes the lowest digit first
let run=true;
async function loop(){
 const start=performance.now(),past=[];                      // the last 60 pictures: when, ms to draw, ms until shown
 let told=start;
 while(run){
  await new Promise(requestAnimationFrame);
  const now=performance.now(),d=await picture(Math.floor(now-start));
  past.push([now,d.draw,d.all]);if(past.length>61)past.shift();
  if(now-told>500&&past.length>2){told=now;
   const n=past.length,m=i=>(past.reduce((a,p)=>a+p[i],0)/n).toFixed(1),fps=(n-1)*1000/(past[n-1][0]-past[0][0]);
   el('fps').textContent=`${fps.toFixed(0)} fps | draw ${m(1)} ms, with display ${m(2)} ms | ${W}x${H}, ${d.triangles} triangles`}}}
let busy=Promise.resolve();
window.cpumesh={
 set:async o=>{run=false;await busy;({w:W=W,h:H=H,people=people}=o);const i=o.tri?nearest(o.tri):which,n=o.workers||team.length;if(i!=which){which=i;await crew(0)}await crew(n)},
 shot:ms=>picture(ms,true),
 bench:async n=>{const a=[],b=[];for(let i=0;i<n;i++){const d=await picture(i*33);a.push(d.draw);b.push(d.all)}
  const m=x=>x.sort((p,q)=>p-q);m(a);m(b);return{draw:a[n>>1],draw95:a[Math.floor(n*.95)],all:b[n>>1],all95:b[Math.floor(n*.95)]}}};
const go=()=>{run=true;busy=loop().catch(e=>el('fps').textContent=e.message)};
el('size').onchange=e=>{[W,H]=e.target.value.split('x').map(Number)};
el('people').onchange=e=>people=+e.target.value;
tris.forEach((t,i)=>el('tri').add(new Option(`${t} triangles each`,i)));
const again=async()=>{run=false;await busy;which=+el('tri').value;await crew(0);await crew(+el('cores').value);go()};
el('cores').onchange=el('tri').onchange=again;
const W0=+ask.get('workers')||1;
for(const [i,v] of [['size',W+'x'+H],['people',people],['tri',which],['cores',W0]]){
 if(![...el(i).options].some(q=>q.value==v))el(i).add(new Option(v+(i=='size'?'':' '+(i=='cores'?'workers':'people')),v));el(i).value=v}
crew(W0).then(()=>{document.title='Meshes on the processor';window.cpumesh.ready=true;go()},e=>el('fps').textContent=e.message);
