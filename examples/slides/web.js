// Next: right, space, enter, page down, a click or tap, a swipe to the left. Back: left, page up, a tap on the left quarter, a swipe to the right.
// F: full screen. The address keeps the slide: index.html#3
(async()=>{
const c=document.getElementById('s'),g=await program(),err=g.give('init',document.getElementById('data').textContent);
if(err){document.body.textContent=err;return}
if(location.hash=='#test'){let t='';for(let i=0;i<g.call('count');i++){g.call('go',i);g.show(c);t+=`slide ${i+1} ${g.text('hash')}\n`}
 const p=document.createElement('pre');p.textContent=t;document.body.replaceChildren(p);return}
let at=0;
const go=n=>{at=g.call('go',n);history.replaceState(null,'','#'+(at+1));g.show(c)};
const from=()=>go((parseInt(location.hash.slice(1))||1)-1);
addEventListener('hashchange',from);from();
addEventListener('keydown',e=>{if(e.ctrlKey||e.metaKey||e.altKey)return;const k=e.key;
 if(['ArrowRight','ArrowDown','PageDown',' ','Enter'].includes(k))go(at+1);else if(['ArrowLeft','ArrowUp','PageUp','Backspace'].includes(k))go(at-1);
 else if(k=='Home')go(0);else if(k=='End')go(g.call('count')-1);
 else if(k=='f'){document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen()}else return;e.preventDefault()});
let x0=0;
addEventListener('pointerdown',e=>x0=e.clientX);
addEventListener('pointerup',e=>{const d=e.clientX-x0;go(at+(Math.abs(d)>40?(d<0?1:-1):e.clientX<innerWidth/4?-1:1))});
let last=performance.now(),owed=0;
const frame=now=>{requestAnimationFrame(frame);owed=Math.min(250,owed+now-last);last=now;if(owed<20)return;
 while(owed>=20){owed-=20;g.call('step')}g.show(c)};
requestAnimationFrame(frame)})();
