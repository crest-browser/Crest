// Which refusal makes Google's libraries open their own window. now: as Crest refuses today. policy: the error of a page that may not use FedCM. nomode: that error, and "mode" is never read.
const { chromium } = require('playwright-core'); const http = require('http');
const page = (fed) => `<!doctype html><title>gsi</title><script src="https://accounts.google.com/gsi/client"></script><div id=b style="margin:80px"></div><script>google.accounts.id.initialize({client_id:'0-test.apps.googleusercontent.com',callback:()=>{},use_fedcm_for_button:${fed}});google.accounts.id.renderButton(b,{theme:'outline',size:'large'})</script>`;
http.createServer((q,r)=>{r.setHeader('Content-Type','text/html');r.end(page(q.url.includes('fed')))}).listen(8820);
const hook = kind => `(() => { const say = (...a) => console.log('PROBE', location.host, ...a);
 const o = window.open; window.open = function(...a){ const w = o.apply(this,a); say('window.open', String(a[0]).slice(0,90), w ? 'opened':'null'); return w; };
 if (!navigator.credentials) return; const g = navigator.credentials.get.bind(navigator.credentials);
 navigator.credentials.get = function(x){ if (!x || !x.identity) return g(x);
  if ('${kind}' !== 'nomode') { const m = x.identity.mode; say('asked, mode', m) } else say('asked, mode not read');
  if ('${kind}' === 'plain') return g(x);
  if ('${kind}' === 'now') return new Promise((_, no) => setTimeout(() => no(new DOMException('Error retrieving a token.','NetworkError')), 1500));
  return Promise.reject(new DOMException("The 'identity-credentials-get' feature is not enabled in this document.",'NotAllowedError')) } })()`;
const sites = [['employes','https://app.employes.nl/'],['gsi-optin','http://localhost:8820/fed'],['gsi-default','http://localhost:8820/plain'],['pinterest','https://www.pinterest.com/login/'],['notion','https://www.notion.so/login'],['canva','https://www.canva.com/login'],['figma','https://www.figma.com/login'],['linkedin','https://www.linkedin.com/login'],['medium','https://medium.com/m/signin'],['udemy','https://www.udemy.com/join/passwordless-auth/'],['stackoverflow','https://stackoverflow.com/users/login']];
const one = async (b, name, url, kind) => { const c = await b.newContext({ viewport: { width: 1200, height: 900 }, locale: 'en-US' }); await c.addInitScript(hook(kind)); const out = []; const say = t => out.push(t);
  const p = await c.newPage(); let opened = 0; p.on('popup', q => { opened++; });
  p.on('console', m => { const t = m.text(); if (/PROBE|GSI|FedCM|identity/i.test(t)) say('  ' + t.slice(0,220)) });
  await p.goto(url, { waitUntil: 'domcontentloaded', timeout: 20000 }).catch(e => say('goto ' + e.message.slice(0,90))); await p.waitForTimeout(6000);
  let hit; for (const f of p.frames()) for (const s of ['[role=button]:has-text("Google")','button:has-text("Google")','a:has-text("Google")','[aria-label*="Google"]','text=/google/i']) { if (hit) break; for (const h of await f.$$(s).catch(()=>[])) { const bx = await h.boundingBox().catch(()=>null); if (bx && bx.width > 30 && bx.y < 900) { hit = bx; break } } }
  const at = p.url(); if (hit) { await p.mouse.click(hit.x+hit.width/2, hit.y+hit.height/2); await p.waitForTimeout(6000) }
  const s = (kind === 'now' && process.env.SHOTS) ? await p.screenshot({ type:'jpeg', quality:35, scale:'css' }).catch(()=>null) : null;
  console.log(`RESULT ${name} ${kind}: button ${hit ? 'pressed':'NOT FOUND'}, windows opened ${opened}, page ${p.url()===at?'stayed':'went to '+p.url().slice(0,60)} [${(await p.title().catch(()=>'')).slice(0,40)}]`); [...new Set(out)].slice(0,9).forEach(t => console.log(t)); if (s) console.log('SHOT', 'site-'+name, s.toString('base64')); await c.close() };
(async () => { const b = await chromium.launch({ executablePath: process.env.CHROME, headless: false, args: ['--no-sandbox'] });
  for (const kind of ['now','nomode','policy']) await Promise.all(sites.map(([n,u],i) => (i !== 0 && !(i > 8 && kind !== 'policy')) ? null : one(b, n, u, kind).catch(e => console.log('ERR', n, e.message.slice(0,100)))));
  await b.close(); process.exit(0) })();
