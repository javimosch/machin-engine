// ./build.sh web: the game runs in this page (web.src). Fixed steps of 20 ms, however fast the screen is.
(async()=>{
const old=$('s'),c=document.createElement('canvas');c.width=384;c.height=216;old.replaceWith(c);c.id='s';
const g=await program(),err=g.give('init',$('data').textContent);
if(err){$('i').textContent=err;document.body.classList.remove('touch');return}
let tap=0,said='';
window.send=extra=>{sentKeys=keys();tap|=sentKeys;                       // tap: also a key that is already up again counts for one step
 if(extra=='&new=1'){g.call('new');said=''}
 if(extra&&extra.startsWith('&demo='))g.call('demo',demo)};
const file=(name,s)=>{const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([s],{type:'text/plain'}));a.download=name;a.click()};
document.querySelector('a.b').onclick=e=>{e.preventDefault();file('run.rr',g.text('rec'))};
const pick=document.createElement('input');pick.type='file';pick.style.display='none';
const b=document.createElement('button');b.textContent='replay';b.onclick=()=>{pick.click();b.blur()};$('b').append(b,pick);
pick.onchange=async()=>{if(pick.files[0])said=g.give('replay',await pick.files[0].text());pick.value=''};

// index.html#test: the pilot plays the game at once and the page holds the recording, for starter/test.sh
if(location.hash=='#test'){
 g.call('demo',1);let n=0;while(n<6000&&!g.call('over')){g.call('step',0);n++}
 const r=g.text('rec'),p=document.createElement('pre');g.show(c);
 p.textContent=r+'\n# '+g.text('state')+'\n# '+g.give('replay',r);document.body.replaceChildren(p);return}

let last=performance.now(),owed=0,n=0,since=last,work=0;
function frame(now){requestAnimationFrame(frame);owed=Math.min(250,owed+now-last);last=now;if(owed<20)return;
 const t=performance.now();while(owed>=20){owed-=20;g.call('step',keys()|tap);tap=0}g.show(c);
 n++;work+=performance.now()-t;
 if(now-since>1000){$('i').textContent=`${Math.round(n*1000/(now-since))} fps, ${(work/n).toFixed(1)} ms | arrows or WASD, space jumps${said?' | '+said:''}`;n=work=0;since=now}}
requestAnimationFrame(frame)})();
