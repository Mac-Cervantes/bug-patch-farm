const { chromium } = require('playwright');
const items = [
  { f:'starter', t:['STARTER','PACK'], a:'#7CFF6B', b:'#1E9E3A', e:['🐝','💰','🌽'], },
  { f:'defender', t:['DEFENDER','PACK'], a:'#7FD0FF', b:'#1C5FD0', e:['🐶','🛡️','☄️'] },
  { f:'royalpup', t:['ROYAL PUP','PACK'], a:'#D9A4FF', b:'#7A2BD0', e:['👑','🐶','✨'] },
  { f:'partybunny', t:['PARTY BUNNY','PACK'], a:'#FFB0DD', b:'#E0408F', e:['🥳','🐰','😎'] },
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
.t{position:absolute;left:0;right:0;text-align:center;font-family:'Inter';font-weight:900;color:#fff;-webkit-text-stroke:12px #1b1b2a;paint-order:stroke fill;letter-spacing:-1px;line-height:.95}
</style>
<div class="bg"></div>${rays}
<div class="em" style="font-size:210px;left:151px;top:170px">${it.e[1]}</div>
<div class="em" style="font-size:120px;left:60px;top:265px;transform:rotate(-14deg)">${it.e[0]}</div>
<div class="em" style="font-size:120px;left:330px;top:265px;transform:rotate(14deg)">${it.e[2]}</div>
<div class="t" style="top:52px;font-size:${it.t[0].length>9?58:72}px;transform:rotate(-4deg)">${it.t[0]}<br>${it.t[1]}</div>
</body></html>`);
    await p.waitForTimeout(300);
    await p.screenshot({ path: it.f + '.png' });
  }
  await b.close();
})();
