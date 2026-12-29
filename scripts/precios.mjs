// Actualiza cada día el valor de las inversiones que tienen símbolo (ticker).
// Valor nuevo = valor anterior × (precio de hoy en € / precio de la última vez en €).
// Se ejecuta con GitHub Actions; necesita los secretos SUPABASE_URL y SUPABASE_SERVICE_KEY.
import { writeFileSync } from 'node:fs';

const URL_ = process.env.SUPABASE_URL, KEY = process.env.SUPABASE_SERVICE_KEY;
if (!URL_ || !KEY) { console.error('Faltan SUPABASE_URL o SUPABASE_SERVICE_KEY'); process.exit(1); }
const H = { apikey: KEY, Authorization: 'Bearer ' + KEY, 'Content-Type': 'application/json' };
const hoy = new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Madrid' }).format(new Date());
const r2 = n => Math.round(n * 100) / 100;

async function cotiza(sym) {
  for (const host of ['query1', 'query2']) {
    try {
      const r = await fetch(`https://${host}.finance.yahoo.com/v8/finance/chart/${encodeURIComponent(sym)}?range=5d&interval=1d`,
        { headers: { 'User-Agent': 'Mozilla/5.0 (mi-dashboard)' } });
      if (!r.ok) continue;
      const m = (await r.json())?.chart?.result?.[0]?.meta;
      if (m?.regularMarketPrice > 0) return { p: m.regularMarketPrice, cur: m.currency };
    } catch { /* prueba el siguiente */ }
  }
  return null;
}
const fx = {};
async function enEuros(sym) {
  const q = await cotiza(sym); if (!q) return null;
  let { p, cur } = q;
  if (cur === 'GBp' || cur === 'GBX') { p /= 100; cur = 'GBP'; }
  if (cur === 'EUR') return p;
  if (!fx[cur]) { const f = await cotiza(`EUR${cur}=X`); fx[cur] = f?.p; }
  return fx[cur] ? p / fx[cur] : null;
}

const res = await fetch(`${URL_}/rest/v1/docs?kind=eq.inversiones&select=user_id,id,data`, { headers: H });
if (!res.ok) { console.error('No he podido leer las inversiones', res.status, await res.text()); process.exit(1); }
const filas = await res.json();
const log = [];
for (const { user_id, id, data: d } of filas) {
  if (!d?.ticker) continue;
  const p = await enEuros(d.ticker);
  if (!p) { log.push(`${d.nombre}: sin precio para ${d.ticker}`); continue; }
  const nd = { ...d, auto: hoy };
  if (d.px > 0) nd.valor = r2((+d.valor || 0) * p / d.px);
  nd.px = p;
  nd.h = [...(d.h || []).filter(x => x.f !== hoy), { f: hoy, v: nd.valor, a: +nd.aportado || 0 }].slice(-1500);
  const u = await fetch(`${URL_}/rest/v1/docs?user_id=eq.${user_id}&kind=eq.inversiones&id=eq.${encodeURIComponent(id)}`,
    { method: 'PATCH', headers: H, body: JSON.stringify({ data: nd, updated_at: new Date().toISOString() }) });
  log.push(`${d.nombre}: ${u.ok ? (d.px > 0 ? `${d.valor} → ${nd.valor} €` : 'precio de partida guardado') : 'error al guardar ' + u.status}`);
}
const txt = `Última actualización: ${hoy}\n` + log.join('\n') + '\n';
console.log(txt);
writeFileSync('ultima-actualizacion.txt', txt);
