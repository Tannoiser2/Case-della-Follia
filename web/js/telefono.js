// Il telefono dell'investigatore di Le Case della Follia: si entra con il QR code (o con il codice di 4 lettere),
// si risponde al Custode (messaggi, scelte, dadi con indizi e concentrazione), si scelgono le azioni del turno
// e si guardano le proprie carte. Il tavolo (la TV) resta il narratore e mostra la mappa.
import { creaRete, RADICE } from './rete.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const MAX = 5;

let rete = null;
let codice = (q.get('s') || '').toUpperCase();
let nome = carica('casefollia_nome');
let posto = -1;
let stato = null;
let scheda = 'gioco';
let errore = '';
let avviso = '';
let stacca = [];
let occupato = false;
let inviato = '';
let grande = '';

function carica(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
function salva(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* ok */ } }
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// ---------------------------------------------------------------- ingresso
function disegnaIngresso() {
  app.innerHTML = `
  <div class="logo">Le Case della Follia</div>
  <div class="motto">Il tuo investigatore</div>
  <div class="foglio">
    <input id="nome" class="campo" maxlength="14" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">
    <input id="codice" class="campo codice" maxlength="4" placeholder="CODICE" value="${esc(codice)}" autocomplete="off" autocapitalize="characters">
    <button id="entra" class="bottone rosso largo">Entra nella casa</button>
    <div class="errore">${esc(errore)}</div>
    <div class="piccolo">Il codice di 4 lettere è sul tavolo, sotto il QR code.</div>
  </div>`;
  document.getElementById('nome').addEventListener('input', (e) => { nome = e.target.value; });
  document.getElementById('codice').addEventListener('input', (e) => { codice = e.target.value.toUpperCase(); });
  document.getElementById('entra').addEventListener('click', () => entra());
}

async function entra() {
  if (occupato) return;
  nome = (nome || '').trim().slice(0, 14);
  codice = (codice || '').trim().toUpperCase();
  if (!nome) { errore = 'Scrivi il tuo nome.'; return disegnaIngresso(); }
  if (codice.length !== 4) { errore = 'Scrivi il codice di 4 lettere che vedi sul tavolo.'; return disegnaIngresso(); }
  occupato = true;
  errore = '';
  salva('casefollia_nome', nome);
  try {
    if (!rete) { rete = creaRete(); await rete.init(); }
    const host = await rete.get(`${RADICE}/${codice}/host`);
    if (!host) throw new Error('Stanza non trovata: controlla il codice.');
    const seats = (await rete.get(`${RADICE}/${codice}/seats`)) || {};
    let mio = -1;
    for (const [k, v] of Object.entries(seats)) if (v && v.uid === rete.uid) mio = Number(k);
    const dati = { uid: rete.uid, name: nome };
    if (mio >= 0) await rete.set(`${RADICE}/${codice}/seats/${mio}`, dati);
    else {
      for (let i = 0; i < MAX && mio < 0; i++) {
        if (seats[i]) continue;
        try { await rete.set(`${RADICE}/${codice}/seats/${i}`, dati); mio = i; } catch (e) { /* posto appena preso */ }
      }
      if (mio < 0) throw new Error('Tutti gli investigatori hanno già un telefono.');
    }
    posto = mio;
    try { const u = new URL(location.href); u.searchParams.set('s', codice); history.replaceState(null, '', u); } catch (e) { /* ok */ }
    ascolta();
    try { if ('wakeLock' in navigator) await navigator.wakeLock.request('screen'); } catch (e) { /* ok */ }
  } catch (e) {
    errore = String(e?.message || e);
    occupato = false;
    disegnaIngresso();
    return;
  }
  occupato = false;
  disegna();
}

