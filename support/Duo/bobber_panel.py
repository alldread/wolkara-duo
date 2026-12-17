"""Package the owner's existing Bobber presentation. No PC controls or server code."""
from pathlib import Path
import sys, base64

source, icon, output = map(Path, sys.argv[1:])
page = source.read_text()
def section(start, end):
    a = page.index(start)
    return page[a:page.index(end, a)]

css = section('<style>', '</style>')
cast = section('<button id="cast"', '</button>') + '</button>'
paint = section('const $ = id', '// ================= level:')
effects = section('function edgeGlow(', '// ================= messages from the PC')
art = 'data:image/png;base64,' + base64.b64encode(icon.read_bytes()).decode()
html = '''<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data: https://wow.zamimg.com; style-src 'unsafe-inline'; script-src 'unsafe-inline'">
''' + css + '''
html,body{background:transparent;overflow:hidden;color:#faf0d2}
body{padding:0;display:block;font-family:-apple-system}
#record{display:flex;align-items:center;gap:14px;position:absolute;inset:0 0 auto;height:22%;padding:6px 15px;
 background:linear-gradient(120deg,#0e2534f7,#07111df7);border:1px solid #7c735d;border-radius:12px}
#record strong{font:700 17px Georgia;color:#ffdb84;display:block}
#record span#total{font-size:13px;color:#bfd1e0;font-variant-numeric:tabular-nums}
#record .heading{flex:none;line-height:1.6}
#haul{flex:auto;gap:9px;padding:6px 1px;align-items:center}
#haul .slot{width:clamp(36px,13vh,56px);height:clamp(36px,13vh,56px);border-radius:7px}
#haul .c{font-size:16px}
#haul .empty{white-space:normal;color:#bbccde}
.big,#cast{position:absolute;top:26%;width:48.8%;height:60%;min-height:0;gap:6px;
 background:radial-gradient(ellipse at 50% 35%,#307e8d 0,#124052 36%,#071522 78%);border-radius:18px;
 border:2px solid #dab677;box-shadow:inset 0 0 0 3px #0c141d,inset 0 0 0 4px #b791565c,0 3px 4px #0008}
#cast{left:0}#reel{right:0;border-color:#8bbacb;background:radial-gradient(ellipse at 50% 35%,#376484,#112e49 43%,#07121e 81%)}
.big:before,.big:after{position:absolute;content:'';height:18%;width:80%;border:1px solid #b1eaff40;
 top:44%;border-radius:50%;pointer-events:none}
.big:after{height:13%;width:62%;top:46%;border-color:#b1eaff78}
.big .t{letter-spacing:.4px;font:700 clamp(20px,7vh,32px) Georgia;color:#ffdf95}
.big small{color:#c6d9e0;font:500 clamp(12px,3.8vh,16px) -apple-system}
.big .icon,.big .icon .bob,#reel svg{width:clamp(48px,27vh,116px);height:clamp(48px,27vh,116px)}
#reel .t{color:#d7f3ff}
#reel svg{filter:drop-shadow(1px 4px 5px #000a)}
.big .icon,#reel svg,.big .t,.big small{position:relative;z-index:1}
#cast .edge,#cast .water{border-radius:17px}
#cast[data-state=ready]{border-color:#eac37c}
#cast[data-state=ready] .glow{opacity:.5}
#cast[data-state=casting] + #reel{border-color:#fce2a6;box-shadow:0 0 14px #74d4f95e}
#caption{position:absolute;inset:auto 0 0;height:13%;display:flex;align-items:center;justify-content:center;font-size:14px;color:#d7e3eb;
 gap:10px;text-shadow:1px 1px 3px black}
#caption b{color:#ffdf95}
#caption img{height:30px;width:30px;border:1px solid #c39e64;border-radius:4px}
.catch .cname{white-space:normal;overflow-wrap:anywhere}
.cover .catch .row{flex-direction:column;padding:6px 8px;gap:5px;min-width:90%;background:#061627ed}
.cover .catch{bottom:10px}
.cover .catch .cname{font-size:14px;text-align:center}
.cover .big,.cover #cast{top:47%;width:34%;height:50%;gap:1px}
.cover .big .icon,.cover .big .icon .bob,.cover #reel svg{width:21vh;height:21vh}
.cover .big .t{font-size:6.3vh}
.cover #caption{inset:auto 35% 4%;height:auto;font-size:12px;line-height:1.4;text-align:center;
 border-radius:8px;background:#07121edd;padding:6px;display:block}
.cover #caption img{display:none}
.cover #record{height:19%}
.cover #haul .slot{width:11vh;height:11vh}
@media(max-height:275px){.big small{display:none} #caption{font-size:11px} #record .heading strong{font-size:14px}}
</style></head><body>
<div id="record"><div class="heading"><strong>Bobber</strong><span id="total">PC haul</span></div>
<div class="haul" id="haul"><span class="empty">New Duo catches appear in the game</span></div></div>
''' + cast.replace('mouse 4','Fishing').replace('https://wow.zamimg.com/images/wow/icons/large/trade_fishing.jpg',art) + '''
<button class="big" id="reel">
<svg viewBox="0 0 110 110"><defs>
<linearGradient id="metal" x1="0" y1="0" x2=".8" y2="1"><stop stop-color="#ffeeaa"/><stop offset=".48" stop-color="#bc8546"/><stop offset=".65" stop-color="#fff5ba"/><stop offset="1" stop-color="#b67b35"/></linearGradient>
<radialGradient id="night"><stop stop-color="#235879"/><stop offset="1" stop-color="#061627"/></radialGradient></defs>
<circle cx="55" cy="55" r="51" fill="url(#night)" stroke="url(#metal)" stroke-width="3"/>
<circle cx="55" cy="55" r="46" fill="none" stroke="#9fc6d84d"/>
<path d="M62 5q-12 7-7 19" fill="none" stroke="#efdfcc" stroke-width="2"/>
<g fill="none" stroke="url(#metal)" stroke-width="7"><circle cx="56" cy="30" r="7"/>
<path d="M56 37v30C56 94 88 89 83 61" stroke-linecap="round"/></g>
<path d="M81 49l-9 20 11-5 9 3z" fill="url(#metal)"/>
<path d="M53 42l-12 8M53 47l-12 8M53 52l-12 8" stroke="#e87754" stroke-width="4" stroke-linecap="round"/>
<path d="M56 39v30q0 18 16 15" fill="none" stroke="#fff4cf" stroke-width="1.5"/>
</svg><span class="t">Reel In</span><small>Interact · Mouse 5</small></button>
<div id="caption">Reel in when you hear the splash</div>
<script>
''' + paint + '''
const ICON_URL=document.querySelector('.official').src;
let castState='ready',castTimer;
const st={fish:0};
function setCast(state){
  clearTimeout(castTimer);hideCatch();castState=state;
  const b=$('cast');b.dataset.state=state;b.classList.remove('rippling','plunge');
  const fill=$('castFill');fill.style.transition='none';fill.style.transform='scaleX(1)';
  $('castLabel').textContent=state==='casting'?'Casting…':'Cast';
  $('castHint').textContent=state==='casting'?'Listen for the splash':'Fishing';
  if(state==='casting'){
    Water.settle();void fill.offsetWidth;fill.style.transition='transform 30s linear';fill.style.transform='scaleX(0)';
    castTimer=setTimeout(()=>setCast('ready'),30000);
  } else if(state==='bite'){
    const r=Water.ripple();b.classList.add(r.icon?'rippling':'plunge');edgeGlow('#bfe6ee','pulse');
    $('castLabel').textContent='Reeling…';$('castHint').textContent='';
    castTimer=setTimeout(()=>setCast('ready'),1450);
  } else Water.settle();
}
''' + effects + '''
let signature='';
function render(s) {
  const items=(s.haul||[]).filter(h=>typeof h.n==='string' && Number.isInteger(h.c));
  $('total').textContent='PC haul · '+(s.caught||0);
  const next=JSON.stringify(items);if(signature===next)return;signature=next;
  if(!items.length)return;
  const box=$('haul');box.replaceChildren();
  for(const h of items){
    const el=document.createElement('div');el.className='slot';el.style.borderColor=QUAL[h.q]||'white';
    el.innerHTML=iconHtml(h.i)+'<span class="c">'+h.c+'</span>';
    el.onclick=()=>{caption(h);if(castState==='ready')showCatch({q:h.q,item:h.n,icon:h.i},false)};
    box.appendChild(el);
  }
  caption(items[0]);
}
function landed(m){
  if(castState!=='ready')return;
  showCatch(m,m.up);edgeGlow(QUAL_HEX[m.q]||'#eddeb9','sweep');
  caption({n:m.item,c:m.count||1,i:m.icon});
}
function caption(h){
  const cap=$('caption');cap.innerHTML=iconHtml(h.i);
  const name=document.createElement('b');name.textContent=h.n;cap.append(name,' ×'+h.c+' on PC');
}
</script></body></html>'''
assert 'WebSocket' not in html and 'fetch(' not in html and 'messageHandlers' not in html
output.write_text(html)
