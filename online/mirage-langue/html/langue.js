// Les langues de Mirage. Les pages et les serveurs parlent français ; ce fichier traduit au moment d'afficher.
// Le texte français sert de clé, « {} » y remplace ce qui change (un nom, une somme). Un texte sans traduction reste en français.
// Ce qu'un joueur écrit n'est jamais traduit : voir INTACT.
(() => {
  'use strict';
  const LANGUES = ['fr', 'en', 'de', 'es', 'it', 'pl', 'pt-BR', 'ru', 'tr', 'cs', 'zh-CN', 'zh-TW'];
  const INTACT = 'script,style,textarea,[translate="no"],.g-dire,.g-action,.t-fil p';
  const ATTRIBUTS = ['placeholder', 'title', 'aria-label'];
  let langue = 'fr', exact = null, motifs = [], garde = new Map();

  // « de », « pt_PT » ou « zh-Hant-TW » donnent la langue de Mirage la plus proche ; une langue inconnue donne l'anglais.
  function choisir(code) {
    const c = String(code || '').replace('_', '-').toLowerCase();
    if (!c) return 'fr';
    const la = LANGUES.find((l) => l.toLowerCase() === c); if (la) return la;
    const base = c.split('-')[0];
    if (base === 'zh') return /hant|tw|hk|mo/.test(c) ? 'zh-TW' : 'zh-CN';
    if (base === 'pt') return 'pt-BR';
    return LANGUES.includes(base) ? base : 'en';
  }

  const serre = (t) => t.replace(/\s+/g, ' ').trim();
  const echappe = (t) => t.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  function preparer(dico) {
    exact = new Map(); motifs = []; garde = new Map();
    for (const [fr, la] of Object.entries(dico)) {
      if (!fr.includes('{}')) { exact.set(fr, la); continue; }
      const bouts = fr.split('{}'), long = bouts.reduce((a, b) => a + b.length, 0);
      motifs.push({ re: new RegExp(`^${bouts.map(echappe).join('(.*?)')}$`, 's'), bouts, repere: bouts.reduce((a, b) => (b.length > a.length ? b : a)), long, la });
    }
    motifs.sort((a, b) => b.long - a.long);
  }

  // La traduction de t, ou null. {} prend les morceaux dans l'ordre ; {1}, {2} les nomment quand la langue change l'ordre.
  function chercher(t, fond) {
    if (exact.has(t)) return exact.get(t);
    if (fond > 3 || !/[A-Za-zÀ-ÿ]{2}/.test(t)) return null;
    for (const m of motifs) {
      if (!t.includes(m.repere)) continue;
      const r = m.re.exec(t); if (!r) continue;
      const pris = r.slice(1).map((x) => entier(x, fond + 1)); let n = 0;
      return m.la.replace(/\{(\d*)\}/g, (_, k) => pris[k ? k - 1 : n++] ?? '');
    }
    for (const s of [' · ', ' : ', '\n']) {
      if (!t.includes(s)) continue;
      const avant = t.split(s), apres = avant.map((x) => entier(x, fond + 1));
      if (apres.some((x, i) => x !== avant[i])) return apres.join(s === ' : ' ? ': ' : s);
    }
    const phrases = t.match(/[^.!?]+[.!?]+(\s|$)|[^.!?]+$/g);
    if (phrases && phrases.length > 1 && phrases.length < 8) {
      const apres = phrases.map((x) => entier(x, fond + 1));
      if (apres.some((x, i) => x !== phrases[i])) return apres.join('');
    }
    return null;
  }
  // Pareil, avec les espaces autour gardés ; sans traduction, le texte tel quel.
  function entier(brut, fond = 0) {
    if (!exact || typeof brut !== 'string' || !brut) return brut;
    let v = garde.get(brut);
    if (v === undefined) {
      const net = serre(brut), la = net ? chercher(net, fond) : null;
      v = la === null || la === undefined ? brut : brut.match(/^\s*/)[0] + la + brut.match(/\s*$/)[0];
      if (garde.size > 4000) garde.clear();
      garde.set(brut, v);
    }
    return v;
  }

  // ---- la page : ce qui y est, puis ce qui y arrive
  // On garde le français de chaque texte : la langue peut changer en pleine partie.
  const mis = new WeakMap(), dits = new WeakMap();
  function texte(n) {
    const m = mis.get(n), pareil = m && m.vu === n.data;
    if (pareil && m.langue === langue) return;
    if (n.parentElement && n.parentElement.closest(INTACT)) return;
    const fr = pareil ? m.fr : n.data, vu = entier(fr); mis.set(n, { fr, vu, langue });
    if (vu !== n.data) n.data = vu;
  }
  function attributs(e) {
    for (const a of ATTRIBUTS) {
      const v = e.getAttribute(a); if (!v) continue;
      const t = dits.get(e) || {}, m = t[a], fr = m && m.vu === v ? m.fr : v, vu = entier(fr);
      t[a] = { fr, vu }; dits.set(e, t); if (vu !== v) e.setAttribute(a, vu);
    }
  }
  function passer(n) {
    if (n.nodeType === 3) return texte(n);
    if (n.nodeType !== 1 || n.closest(INTACT)) { if (n.nodeType === 1 && n.matches('textarea')) attributs(n); return; }
    attributs(n);
    const w = document.createTreeWalker(n, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT);
    while (w.nextNode()) { if (w.currentNode.nodeType === 3) texte(w.currentNode); else attributs(w.currentNode); }
  }
  const guet = new MutationObserver((l) => {
    for (const m of l) {
      if (m.type === 'characterData') texte(m.target);
      else if (m.type === 'attributes') attributs(m.target);
      else m.addedNodes.forEach(passer);
    }
  });

  // Les dates suivent la langue ; les textes dessinés (la carte) passent aussi par ici.
  const jour = Date.prototype.toLocaleDateString;
  Date.prototype.toLocaleDateString = function (l, o) { return jour.call(this, l === 'fr-FR' ? langue : l, o); };
  for (const f of ['fillText', 'strokeText', 'measureText']) {
    const d = CanvasRenderingContext2D.prototype[f];
    CanvasRenderingContext2D.prototype[f] = function (t, ...r) { return d.call(this, exact ? entier(String(t)) : t, ...r); };
  }

  let serrage; // les titres serrent leurs lettres : illisible en chinois
  function appliquer(code, dico) {
    langue = code; document.documentElement.lang = code;
    if (code.startsWith('zh') && !serrage) { serrage = document.createElement('style'); serrage.textContent = ':lang(zh) *{letter-spacing:normal!important}'; document.head.append(serrage); }
    if (!dico) return;
    preparer(dico);
    guet.disconnect(); passer(document.documentElement);
    guet.observe(document.documentElement, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: ATTRIBUTS });
  }
  const ici = document.currentScript ? document.currentScript.src : '';
  const attendus = {};
  window.MIRAGE_DICO = (code, dico) => { attendus[code] = dico; if (code === voulue) appliquer(code, dico); };
  let voulue = 'fr';
  function mettre(code) {
    code = choisir(code); if (code === voulue) return; voulue = code;
    if (code === 'fr') { if (exact) appliquer('fr', {}); return; }
    if (attendus[code]) return appliquer(code, attendus[code]);
    const s = document.createElement('script'); s.charset = 'utf-8'; s.src = new URL(`langues/${code}.js`, ici || location.href).href;
    s.onerror = () => { s.remove(); voulue = 'fr'; setTimeout(mettre, 500, code); }; document.head.append(s);
  }
  window.MIRAGE_LANGUE = { mettre, choisir, dire: (t) => entier(t), get code() { return langue; } };

  // La ressource de la page dit la langue du joueur (client.lua, « langue »). VI:MP ne connaît que six langues
  // et ne dit rien pour les autres : c'est alors celle de Windows. Un choix dans les Réglages passe avant tout.
  const suivre = (code) => mettre(code || (typeof navigator === 'object' && navigator.language) || 'fr');
  if (window.addEventListener) window.addEventListener('message', (e) => { if (e.data && typeof e.data.mirage_langue === 'string') suivre(e.data.mirage_langue); });
  if (typeof GetParentResourceName === 'function') {
    const demander = (n) => fetch(`https://${GetParentResourceName()}/langue`, { method: 'POST', body: '{}' }).then((r) => r.json()).then((r) => suivre(r.langue)).catch(() => { if (n) setTimeout(demander, 300, n - 1); });
    demander(60);
  }
})();