function ascolta() {
  for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
  stacca = [];
  let visto = false;
  stacca.push(rete.on(`${RADICE}/${codice}/seats`, (v) => {
    const posti = v || {};
    if (posti[posto]?.uid === rete.uid) visto = true;
    else if (visto) esci(v ? 'Sei stato tolto dal tavolo.' : 'La stanza è stata chiusa.');
  }));
  stacca.push(rete.on(`${RADICE}/${codice}/game`, (v) => {
    try { stato = typeof v === 'string' ? JSON.parse(v) : v; } catch (e) { stato = null; }
    disegna();
  }));
}

function esci(msg) {
  for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
  stacca = [];
  posto = -1;
  stato = null;
  errore = msg || '';
  disegnaIngresso();
}

function invia(k, v) {
  const firma = `${k}:${JSON.stringify(v || {})}:${stato?.seq || 0}`;
  if (firma === inviato && k !== 'ind' && k !== 'conc') return;
  inviato = firma;
  avviso = '';
  rete.push(`${RADICE}/${codice}/acts`, { s: posto, k, v: JSON.stringify(v || {}) })
    .catch((e) => { avviso = 'Non riesco a mandare la scelta: ' + e.message; inviato = ''; disegna(); });
}

// ---------------------------------------------------------------- partita
function mio() {
  if (!stato?.inv) return null;
  return stato.inv.find((x) => x.posto === posto) || null;
}

function testa(m) {
  return `<div class="testa" style="--col:${esc(m.colore)}">
    <img src="${esc(m.ritratto)}" alt="">
    <div class="dati">
      <div class="nome">${esc(m.nome)}</div>
      <div class="barre">
        <span><img src="icone/danno.png" alt=""> ${m.salute - m.danni}/${m.salute}</span>
        <span><img src="icone/orrore.png" alt=""> ${m.sanita - m.orrori}/${m.sanita}</span>
        <span><img src="icone/indizio.png" alt=""> ${m.indizi}</span>
        ${m.conc ? `<span>Concentrato x${m.conc}</span>` : ''}
      </div>
      <div class="piccolo">${esc((m.cond || []).join(', '))}</div>
    </div>
  </div>`;
}

