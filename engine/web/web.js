// web build, the page's side of engine/web/web.src. pack.sh puts WASM (base64) and the text file (id="data") into the page.
const big=v=>typeof v=='number'?BigInt(v):v;
async function program(){
 let mem;
 // the program was compiled for a system with files; here it gets none, and what it prints goes to the console
 const wasi={environ_sizes_get:(n,b)=>{const d=new DataView(mem.buffer);d.setUint32(n,0,true);d.setUint32(b,0,true);return 0},environ_get:()=>0,
  proc_exit:c=>{throw Error('the program stopped, code '+c)},
  fd_write:(fd,v,n,out)=>{const d=new DataView(mem.buffer);let t=0,s='';for(let i=0;i<n;i++){const p=d.getUint32(v+i*8,true),l=d.getUint32(v+i*8+4,true);
   s+=new TextDecoder().decode(new Uint8Array(mem.buffer,p,l));t+=l}d.setUint32(out,t,true);if(s.trim())console.log(s);return 0}};
 const no=()=>8;                                             // 8: no such file
 const bytes=Uint8Array.from(atob(WASM),c=>c.charCodeAt(0));
 const {instance}=await WebAssembly.instantiate(bytes,{wasi_snapshot_preview1:new Proxy(wasi,{get:(o,k)=>o[k]||no})});
 const x=instance.exports;mem=x.memory;x._initialize();
 const text=p=>{const u=new Uint8Array(mem.buffer),a=Number(p);return new TextDecoder().decode(u.subarray(a,u.indexOf(0,a)))};
 return{
  call:(f,...a)=>Number(x['web_'+f](...a.map(big))),         // machin's integers are BigInt here
  text:(f,...a)=>text(x['web_'+f](...a.map(big))),
  give(f,s){const b=new TextEncoder().encode(s),p=x.web_alloc(BigInt(b.length+1));new Uint8Array(mem.buffer).set([...b,0],Number(p));
   const r=text(x['web_'+f](p));x.web_free(p);return r},
  put(f,u,...a){const p=x.web_alloc(BigInt(u.length));new Uint8Array(mem.buffer).set(u,Number(p));return Number(x['web_'+f](p,...a.map(big)))},   // bytes, the program keeps them
  bytes(p,n){return new Uint8ClampedArray(mem.buffer,p,n)},
  show(canvas){const p=Number(x.web_frame()),c=canvas.getContext('2d');
   c.putImageData(new ImageData(new Uint8ClampedArray(mem.buffer,p,canvas.width*canvas.height*4),canvas.width,canvas.height),0,0)}}}
