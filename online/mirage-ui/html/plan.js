// La carte de la ville : le vrai fond du jeu (fond.js) quand il est là, sinon les rues relevées (rues.js). Les lieux
// viennent du serveur, le trajet suit les rues. Tout se fait à la souris : glisser, molette, cliquer un lieu ou n'importe quel point pour y aller. Servie au menu et au téléphone.
(() => {
  const GENRES = {
    boutique: ['Supérettes', '#5fd08a', 'M4 4h16l1 5a3 3 0 0 1-2 2.800V20H5v-8.200A3 3 0 0 1 3 9zm3 9v5h5v-5zm7 0v5h3v-5z'],
    banque: ['Banques', '#4fb3ff', 'M12 2l10 5v2H2V7zM4 11h3v7H4zm6.500 0h3v7h-3zM17 11h3v7h-3zM2 19.500h20V22H2z'],
    garage: ['Garages', '#8fa2ff', 'M12 2l10 6v13h-3V11H5v10H2V8zM7 13h10v2.500H7zm0 4h10v4H7z'],
    concession: ['Concessionnaires', '#ff9d5c', 'M5.500 6h13l2.500 6v7h-3v-2H6v2H3v-7zM7 8l-1.500 4h13L17 8zM6.500 13.500a1.300 1.300 0 1 0 0 2.600 1.300 1.300 0 0 0 0-2.600zm11 0a1.300 1.300 0 1 0 0 2.600 1.300 1.300 0 0 0 0-2.600z'],
    vetements: ['Vêtements', '#ff7fc0', 'M8 3a4 4 0 0 0 8 0l6 4-2.500 5-2.500-1v10H7V11l-2.500 1L2 7z'],
    armurerie: ['Armureries', '#ff6b7d', 'M2 6h19v5h-2l-1.500 1.500H14l-1 3.500H9.500L8 21H3l2.500-9H2z'],
    metiers: ['Agences des métiers', '#c9a8ff', 'M9 3h6a2 2 0 0 1 2 2v2h5v12H2V7h5V5a2 2 0 0 1 2-2zm0 2v2h6V5zM2 12h8v2h4v-2h8'],
    depot: ['Dépôts de livraison', '#ffcf7a', 'M12 2l9 4.500v11L12 22l-9-4.500v-11zm0 2.300L6.500 7 12 9.700 17.500 7zM5 9v7.300l6 3V12z'],
    police: ['Commissariats', '#5c8dff', 'M12 2l8 3.200v5.600c0 5-3.400 9.200-8 11.200-4.600-2-8-6.200-8-11.200V5.200zm0 4.500l-1.400 2.900-3.100.4 2.300 2.200-.6 3.100 2.800-1.500 2.800 1.500-.6-3.100 2.300-2.200-3.100-.4z'],
    pompier: ['Casernes', '#ff7a45', 'M12.500 1.500c.6 3.800 5.900 6.500 5.900 12.300A6.400 6.400 0 0 1 12 20.500a6.400 6.400 0 0 1-6.400-6.500c0-2.700 1.400-4.500 2.700-6 .2 1.700.8 2.600 1.900 3.200-.3-3.600.5-7 2.300-9.700z'],
    eboueur: ['Propreté', '#7bdc8c', 'M9 3h6l1 2h4v2.500H4V5h4zM5.500 9h13l-1 11.200a1.500 1.500 0 0 1-1.500 1.300H8a1.500 1.500 0 0 1-1.500-1.300z'],
  };
  const NS = 'http://www.w3.org/2000/svg';
  const dessin = (d) => { const s = document.createElementNS(NS, 'svg'), p = document.createElementNS(NS, 'path'); s.setAttribute('viewBox', '0 0 24 24'); p.setAttribute('d', d); p.setAttribute('fill-rule', 'evenodd'); s.append(p); return s; };
  const el = (nom, classe, ...e) => { const x = document.createElement(nom); if (classe) x.className = classe; x.append(...e.filter((y) => y !== null && y !== undefined)); return x; };
  const metres = (m) => (m >= 1000 ? `${(m / 1000).toFixed(1).replace('.', ',')} km` : `${Math.round(m)} m`);
  const V = { lieux: [], ici: null, but: null, caches: new Set(), plans: new Set(), pays: [], gens: [], reperes: new Map(), version: 0 };
  const loin = (p) => (V.ici ? Math.hypot(p.x - V.ici.x, p.y - V.ici.y) : 0);
  const FOND = window.Fond || null;
  const RUES = window.RUES || []; // x, y, angle en degrés, à la suite

  // Le trajet choisi, par les rues : recalculé quand la destination change ou qu'on s'écarte de la route.
  let calcul = false, fait = 0;
  const ecart = (p, l) => { let m = 1e9, i = 0; l.forEach(([x, y], k) => { const d = Math.hypot(x - p.x, y - p.y); if (d < m) { m = d; i = k; } }); return [m, i]; };
  function suivre() {
    if (!FOND || !V.but || !V.ici) { V.route = null; return; }
    const r = V.route, meme = r && r.x === V.but.x && r.y === V.but.y;
    if (meme) {
      const [m, i] = ecart(V.ici, r.points);
      if (m < 70) { r.ou = i; return; }
    }
    if (calcul || (meme && Date.now() - fait < 4000)) return;
    calcul = true;
    const but = V.but;
    FOND.trajet(V.ici, but).then((t) => {
      calcul = false; fait = Date.now();
      if (V.but !== but) { suivre(); return; }
      V.route = t && { ...t, x: but.x, y: but.y, ou: 0 }; V.version++;
      for (const p of [...V.plans]) p.maj();
    }).catch(() => { calcul = false; });
  }
  const reste = () => { const r = V.route; if (!r) return loin(V.but); let m = 0; for (let i = r.ou + 1; i < r.points.length; i++) m += Math.hypot(r.points[i][0] - r.points[i - 1][0], r.points[i][1] - r.points[i - 1][1]); return m; };

  const ressource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'mirage-ui';
  const aller = (p) => fetch(`https://${ressource}/aller_a`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(p ? { x: p.x, y: p.y, z: p.z, nom: p.nom } : {}) }).catch(() => {});

  // grand : avec la liste des genres à gauche (menu) ; sinon des pastilles en haut (téléphone).
  function plan(grand) {
    const toile = el('canvas'), epingles = el('div', 'epingles'), fiche = el('div', 'plan-fiche'), chemin = el('div', 'plan-chemin'), filtres = el('div', 'plan-filtres');
    const boutons = el('div', 'plan-boutons');
    // Le viseur rond de la carte du jeu, à la place du curseur : quatre arcs, qui se resserrent sur un point.
    const viseur = el('div', 'viseur', dessin('M8.500 3.400A9.300 9.300 0 0 0 3.400 8.500M15.500 3.400A9.300 9.300 0 0 1 20.600 8.500M20.600 15.500A9.300 9.300 0 0 1 15.500 20.600M8.500 20.600A9.300 9.300 0 0 1 3.400 15.500'));
    viseur.append(viseur.firstChild.cloneNode(true)); viseur.hidden = true;
    const carte = el('div', 'plan-carte', toile, epingles, viseur, boutons, chemin, fiche);
    const tout = el('div', `plan ${grand ? 'grand' : ''}`, filtres, carte);
    let z = grand ? 0.16 : 0.22, cx = V.ici ? V.ici.x : -2300, cy = V.ici ? V.ici.y : -5800, choisi = null, demande = 0, suivi = true;
    fiche.hidden = true; chemin.hidden = true;
    if (FOND) carte.classList.add('vraie');
    const L = () => carte.clientWidth, H = () => carte.clientHeight;
    const vers = (x, y) => [L() / 2 + (x - cx) * z, H() / 2 - (y - cy) * z];
    const depuis = (px, py) => ({ x: cx + (px - L() / 2) / z, y: cy - (py - H() / 2) / z });

    function rues() {
      const l = L(), h = H(), r = devicePixelRatio || 1;
      if (!l || !h) return;
      if (toile.width !== Math.round(l * r) || toile.height !== Math.round(h * r)) { toile.width = Math.round(l * r); toile.height = Math.round(h * r); }
      const g = toile.getContext('2d');
      g.setTransform(r, 0, 0, r, 0, 0); g.clearRect(0, 0, l, h); g.lineCap = 'round';
      if (FOND) { const o = depuis(0, 0); FOND.dessiner(g, o.x, o.y, z, l, h, r); frontieres(g); noms(g, l, h); trait(g); return; }
      frontieres(g);
      const demi = Math.max(26 * z, 0.9);
      g.beginPath();
      for (let i = 0; i < RUES.length; i += 3) {
        const [px, py] = vers(RUES[i], RUES[i + 1]);
        if (px < -40 || py < -40 || px > l + 40 || py > h + 40) continue;
        const a = (RUES[i + 2] * Math.PI) / 180, dx = -Math.sin(a) * demi, dy = -Math.cos(a) * demi;
        g.moveTo(px - dx, py - dy); g.lineTo(px + dx, py + dy);
      }
      g.lineWidth = Math.max(1.6, Math.min(22, 17 * z)); g.strokeStyle = '#6a55a3'; g.stroke();
      g.lineWidth = Math.max(0.8, Math.min(18, 13 * z)); g.strokeStyle = '#b7a3e6'; g.stroke();
      trait(g);
    }
    function trait(g) {
      if (!V.but || !V.ici) return;
      if (V.route) {
        const t = V.route.points, a = vers(V.ici.x, V.ici.y);
        g.lineJoin = 'round'; g.lineCap = 'round'; g.beginPath(); g.moveTo(...a);
        const pas = Math.max(1, Math.floor(3 / (z * 9)));
        for (let i = V.route.ou; i < t.length; i += pas) g.lineTo(...vers(...t[i]));
        g.lineTo(...vers(...t[t.length - 1]));
        g.lineWidth = 8; g.strokeStyle = '#2a1550'; g.stroke(); g.lineWidth = 5; g.strokeStyle = '#b05cff'; g.stroke();
      } else {
        const a = vers(V.ici.x, V.ici.y), b = vers(V.but.x, V.but.y);
        g.setLineDash([7, 7]); g.beginPath(); g.moveTo(...a); g.lineTo(...b); g.lineWidth = 3; g.strokeStyle = '#ffcf7a'; g.stroke(); g.setLineDash([]);
      }
    }
    // Les quartiers, comme sur la carte du jeu : les plus grands d'abord, sans se chevaucher.
    function noms(g, l, h) {
      if (z < 0.05) return;
      const pris = []; g.textAlign = 'center'; g.font = '600 14px Inter, sans-serif'; g.lineJoin = 'round';
      for (const [nom, x, y] of FOND.noms) {
        const [px, py] = vers(x, y), w = g.measureText(nom).width / 2 + 12;
        if (px < -w || py < -10 || px > l + w || py > h + 10 || pris.some(([a, b, c]) => Math.abs(a - px) < c + w && Math.abs(b - py) < 26)) continue;
        pris.push([px, py, w]);
        g.lineWidth = 4; g.strokeStyle = '#1b1130c0'; g.strokeText(nom, px, py); g.fillStyle = '#fff'; g.fillText(nom, px, py);
      }
    }
    // Les pays, sous les rues : une teinte légère, un trait, et le nom au milieu quand on voit de loin.
    function frontieres(g) {
      g.lineJoin = 'round';
      for (const p of V.pays) {
        const t = p.trace.map(([x, y]) => vers(x, y));
        g.beginPath(); t.forEach((q, i) => (i ? g.lineTo(...q) : g.moveTo(...q))); g.closePath();
        g.globalAlpha = FOND ? 0.05 : 0.13; g.fillStyle = p.couleur; g.fill();
        g.globalAlpha = 0.8; g.strokeStyle = p.couleur; g.lineWidth = 2; g.stroke();
        if (z < 0.13) {
          g.globalAlpha = 0.95; g.textAlign = 'center'; g.font = '600 13px Inter, sans-serif'; g.fillStyle = '#f3edff';
          g.fillText(p.nom, ...vers(...p.milieu));
        }
      }
      g.globalAlpha = 1;
    }
    function poser() {
      const pris = [], l = L(), h = H(), e = [];
      const libre = (x, y) => !pris.some(([a, b]) => Math.abs(a - x) < 24 && Math.abs(b - y) < 24);
      const liste = V.lieux.filter((p) => !V.caches.has(p.type)).sort((a, b) => (b === choisi) - (a === choisi) || loin(a) - loin(b));
      for (const p of liste) {
        const [x, y] = vers(p.x, p.y), [nom, couleur, d] = GENRES[p.type] || ['', '#c9a8ff', 'M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16z'];
        if (x < -20 || y < -20 || x > l + 20 || y > h + 20 || !libre(x, y)) continue;
        pris.push([x, y]);
        const b = el('button', `epingle ${p === choisi ? 'choisie' : ''}`, dessin(d));
        b.style.cssText = `left:${x}px;top:${y}px;--c:${couleur}`; b.title = p.nom || nom; b.setAttribute('aria-label', p.nom || nom);
        b.addEventListener('click', (ev) => { ev.stopPropagation(); choisir(p); });
        e.push(b);
      }
      if (choisi && choisi.libre) { const [x, y] = vers(choisi.x, choisi.y), i = el('i', 'cible'); i.style.cssText = `left:${x}px;top:${y}px`; e.push(i); }
      if (V.but) { const [x, y] = vers(V.but.x, V.but.y), i = el('i', 'arrivee'); i.style.cssText = `left:${x}px;top:${y}px`; e.push(i); }
      for (const p of V.gens) {
        const [x, y] = vers(p.x, p.y); if (x < -20 || y < -20 || x > l + 20 || y > h + 20) continue;
        const i = el('i', 'passant', p.nom ? el('b', '', p.nom) : null); i.style.cssText = `left:${x}px;top:${y}px`; e.push(i);
      }
      for (const p of V.reperes.values()) {
        const [x, y] = vers(p.x, p.y); if (x < -20 || y < -20 || x > l + 20 || y > h + 20) continue;
        const b = el('button', 'epingle', p.dessin ? dessin(p.dessin) : null); b.style.cssText = `left:${x}px;top:${y}px;--c:${p.couleur || '#ffcf7a'}`; b.title = p.nom; b.setAttribute('aria-label', p.nom);
        b.addEventListener('click', (ev) => { ev.stopPropagation(); choisir(p); }); e.push(b);
      }
      if (V.ici) { const [x, y] = vers(V.ici.x, V.ici.y), i = el('i', 'fleche', dessin('M12 2l7 19-7-4.500L5 21z')); i.style.cssText = `left:${x}px;top:${y}px;transform:translate(-50%,-50%) rotate(${(-V.ici.h * 180) / Math.PI}deg)`; e.push(i); }
      epingles.replaceChildren(...e);
    }
    function route() {
      chemin.hidden = !V.but || !fiche.hidden;
      if (chemin.hidden) return;
      const non = el('button', 'doux', 'Arrêter'); non.addEventListener('click', () => aller(null));
      chemin.replaceChildren(el('span', '', el('b', '', V.but.nom || 'Destination'), el('small', '', `${metres(reste())} ${V.route ? 'par la route' : 'à vol d’oiseau'}`)), non);
    }
    const dessiner = () => { if (demande) return; demande = setTimeout(() => { demande = 0; if (!carte.isConnected) return; rues(); poser(); route(); }, 16); };
    function choisir(p) {
      choisi = p; fiche.hidden = !p; dessiner();
      if (!p) return;
      const en_route = V.but && Math.hypot(V.but.x - p.x, V.but.y - p.y) < 5;
      const b = el('button', en_route ? 'doux' : 'silver', en_route ? 'Arrêter' : 'Y aller');
      b.addEventListener('click', () => { aller(en_route ? null : p); choisir(null); });
      const non = el('button', 'doux', 'Fermer'); non.addEventListener('click', () => choisir(null));
      fiche.replaceChildren(el('span', '', el('b', '', p.nom), el('small', '', `${(GENRES[p.type] || [''])[0]}${p.type ? ' · ' : ''}à ${metres(loin(p))}`)), b, non);
    }
    function lister() {
      const la = Object.keys(GENRES).filter((t) => V.lieux.some((p) => p.type === t));
      filtres.replaceChildren(...la.map((t) => {
        const [nom, couleur, d] = GENRES[t], pres = V.lieux.filter((p) => p.type === t).sort((a, b) => loin(a) - loin(b))[0];
        const oeil = el('button', `filtre ${V.caches.has(t) ? 'non' : ''}`, dessin(d)); oeil.style.setProperty('--c', couleur);
        oeil.title = `${V.caches.has(t) ? 'Montrer' : 'Cacher'} : ${nom}`; oeil.setAttribute('aria-label', oeil.title);
        oeil.addEventListener('click', () => { if (V.caches.has(t)) V.caches.delete(t); else V.caches.add(t); lister(); dessiner(); });
        if (!grand) return oeil;
        const b = el('button', 'proche', el('b', '', nom), el('small', '', `Le plus proche à ${metres(loin(pres))}`));
        b.addEventListener('click', () => { V.caches.delete(t); suivi = false; cx = pres.x; cy = pres.y; z = Math.max(z, 0.3); lister(); choisir(pres); });
        return el('div', 'genre', oeil, b);
      }));
    }
    const zoomer = (f, px = L() / 2, py = H() / 2) => {
      const p = depuis(px, py); z = Math.max(FOND ? 0.045 : 0.03, Math.min(FOND ? 2.5 : 1.6, z * f));
      if (!suivi) { cx = p.x - (px - L() / 2) / z; cy = p.y + (py - H() / 2) / z; }
      dessiner();
    };
    for (const [t, nom, f] of [['+', 'Zoomer', () => zoomer(1.5)], ['−', 'Dézoomer', () => zoomer(1 / 1.5)], ['◎', 'Où je suis', () => { if (V.ici) { suivi = true; cx = V.ici.x; cy = V.ici.y; dessiner(); } }]]) {
      const b = el('button', '', t); b.title = nom; b.setAttribute('aria-label', nom); b.addEventListener('click', f); boutons.append(b);
    }
    carte.addEventListener('wheel', (e) => { e.preventDefault(); suivi = false; const r = carte.getBoundingClientRect(); zoomer(e.deltaY < 0 ? 1.25 : 0.8, e.clientX - r.left, e.clientY - r.top); }, { passive: false });
    let tient = null;
    epingles.addEventListener('mousedown', (e) => { tient = { x: e.clientX, y: e.clientY, cx, cy, bouge: false }; });
    const bouge = (e) => {
      const r = carte.getBoundingClientRect();
      viseur.hidden = !(e.target === epingles || e.target.closest('.epingle'));
      viseur.style.transform = `translate(${e.clientX - r.left}px,${e.clientY - r.top}px)`;
      viseur.classList.toggle('dessus', !!e.target.closest('.epingle'));
      if (!tient) return;
      if (!carte.isConnected) { tient = null; return; }
      const dx = e.clientX - tient.x, dy = e.clientY - tient.y;
      if (Math.hypot(dx, dy) > 4) tient.bouge = true;
      if (tient.bouge) { suivi = false; cx = tient.cx - dx / z; cy = tient.cy + dy / z; dessiner(); }
    };
    carte.addEventListener('mousemove', bouge);
    carte.addEventListener('mouseleave', () => { tient = null; viseur.hidden = true; });
    // ZQSD, comme sur la carte du jeu (la place des touches, quel que soit le clavier).
    const tenues = new Set(), SENS = { KeyW: [0, 1], KeyS: [0, -1], KeyA: [-1, 0], KeyD: [1, 0] };
    let glisse = 0;
    const glisser = () => {
      glisse = 0;
      if (!carte.isConnected || !tenues.size) { tenues.clear(); return; }
      for (const t of tenues) { cx += (SENS[t][0] * 11) / z; cy += (SENS[t][1] * 11) / z; }
      suivi = false; dessiner(); glisse = setTimeout(glisser, 16);
    };
    const touche = (e) => {
      if (!carte.isConnected || !carte.offsetParent) return;
      if (e.type === 'keyup') { tenues.delete(e.code); return; }
      if (!Object.hasOwn(SENS, e.code) || document.activeElement?.tagName === 'INPUT') return;
      tenues.add(e.code); if (!glisse) glisser();
    };
    addEventListener('keydown', touche); addEventListener('keyup', touche);
    addEventListener('blur', () => tenues.clear());
    carte.addEventListener('mouseup', (e) => {
      const t = tient; tient = null;
      if (!t || t.bouge || e.target !== epingles) return;
      const r = carte.getBoundingClientRect(), p = depuis(e.clientX - r.left, e.clientY - r.top);
      choisir({ ...p, z: V.ici ? V.ici.z : 3, nom: 'Point choisi', libre: true });
    });
    const moi = { maj(quoi) { if (!carte.isConnected) { V.plans.delete(moi); removeEventListener('keydown', touche); removeEventListener('keyup', touche); return; } if (suivi && V.ici) { cx = V.ici.x; cy = V.ici.y; } if (quoi === 'lieux') lister(); dessiner(); } };
    lister();
    // La taille n'est connue qu'une fois posée dans la page.
    setTimeout(() => { V.plans.add(moi); moi.maj('lieux'); }, 30);
    new ResizeObserver(dessiner).observe(carte);
    return tout;
  }
  // Le centre de la surface du pays : c'est là qu'on écrit son nom.
  function milieu(t) {
    let s = 0, x = 0, y = 0;
    t.forEach(([ax, ay], i) => { const [bx, by] = t[(i + 1) % t.length], k = ax * by - bx * ay; s += k; x += (ax + bx) * k; y += (ay + by) * k; });
    return s ? [x / (3 * s), y / (3 * s)] : t[0];
  }
  const MAISON = 'M12 2.500L22 11h-3v10h-5v-6h-4v6H5V11H2z';
  const RECU = {
    // Ce qui vient d'un métier, d'une maison… : cle, puis le point, ou rien pour l'enlever.
    repere: (m) => {
      const p = m.p;
      if (!p || !Number.isFinite(p.x) || !Number.isFinite(p.y)) V.reperes.delete(m.cle);
      else V.reperes.set(m.cle, { x: p.x, y: p.y, z: p.z || 3, nom: String(p.nom || 'Repère'), discret: !!p.maison, couleur: p.maison ? '#f0c6ff' : '#ffcf7a', dessin: p.maison ? MAISON : null });
      for (const q of [...V.plans]) q.maj();
    },
    pays: (m) => {
      const bon = (p) => p && Array.isArray(p.trace) && p.trace.length > 2 && /^#[0-9a-f]{6}$/i.test(p.couleur);
      V.pays = (Array.isArray(m.liste) ? m.liste : []).filter(bon).map((p) => ({ nom: String(p.nom), couleur: p.couleur, trace: p.trace, milieu: milieu(p.trace) }));
      for (const p of [...V.plans]) p.maj();
    },
    villes: (m) => { V.lieux = Array.isArray(m.liste) ? m.liste : []; for (const p of [...V.plans]) p.maj('lieux'); },
    gens: (m) => { V.gens = Array.isArray(m.liste) ? m.liste : []; for (const p of [...V.plans]) p.maj(); },
    ici: (m) => { const loin_de = !V.liste || Math.hypot(m.x - V.liste.x, m.y - V.liste.y) > 25; V.ici = m; if (loin_de) V.liste = m; suivre(); for (const p of [...V.plans]) p.maj(loin_de ? 'lieux' : ''); },
    trajet: (m) => { V.but = m.but || null; V.route = null; suivre(); for (const p of [...V.plans]) p.maj(); },
  };
  addEventListener('message', (e) => { const m = e.data; if (m && typeof m === 'object' && Object.hasOwn(RECU, m.type)) { RECU[m.type](m); V.version++; } });
  if (FOND) FOND.quand(() => { V.version++; for (const p of [...V.plans]) p.maj(); });
  window.Plan = { plan, aller, V, GENRES, reste: () => metres(reste()) };
})();
