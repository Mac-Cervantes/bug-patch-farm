const { chromium } = require('playwright');
const items = [
  { f:'starter', t:['STARTER','PACK'], a:'#7CFF6B', b:'#1E9E3A', e:['🐝','💰','🌽'], },
  { f:'defender', t:['DEFENDER','PACK'], a:'#7FD0FF', b:'#1C5FD0', e:['🐶','🛡️','☄️'] },
  { f:'royalpup', t:['ROYAL','PUP PACK'], a:'#D9A4FF', b:'#7A2BD0', e:['👑','🐶','✨'] },
  { f:'partybunny', t:['PARTY','BUNNY'], a:'#FFB0DD', b:'#E0408F', e:['🥳','🐰','😎'] },
  { f:'sillymeteors', t:['SILLY','METEORS'], a:'#FFE27A', b:'#F07A1A', e:['🦆','🪩','🍕'] },
];
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport:{ width:512, height:512 } });
  for (const it of items) {
    const rays = Array.from({length:12},(_,i)=>`<div class="ray" style="transform:rotate(${i*30}deg)"></div>`).join('');
    await p.setContent(`<html><body style="margin:0;width:512px;height:512px;overflow:hidden;background:${it.b}">
<style>
.bg{position:absolute;inset:0;background:radial-gradient(circle at 50% 55%, ${it.a} 0%, ${it.b} 72%);}
.ray{position:absolute;left:256px;top:256px;width:0;height:0;border-left:46px solid transparent;border-right:46px solid transparent;border-bottom:400px solid rgba(255,255,255,.16);transform-origin:50% 0;margin-left:-46px}
.em{position:absolute;font-family:'Noto Color Emoji';filter:drop-shadow(0 8px 0 rgba(0,0,0,.25))}
.t{position:absolute;left:0;right:0;text-align:center;font-family:'Inter';font-weight:900;color:#fff;-webkit-text-stroke:10px #1b1b2a;paint-order:stroke fill;letter-spacing:-1px;line-height:.95}
</style>
<div class="bg"></div>${rays}
<div class="em" style="font-size:180px;left:166px;top:190px">${it.e[1]}</div>
<div class="em" style="font-size:100px;left:82px;top:262px;transform:rotate(-14deg)">${it.e[0]}</div>
<div class="em" style="font-size:100px;left:330px;top:262px;transform:rotate(14deg)">${it.e[2]}</div>
<div class="t" style="top:70px;font-size:${Math.max(it.t[0].length,it.t[1].length)>7?50:60}px;transform:rotate(-4deg)">${it.t[0]}<br>${it.t[1]}</div>
</body></html>`);
    await p.waitForTimeout(300);
    await p.screenshot({ path: it.f + '.png' });
  }
  await b.close();
})();
