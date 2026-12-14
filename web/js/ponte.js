// Ponte tra il gioco (Godot, versione web) e il resto: stanza su Firebase per i telefoni, salvataggi, QR code.
// Godot lo usa con JavaScriptBridge.get_interface("FR"). Tutto passa come testo JSON.
// Stanza (regola comune della ludoteca): casefollia/rooms/<CODICE> con host, created, status, game (lo stato
// pubblico, scritto solo dal tavolo), seats/<n> (uid, name) e acts/<chiave> (le scelte dei telefoni: s = posto,
// k = tipo, v = JSON). La partita in corso si salva in casefollia/salvataggi/<uid>.
import { creaRete, nuovoCodice, RADICE, SALVATAGGI } from './rete.js';

const coda = [];
const q = new URLSearchParams(location.search);
let rete = null;
let codice = '';
let stacca = [];
let avvio = null;

function base() { return location.href.split('?')[0].split('#')[0].replace(/index\.html$/, ''); }
function pronta() {
  if (!avvio) { const r = creaRete(); avvio = r.init().then(() => { rete = r; return r; }); }
  return avvio;
}

window.FR = {
  parametri() { return JSON.stringify(Object.fromEntries(q)); },
  preleva() {
    if (!coda.length) return '[]';
    const s = JSON.stringify(coda);
    coda.length = 0;
    return s;
  },
  async avvia(riprendi) {
    try {
      await pronta();
      for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
      stacca = [];
      let c = '';
      if (riprendi) {
        const h = await rete.get(`${RADICE}/${riprendi}/host`);
        if (h === rete.uid) c = riprendi;
      }
      if (!c) {
        for (let i = 0; i < 30 && !c; i++) {
          const k = nuovoCodice();
          const h = await rete.get(`${RADICE}/${k}/host`);
          if (!h) c = k;
        }
        await rete.set(`${RADICE}/${c}/host`, rete.uid);
        await rete.set(`${RADICE}/${c}/created`, Date.now());
        await rete.set(`${RADICE}/${c}/status`, 'attesa');
      }
      codice = c;
      try { localStorage.setItem('casefollia_stanza', c); } catch (e) { /* ok */ }
      const url = base() + 'telefono.html?s=' + c + (q.get('rete') === 'locale' ? '&rete=locale' : '');
      coda.push({ e: 'stanza', codice: c, url });
      const posto = (k, v) => coda.push({ e: 'posto', i: Number(k), uid: v?.uid || '', nome: v?.name || '' });
      stacca.push(rete.onFigli(`${RADICE}/${c}/seats`, {
        aggiunto: posto, cambiato: posto,
        tolto: (k) => coda.push({ e: 'via', i: Number(k) }),
      }));
      stacca.push(rete.onFigli(`${RADICE}/${c}/acts`, {
        aggiunto: (k, v) => { if (v && v.k) coda.push({ e: 'azione', s: Number(v.s), k: v.k, v: v.v || '' }); },
      }));
    } catch (e) {
      console.error(e);
      coda.push({ e: 'errore', msg: String(e?.message || e) });
    }
  },
  stato(j) { if (rete && codice) rete.set(`${RADICE}/${codice}/game`, j).catch((e) => console.warn(e)); },
  fase(s) { if (rete && codice) rete.set(`${RADICE}/${codice}/status`, s).catch((e) => console.warn(e)); },
  salvaPartita(j) {
    try { if (j) localStorage.setItem('casefollia_partita', j); else localStorage.removeItem('casefollia_partita'); } catch (e) { /* ok */ }
    pronta().then(() => {
      const p = `${SALVATAGGI}/${rete.uid}`;
      return j ? rete.set(p, { stato: j }) : rete.remove(p);
    }).catch((e) => console.warn(e));
  },
  async cercaPartita() {
    let j = '';
    try {
      await pronta();
      const v = await rete.get(`${SALVATAGGI}/${rete.uid}`);
      j = v?.stato || '';
    } catch (e) { console.warn(e); }
    if (!j) { try { j = localStorage.getItem('casefollia_partita') || ''; } catch (e) { /* ok */ } }
    coda.push({ e: 'salvata', stato: j });
  },
  qr(testo) {
    /* global qrcode */
    try {
      const qq = qrcode(0, 'M');
      qq.addData(testo);
      qq.make();
      const n = qq.getModuleCount();
      let s = '';
      for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) s += qq.isDark(y, x) ? '1' : '0';
      return s;
    } catch (e) { return ''; }
  },
  schermoIntero() {
    const d = document.documentElement;
    try {
      if (document.fullscreenElement || document.webkitFullscreenElement) (document.exitFullscreen || document.webkitExitFullscreen).call(document);
      else (d.requestFullscreen || d.webkitRequestFullscreen).call(d);
    } catch (e) { /* ok */ }
  },
};
