// What app.employes.nl's Google button does in a plain Chrome: which API it calls, and what happens when FedCM is refused as Crest refuses it.
const { chromium } = require('playwright-core');
const hook = refuse => `(() => { const say = (...a) => console.log('PROBE', location.host, ...a);
 const o = window.open; window.open = function(...a){ const w = o.apply(this,a); say('window.open', JSON.stringify(a).slice(0,400), w ? 'opened':'null', 'active', navigator.userActivation && navigator.userActivation.isActive); return w; };
 if (navigator.credentials) { const g = navigator.credentials.get.bind(navigator.credentials);
  navigator.credentials.get = async function(x){ let j; try { j = JSON.stringify(x, (k,v)=> k==='signal'?undefined:v) } catch(e) { j = '?' } say('credentials.get', (j||'').slice(0,700)); const t = performance.now();
   try { ${refuse ? "if (x && x.identity) throw new DOMException('Error retrieving a token.','NetworkError');" : ''} const r = await g(x); say('credentials.get answered', r && r.type); return r } catch(e) { say('credentials.get refused', e.name, e.message, Math.round(performance.now()-t)+'ms'); throw e } } }
 })()`;
(async () => { for (const mode of ['plain','refused','absent']) {
  const b = await chromium.launch({ executablePath: process.env.CHROME, headless: false, args: ['--no-sandbox'] });
  const c = await b.newContext({ viewport: { width: 1200, height: 900 } });
  if (mode === 'absent') await c.addInitScript("delete window.IdentityCredential; delete window.IdentityProvider;");
  await c.addInitScript(hook(mode === 'refused'));
  const p = await c.newPage(); const scripts = new Set();
  c.on('page', q => { console.log(mode, 'NEW WINDOW'); q.on('framenavigated', f => console.log(mode, '  window at', f.url().slice(0,200))) });
  p.on('console', m => { const t = m.text(); console.log(mode, 'CONSOLE', t.slice(0,900)) });
  p.on('request', r => { const u = r.url(); if (/google|gsi|auth/.test(u)) { const k = u.split('?')[0]; if (!scripts.has(k)) { scripts.add(k); console.log(mode, 'REQUEST', r.resourceType(), u.slice(0,220)) } } });
  await p.goto(process.env.SITE, { waitUntil: 'domcontentloaded' }).catch(e => console.log('goto', e.message)); await p.waitForTimeout(9000);
  console.log(mode, 'AT', p.url(), await p.title());
  for (const f of p.frames()) { console.log(mode, 'FRAME', f.url().slice(0,200)); for (const t of await f.$$eval('button,a,[role=button]', l => l.map(e => e.tagName+'|'+(e.innerText||e.getAttribute('aria-label')||'').trim().slice(0,60)+'|'+(e.id||'')+'|'+String(e.className).slice(0,50))).catch(()=>[])) console.log(mode, '   ', t) }
  let hit; for (const f of p.frames()) { hit = hit || await f.$('text=/google/i') || await f.$('[aria-label*=oogle]') }
  const shot = async n => { const s = await p.screenshot({ type:'jpeg', quality: 50, scale:'css' }).catch(()=>null); if (s) console.log('SHOT', 'probe-'+mode+'-'+n, s.toString('base64')) };
  await shot('before');
  if (hit) { const box = await hit.boundingBox(); console.log(mode, 'CLICK', JSON.stringify(box)); if (box) await p.mouse.click(box.x+box.width/2, box.y+box.height/2) } else console.log(mode, 'NO GOOGLE BUTTON');
  await p.waitForTimeout(8000); console.log(mode, 'AFTER', p.url().slice(0,200), 'windows', c.pages().length); await shot('after');
  await b.close(); } })().catch(e => { console.log('ERR', e); });