function disegna() {
  if (posto < 0) return disegnaIngresso();
  const m = mio();
  if (!stato || !m) {
    app.innerHTML = `<div class="logo">Le Case della Follia</div>
      <div class="attesa">Sei al tavolo come <b>${esc(nome)}</b> (posto ${posto + 1}).<br>Aspetta che l'indagine cominci: il tavolo ti assegnerà un investigatore.</div>
      <button class="bottone largo" id="esci">Esci</button>`;
    document.getElementById('esci').onclick = () => { rete.remove(`${RADICE}/${codice}/seats/${posto}`).catch(() => {}); esci(''); };
    return;
  }
  let h = testa(m);
  h += `<div class="fase">Round ${stato.round} · ${esc(stato.fase)} · Minaccia ${stato.minaccia}</div>`;
  h += `<div class="schede">
    <button data-s="gioco" class="${scheda === 'gioco' ? 'su' : ''}">Gioco</button>
    <button data-s="carte" class="${scheda === 'carte' ? 'su' : ''}">Carte (${(m.carte || []).length})</button>
    <button data-s="indagine" class="${scheda === 'indagine' ? 'su' : ''}">Indagine</button></div>`;
  h += '<div class="corpo">';
  const r = stato.richiesta;
  if (scheda === 'carte') {
    h += '<div class="carte">' + (m.carte || []).map((c) => `<img data-g="${esc(c.file)}" src="${esc(c.file)}" alt="${esc(c.nome)}">`).join('') + '</div>';
    if (!(m.carte || []).length) h += '<div class="attesa">Non possiedi oggetti né incantesimi.</div>';
  } else if (scheda === 'indagine') {
    h += `<div class="foglio"><div class="titolo">Obiettivo</div>${stato.obiettivo || '<i>Ancora sconosciuto.</i>'}</div>`;
    h += `<div class="diario">${(stato.diario || []).map((x) => '• ' + esc(x)).join('<br>')}</div>`;
  } else if (r && r.inv === m.i && r.tipo === 'tiro') {
    h += `<div class="foglio"><div class="titolo">${esc(r.titolo)}</div>`;
    if (r.soglia) h += `<div>Servono <b>${r.soglia}</b> successi.</div>`;
    h += '<div class="dadi">' + r.dadi.map((d, i) => `<img data-d="${i}" src="icone/${d === 'S' ? 'successo' : (d === 'L' ? 'lente' : 'dado_vuoto')}.png" alt="">`).join('') + '</div>';
    h += `<div>Successi: <b>${r.dadi.filter((d) => d === 'S').length}</b> · Indizi: ${m.indizi} · Concentrazione: ${m.conc}</div>`;
    if (m.conc > 0) h += '<div class="piccolo">Tocca un dado per ritirarlo con la concentrazione.</div>';
    h += '<div class="pulsanti">';
    if (m.indizi > 0 && r.dadi.includes('L') && r.usabili) h += '<button class="bottone verde" data-k="ind">Spendi 1 indizio: lente in successo</button>';
    h += '<button class="bottone rosso" data-k="ok">Conferma</button></div></div>';
  } else if (r && r.tipo === 'msg' && (r.inv === m.i || r.inv < 0)) {
    h += `<div class="foglio">${r.titolo ? `<div class="titolo">${esc(r.titolo)}</div>` : ''}${r.testo}</div><div class="pulsanti">`;
    r.pulsanti.forEach((p, i) => { h += `<button class="bottone ${i === r.annulla ? '' : 'rosso'}" data-r="${i}">${esc(p)}</button>`; });
    h += '</div>';
  } else if (stato.turno === m.i && (stato.azioni || []).length) {
    h += `<div class="foglio"><b>Tocca a te</b>: ${m.azioni} ${m.azioni === 1 ? 'azione rimasta' : 'azioni rimaste'}. I segnalini vista non costano azioni.</div>`;
    let g = '';
    h += '<div>';
    for (const a of stato.azioni) {
      if (a.gruppo !== g) { if (g) h += '</div>'; g = a.gruppo; h += `<div class="gruppo">${esc(g)}</div><div class="azioni">`; }
      h += `<button class="bottone ${a.id === 'fine' ? 'rosso' : ''}" data-a="${esc(a.id)}">${esc(a.testo)}</button>`;
    }
    h += '</div></div>';
  } else {
    h += `<div class="attesa">${r ? `Il Custode sta parlando con ${esc(r.chi || 'il tavolo')}.` : (stato.turno >= 0 ? 'Gioca un altro investigatore.' : 'Guarda il tavolo.')}</div>`;
    h += `<div class="diario">${(stato.diario || []).slice(-5).map((x) => '• ' + esc(x)).join('<br>')}</div>`;
  }
  h += '</div>';
  if (avviso) h += `<div class="errore">${esc(avviso)}</div>`;
  if (grande) h += `<div class="grande" id="grande"><img src="${esc(grande)}" alt=""></div>`;
  app.innerHTML = h;
  app.querySelectorAll('[data-s]').forEach((b) => { b.onclick = () => { scheda = b.dataset.s; disegna(); }; });
  app.querySelectorAll('[data-r]').forEach((b) => { b.onclick = () => invia('risp', { n: r.n, i: Number(b.dataset.r) }); });
  app.querySelectorAll('[data-a]').forEach((b) => { b.onclick = () => invia('az', { id: b.dataset.a, n: stato.seq }); });
  app.querySelectorAll('[data-d]').forEach((b) => { b.onclick = () => { if (m.conc > 0) invia('conc', { n: r.n, i: Number(b.dataset.d) }); }; });
  app.querySelectorAll('[data-k]').forEach((b) => { b.onclick = () => invia(b.dataset.k, { n: r.n }); });
  app.querySelectorAll('[data-g]').forEach((b) => { b.onclick = () => { grande = b.dataset.g; disegna(); }; });
  const gr = document.getElementById('grande');
  if (gr) gr.onclick = () => { grande = ''; disegna(); };
}

disegnaIngresso();
if (codice && nome) entra();
