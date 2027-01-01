// L'interface de Mirage en jeu. Elle ne décide de rien : client.lua lui dit quoi montrer, et ce que le joueur choisit
// repart en commandes (« /acheter soin ») que le serveur vérifie comme si elles étaient écrites dans le chat.
(() => {
  const $ = (id) => document.getElementById(id);
  const RESSOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'mirage-ui';
  const poster = (nom, corps = {}) => fetch(`https://${RESSOURCE}/${nom}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(corps) }).catch(() => {});
  // GTA dessine son image en 16/9 : sur un écran plus haut, il laisse une bande noire en haut et en bas. On reste dans l’image.
  const taille = () => {
    const haut = Math.min(innerHeight, (innerWidth * 9) / 16), page = document.documentElement.style;
    page.fontSize = `${(16 * haut) / 1080}px`; page.setProperty('--bande', `${(innerHeight - haut) / 2}px`);
  };
  taille(); addEventListener('resize', taille);

  // Tout texte passe par textContent : ce qu'un joueur écrit ne devient jamais du code.
  const el = (nom, attrs = {}, ...enfants) => {
    const e = document.createElement(nom);
    for (const [k, v] of Object.entries(attrs)) {
      if (k === 'clic') e.addEventListener('click', v);
      else if (v !== undefined && v !== null && v !== false) e.setAttribute(k, v === true ? '' : v);
    }
    e.append(...enfants.filter((x) => x !== null && x !== undefined && x !== false));
    return e;
  };
  const icone = (nom, classe) => {
    const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    const u = document.createElementNS('http://www.w3.org/2000/svg', 'use');
    u.setAttribute('href', `#i-${nom}`); if (classe) s.setAttribute('class', classe);
    s.append(u); return s;
  };
  const dollars = (n) => `${Math.floor(n || 0).toLocaleString('fr-FR')} $`;
  const metres = (m) => (m >= 1000 ? `${(m / 1000).toFixed(1).replace('.', ',')} km` : `${Math.round(m)} m`);

  let ouvert = null; // 'menu' | 'pause' | 'chat' | null
  let donnees = {};

  // ---------------------------------------------------------------- chat
  const RESTE = 9000, GARDE = 60;
  const passe = []; let ou = -1;
  function ligne({ genre = 'systeme', nom, texte }) {
    const l = el('div', { class: `ligne g-${['dire', 'action', 'annonce', 'systeme'].includes(genre) ? genre : 'systeme'}` }, el('i'),
      el('span', {}, genre === 'annonce' ? el('b', {}, 'ANNONCE') : nom ? el('b', {}, nom) : null, String(texte ?? '')));
    $('lignes').append(l);
    while ($('lignes').children.length > GARDE) $('lignes').firstChild.remove();
    montrer();
    setTimeout(() => { l.classList.add('vieille'); montrer(); }, RESTE);
  }
  // Huit lignes au plus pendant le jeu, quatorze quand on écrit.
  function montrer() {
    const toutes = [...$('lignes').children], max = ouvert === 'chat' ? 14 : 8;
    toutes.forEach((l, i) => { l.hidden = i < toutes.length - max || (ouvert !== 'chat' && l.classList.contains('vieille')); });
    document.querySelector('.haut-gauche').classList.toggle('la', ouvert === 'chat' || toutes.some((l) => !l.hidden));
  }
  const COMMANDES = [['/me', 'Décrire ce que tu fais'], ['/argent', 'Ton argent et ton métier'], ['/banque', 'depot ou retrait, puis le montant'], ['/virement', 'Numéro du joueur, puis le montant'], ['/facture', 'Numéro, montant, puis pourquoi'], ['/donner', 'Numéro du joueur, puis le montant'], ['/acheter', 'Un article, puis combien'], ['/utiliser', 'Un objet de ton sac'], ['/offrir', 'Numéro du joueur, objet, combien'],
    ['/metier', 'civil, livreur, police, eboueur, pompier, taxi'], ['/taxi', 'En service : prendre des clients'], ['/service', 'Prendre ou finir son service'], ['/carte', 'Regarder ta carte d’identité'], ['/montrer', 'Montrer ta carte à la personne en face'], ['/perso', 'Changer de personnage'], ['/livraison', 'Partir livrer depuis un dépôt'], ['/stop', 'Arrêter la livraison'], ['/recherches', 'Qui est recherché'], ['/aide', 'Toutes les commandes']];
  function aides() {
    const t = $('texte').value;
    const la = t.startsWith('/') && !t.includes(' ') ? COMMANDES.filter(([c]) => c.startsWith(t)).slice(0, 6) : [];
    $('aides').replaceChildren(...la.map(([c, quoi], i) => el('button', { type: 'button', class: i === 0 ? 'ici' : null, clic: () => finir(c) }, el('b', {}, c), el('span', {}, quoi))));
    $('aides').hidden = !la.length;
    $('canal').textContent = t.startsWith('/me ') ? 'Action' : t.startsWith('/') ? 'Commande' : 'Dire';
  }
  const finir = (c) => { $('texte').value = `${c} `; aides(); $('texte').focus(); };
  function chat(oui) {
    $('saisie').hidden = !oui; $('chat').classList.toggle('ecrit', oui);
    if (oui) { ouvert = 'chat'; ou = -1; $('texte').value = ''; aides(); $('texte').focus(); } else { $('aides').hidden = true; $('texte').blur(); if (ouvert === 'chat') ouvert = null; }
    montrer();
  }
  $('texte').addEventListener('input', aides);
  $('saisie').addEventListener('submit', (e) => {
    e.preventDefault();
    const texte = $('texte').value.trim();
    if (texte) { passe.unshift(texte); passe.length = Math.min(passe.length, 30); poster('dire', { texte }); }
    chat(false); poster('fermer');
  });

  // ---------------------------------------------------------------- HUD
  const JAUGES = [['sante', 'Santé', '#ff8fa3'], ['armure', 'Armure', '#c9a8ff'], ['faim', 'Faim', '#ffcf7a'], ['soif', 'Soif', '#8fd3ff'], ['essence', 'Essence', '#ff9d5c']];
  const jauges = {};
  for (const [cle, nom, c] of JAUGES) {
    const j = el('div', { class: 'jauge', role: 'img', 'aria-label': nom, style: `--c:${c}`, hidden: true });
    j.innerHTML = `<svg viewBox="0 0 50 50"><circle cx="25" cy="25" r="21" style="fill:#070412a6;stroke:#ffffff2e"/><circle class="plein" cx="25" cy="25" r="21" pathLength="100" transform="rotate(-90 25 25)"/><use href="#i-${cle}" x="14" y="14" width="22" height="22"/></svg>`;
    $('jauges').append(j); jauges[cle] = j;
  }
  function jauge(cle, v) {
    // Une jauge que le jeu ne donne pas ne se montre pas, plutôt que de montrer un chiffre inventé.
    const j = jauges[cle], la = typeof v === 'number' && Number.isFinite(v) && !(cle === 'armure' && v <= 0);
    j.hidden = !la; if (!la) return;
    const p = Math.max(0, Math.min(100, v));
    j.querySelector('.plein').setAttribute('stroke-dasharray', `${p} 200`);
    j.querySelector('.plein').style.opacity = p < 1 ? 0 : 1;
    j.classList.toggle('bas', p <= 20 && cle !== 'armure');
  }
  let argent = null;
  function compte(n, tout) {
    $('menu-argent').textContent = dollars(tout ?? n);
    if (typeof n !== 'number' || n === argent) return;
    const ecart = argent === null ? 0 : n - argent; argent = n;
    if (ecart > 0) window.son('argent');
    $('argent').replaceChildren(...(ecart ? [el('em', { class: ecart < 0 ? 'moins' : null }, `${ecart > 0 ? '+' : '−'}${dollars(Math.abs(ecart))}`)] : []), dollars(n));

  }
  function etoiles(n) {
    $('etoiles').replaceChildren(...(n > 0 ? [1, 2, 3, 4, 5].map((i) => icone('etoile', i > n ? 'non' : '')) : []));
  }
  // Le ciel du moment, dessiné : soleil ou lune, nuages, pluie, orage, brume, ouragan.
  const ns = (nom, a = {}, ...e) => { const x = document.createElementNS('http://www.w3.org/2000/svg', nom); for (const [k, v] of Object.entries(a)) x.setAttribute(k, v); x.append(...e); return x; };
  const soleil = (cx, cy, r) => [ns('circle', { cx, cy, r: r * 2.1, fill: 'url(#g-halo)' }),
    ns('g', { transform: `translate(${cx - 32} ${cy - 32})` }, ns('g', { class: 'rayons', stroke: '#ffd37a', 'stroke-width': r * .2, 'stroke-linecap': 'round' }, ...[...Array(8)].map((_, i) => ns('path', { d: `M32 ${32 - r * 1.38}V${32 - r * 1.78}`, transform: `rotate(${i * 45} 32 32)` })))),
    ns('circle', { cx, cy, r, fill: 'url(#g-soleil)' })];
  const lune = (cx, cy, r) => [ns('path', { fill: 'url(#g-lune)', d: `M${cx + r * .35} ${cy - r}A${r} ${r} 0 1 0 ${cx + r} ${cy + r * .4}A${r * .82} ${r * .82} 0 0 1 ${cx + r * .35} ${cy - r}z` }),
    ...[[cx + r * .95, cy - r * .75, 1.3], [cx + r * 1.35, cy - r * .1, .9]].map(([x, y, t]) => ns('circle', { cx: x, cy: y, r: t, fill: '#fff' }))];
  const nuage = (g, t = '') => ns('use', { href: '#p-nuage', fill: `url(#g-${g})`, transform: t });
  const gouttes = (n, l) => [...Array(n)].map((_, i) => ns('path', { class: 'goutte', d: `M${17 + (i * 32) / (n - 1)} ${46 + (i % 2) * 3}l-2.200 ${l}`, stroke: '#8fc7ff', 'stroke-width': 2.4, 'stroke-linecap': 'round' }));
  const CIEL = {
    soleil: (nuit) => (nuit ? lune(31, 32, 16) : soleil(32, 32, 13)),
    eclaircies: (nuit) => [...(nuit ? lune(42, 22, 12) : soleil(43, 23, 10)), nuage('nuage', 'translate(-3 8) scale(.92)')],
    nuages: () => [nuage('gris', 'translate(20 2) scale(.68)'), nuage('nuage', 'translate(-2 8) scale(.95)')],
    brume: () => [nuage('gris', 'translate(4 -4) scale(.86)'), ...[44, 51, 58].map((y, i) => ns('path', { class: 'brume', d: `M${12 + i * 3} ${y}h${38 - i * 5}`, stroke: '#d5cfe6', 'stroke-width': 3, 'stroke-linecap': 'round' }))],
    pluie: () => [...gouttes(4, 6), nuage('nuage', 'translate(3 -3) scale(.92)')],
    averse: () => [...gouttes(7, 9), nuage('gris', 'translate(3 -4) scale(.94)')],
    orage: () => [...gouttes(4, 6), nuage('gris', 'translate(3 -5) scale(.95)'), ns('path', { class: 'eclair', fill: 'url(#g-eclair)', d: 'M35 33l-11 15h7l-4 13 14-18h-8l5-10z' })],
    ouragan: () => [ns('g', { class: 'vent', fill: 'none', stroke: 'url(#g-nuage)', 'stroke-width': 5, 'stroke-linecap': 'round' }, ns('path', { d: 'M32 22a10 10 0 0 1 10 10c0 11-9 18-20 19' }), ns('path', { d: 'M32 42a10 10 0 0 1-10-10c0-11 9-18 20-19' })), ns('circle', { cx: 32, cy: 32, r: 4, fill: '#c9a8ff' })],
  };
  let ciel = 'soleil', nuit = false;
  const dessiner_ciel = () => $('astre').replaceChildren(...(CIEL[ciel] || CIEL.soleil)(nuit));
  // Le calendrier du jeu reste en 2019 : le jour affiché est le vrai, à l'heure de France comme le serveur.
  const jour_vrai = () => new Date().toLocaleDateString('fr-FR', { weekday: 'long', timeZone: 'Europe/Paris' }).toUpperCase();
  // Le volume monte d'un coup et redescend doucement ; chaque onde s'ouvre à son tour.
  let v_but = 0, v_la = 0, v_bat = 0, v_t = 0;
  function volume_voix(n) { v_but = n; if (!v_bat && (n || v_la)) { v_t = performance.now(); v_bat = requestAnimationFrame(onder); } }
  function onder(t) {
    const dt = Math.min(.1, Math.max(0, t - v_t) / 1000); v_t = t;
    v_la += (v_but - v_la) * Math.min(1, dt * (v_but > v_la ? 22 : 7));
    if (!v_but && v_la < .01) v_la = 0;
    [.08, .38, .7].forEach((seuil, i) => $('voix').style.setProperty(`--o${i + 1}`, Math.max(0, Math.min(1, (v_la - seuil) / .16)).toFixed(2)));
    v_bat = v_la || v_but ? requestAnimationFrame(onder) : 0;
  }
  const PORTEES = ['Tu chuchotes', 'Voix normale', 'Tu cries'];
  let voix_dite = null, fin_voix = 0;
  function etat(m) {
    for (const [cle] of JAUGES) if (cle in m) jauge(cle, m[cle]);
    if ('heure' in m) {
      const h = m.heure, deux = (x) => String(x).padStart(2, '0');
      $('horloge').hidden = typeof h !== 'number';
      if (typeof h === 'number') { $('heure').textContent = `${deux(h)}:${deux(m.minute || 0)}`; $('jour').textContent = jour_vrai(); const n = h < 6 || h >= 20; if (n !== nuit) { nuit = n; dessiner_ciel(); } }
    }
    if ('voix' in m) {
      // On se tait : le micro seul. On parle : une onde tout bas, deux normalement, trois quand on crie.
      const v = m.voix; $('voix').hidden = !v;
      if (v) {
        const dit = v.muet ? 'Micro coupé' : PORTEES[v.portee - 1] || 'Voix normale';
        if (dit !== voix_dite) {
          if (voix_dite !== null) { $('voix').classList.add('dit'); clearTimeout(fin_voix); fin_voix = setTimeout(() => $('voix').classList.remove('dit'), 2200); }
          voix_dite = dit; $('voix-nom').textContent = dit;
        }
        $('voix').classList.toggle('parle', !!v.parle); $('voix').classList.toggle('muet', !!v.muet);
        volume_voix(v.parle && !v.muet ? Math.min(1, Math.sqrt(v.son || 0) * 2.2) : 0);
      }
    }
    if ('carte_jeu' in m) document.body.classList.toggle('avec-carte', !!m.carte_jeu);
    if ('parleurs' in m) $('parleurs').replaceChildren(...(m.parleurs || []).slice(0, 6).map((n) => el('div', {}, n, icone('micro'))));
    if ('liquide' in m) { $('en-banque').textContent = `Banque ${dollars(m.banque)}`; compte(m.liquide, m.argent); } else if ('argent' in m) compte(m.argent);
    if ('arme' in m) { const a = m.arme; $('arme').hidden = !a; if (a) { $('arme-dessin').setAttribute('href', `#a-${a.dessin}`); $('arme-nom').textContent = a.nom; $('arme-n').textContent = a.n ?? ''; $('arme').classList.toggle('vide', a.n === 0); } }
    if ('metier' in m) $('metier').textContent = m.metier || '';
    if ('etoiles' in m) etoiles(m.etoiles || 0);
    if ('course' in m) { $('course').hidden = !m.course; if (m.course) { $('course-m').textContent = metres(m.course.m); $('course-p').textContent = dollars(m.course.prime); } }
    if ('meteo' in m && m.meteo !== ciel) { ciel = m.meteo; dessiner_ciel(); }
    if ('mission' in m) {
      const x = m.mission; $('mission').hidden = !x;
      if (x) {
        const s = Math.floor(x.temps || 0);
        $('mission-titre').textContent = x.titre || ''; $('mission-texte').textContent = x.texte || ''; $('mission-fin').textContent = x.fin || '';
        $('mission-gros').textContent = 'temps' in x ? `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}` : x.unite ? `${x.gros || 0} ${x.unite}` : metres(x.gros || 0);
        $('mission-part').parentElement.hidden = typeof x.part !== 'number'; $('mission-part').style.width = `${(x.part || 0) * 100}%`;
      }
    }
    if ('point' in m) lieu_ici = m.point;
    if ('action' in m) geste = m.action;
    if ('point' in m || 'action' in m) { const x = geste || lieu_ici; $('invite').hidden = !x; if (x) { $('invite-nom').textContent = x.nom; $('invite-aide').textContent = x.aide; } }
  }
  let lieu_ici = null, geste = null, fin_alerte = 0;
  function alerte(m) {
    $('alerte-titre').textContent = m.titre || ''; $('alerte-texte').textContent = m.texte || ''; $('alerte').hidden = false; window.son('alerte');
    clearTimeout(fin_alerte); fin_alerte = setTimeout(() => { $('alerte').hidden = true; }, 7000);
  }
  // ---------------------------------------------------------------- la carte d'identité, et les questions
  let fin_carte = 0;
  function carte({ c }) {
    clearTimeout(fin_carte); if (!c) { $('carte').hidden = true; return; }
    $('carte').replaceChildren(window.carteMirage(c));
    $('carte').hidden = false; $('carte').style.animation = 'none'; void $('carte').offsetWidth; $('carte').style.animation = '';
    fin_carte = setTimeout(() => { $('carte').hidden = true; }, 12000);
  }
  function question({ q }) {
    $('question').hidden = !q; if (!q) return;
    window.son('question');
    $('question-titre').textContent = q.titre || ''; $('question-texte').textContent = q.texte || ''; $('question-oui').textContent = q.oui; $('question-non').textContent = q.non;
    const t = $('question-temps'); t.style.animation = 'none'; void t.offsetWidth; t.style.animation = `vide ${q.duree || 20}s linear forwards`;
  }
  function note({ texte, genre }) {
    const n = el('div', { class: `note verre ${genre || ''}` }, String(texte ?? ''));
    window.son(['bien', 'mal', 'panne'].includes(genre) ? genre : 'note'); if (genre === 'panne') n.classList.add('mal');
    $('notes').append(n);
    while ($('notes').children.length > 4) $('notes').firstChild.remove();
    setTimeout(() => { n.classList.add('part'); setTimeout(() => n.remove(), 320); }, Math.min(9000, 3500 + String(texte).length * 45));
  }
  function voiture(m) {
    if (document.body.classList.contains('roule') !== !!m) {
      // En voiture, les avis se posent juste au-dessus du compteur ; à pied, en haut à droite.
      document.body.classList.toggle('roule', !!m); (m ? $('droite') : $('hud')).append($('notes'));
    }
    $('compteur').hidden = !m; if (!m) { usure = null; return; }
    const kmh = Math.round(Math.abs(m.vitesse) * 3.6), max = Math.max(160, (m.max || 60) * 3.6);
    $('kmh').textContent = kmh;
    $('aiguille').setAttribute('stroke-dasharray', `${Math.min(100, (kmh / max) * 100)} 200`);
    const tours = Math.max(0, Math.min(1, m.tours || 0));
    $('regime').setAttribute('stroke-dasharray', `${tours * 100} 200`); $('regime').style.opacity = tours < .02 ? 0 : 1; $('regime').classList.toggle('rouge', tours > .88);
    $('rapport').textContent = typeof m.rapport !== 'number' ? '' : m.rapport === 0 ? 'R' : m.rapport; $('rapport').hidden = typeof m.rapport !== 'number';
    // L'état : le plus abîmé des deux, moteur ou carrosserie, et les pneus crevés.
    const part = (v) => (typeof v === 'number' ? Math.max(0, Math.min(1, v)) : 1), moteur = part(m.moteur), caisse = part(m.caisse), pneus = m.pneus || 0;
    const couleur = (v) => (v > .7 ? '' : v > .4 ? 'use' : 'casse');
    $('mal-moteur').setAttribute('class', couleur(moteur)); $('mal-caisse').setAttribute('class', couleur(caisse)); $('mal-pneus').setAttribute('class', pneus ? 'casse' : '');
    const pire = Math.min(moteur, caisse), niveau = m.marche === false || pire <= .15 ? 3 : pire <= .4 || pneus ? 2 : pire <= .7 ? 1 : 0;
    $('sante-auto').className = `sante-auto n${niveau}`;
    $('etat-auto').textContent = niveau === 3 ? 'En panne' : pneus ? 'Pneu crevé' : niveau === 2 ? 'À réparer vite' : niveau === 1 ? 'À réparer' : `${Math.round(pire * 100)} %`;
    if (usure !== null && niveau > usure) note({ genre: niveau > 1 ? 'panne' : 'mal', texte: niveau === 3 ? 'Ta voiture est en panne. Un kit de réparation, en vente à la supérette, la remet en route.' : pneus ? 'Un pneu a crevé.' : niveau === 2 ? 'Ta voiture est très abîmée : répare-la vite.' : 'Ta voiture est abîmée : pense à la réparer.' });
    usure = niveau;
  }
  let usure = null;

  // ---------------------------------------------------------------- menu Mirage
  const commande = (texte) => poster('commande', { texte });

  let onglet = 'accueil', cible = null, montant = 500, vise = 0;
  const pres = (type) => (donnees.pres || {})[type];
  const lieu = (type, nom) => {
    const p = pres(type) || {};
    return el('span', { class: `pastille ${p.ici ? '' : 'loin'}` }, p.ici ? 'Tu y es' : p.m ? `${nom} à ${metres(p.m)}` : `Va à ${nom.toLowerCase()}`);
  };
  const tete = (titre, ...suite) => el('div', { class: 'tetiere' }, el('h1', { class: 'titre' }, titre), ...suite);
  const rang = (ic, titre, sous, fin, opt = {}) => el(opt.clic ? 'button' : 'div', { class: `rang ${opt.non ? 'non' : ''} ${opt.pris ? 'pris' : ''}`, 'data-v': opt.clic && !opt.non ? true : null, clic: opt.non ? undefined : opt.clic }, ic ? icone(ic) : null, el('span', {}, el('b', {}, titre), sous ? el('small', {}, sous) : null), ...[].concat(fin ?? []));
  const bouton = (texte, clic, classe = 'silver') => el('button', { class: classe, 'data-v': true, clic }, texte);

  const MAGASINS = [['boutique', 'Supérette', 'À boire, à manger, des soins, des outils', 'faim'], ['vetements', 'Vêtements', 'Essayer, payer, garder ses tenues', 'buste'], ['concession', 'Concessionnaire', 'Essayer une voiture, puis l’acheter', 'voiture'], ['armurerie', 'Armurerie', 'Permis de port d’arme obligatoire', 'armure']];
  const DESSIN = { eau: 'soif', soda: 'soif', cafe: 'soif', barre: 'faim', sandwich: 'faim', burger: 'faim', pansement: 'sante', soin: 'soin', reparation: 'reparer', gilet: 'gilet' };
  let panier = {}, magasin = null, plan = null;
  const VUES = {
    accueil: ['Accueil', () => {
      const c = donnees.course;
      return [tete(`Salut ${donnees.nom || ''}`),
        el('div', { class: 'cartes' },
          el('div', { class: 'carte' }, el('small', {}, 'SUR TOI'), el('b', {}, dollars(donnees.liquide || 0)), el('p', {}, `En banque : ${dollars(donnees.banque || 0)}`)),
          el('div', { class: 'carte' }, el('small', {}, 'MÉTIER'), el('b', {}, String(donnees.metier_nom || 'Civil').split(' · ')[0]), el('p', {}, (String(donnees.metier_nom).includes('en service') ? 'En service · ' : '') + ((donnees.compte || {}).prevu && donnees.compte.prevu.net ? `Paie du 1er : ${dollars(donnees.compte.prevu.net)}` : 'Payé le 1er du mois'))),
          el('div', { class: 'carte' }, el('small', {}, 'EN VILLE'), el('b', {}, `${(donnees.joueurs || []).length} joueur${(donnees.joueurs || []).length > 1 ? 's' : ''}`), el('p', {}, donnees.etoiles ? `Tu es recherché : ${donnees.etoiles} étoile(s)` : 'Tu n’es pas recherché'))),
        el('div', { class: 'liste' },
          rang('magasin', 'Magasins', 'Courses, habits, voitures, armurerie', lieu('boutique', 'Supérette'), { clic: () => aller('boutique') }),
          rang('metier', 'Agence des métiers', 'Livreur, policier, éboueur, pompier ou civil', lieu('metiers', 'Agence'), { clic: () => aller('metiers') }),
          c ? rang('etoile', 'Livraison en cours', `${metres(c.m)} · ${dollars(c.prime)} à l’arrivée`, bouton('Arrêter', () => commande('/stop'), 'doux')) : rang('mission', 'Livraison', 'Porte un colis et sois payé à l’arrivée', lieu('depot', 'Dépôt de livraison'), { clic: () => aller('livraison') }),
          rang('buste', 'Ma carte d’identité', 'La regarder, ou la montrer à quelqu’un tout près', [bouton('Montrer', () => { fermer(); commande('/montrer'); }, 'doux'), bouton('Regarder', () => { fermer(); commande('/carte'); }, 'doux')]),
          rang('micro', 'Téléphone', 'Messages, appels, banque, carte', el('kbd', {}, '↑'), { clic: () => { ouvert = null; $('menu').hidden = true; document.body.classList.remove('ouvert'); poster('tel_sortir'); } }),
          rang('gens', 'Changer de personnage', 'Tes trois personnages, leur allure et leurs habits', null, { clic: () => { fermer(); commande('/perso'); } }))];
    }],
    carte: ['Carte', () => { plan = plan || window.Plan.plan(true); return [plan]; }],
    sac: ['Sac', () => {
      const a = donnees.affaires || {}, s = a.sac || [], kg = (g) => `${(g / 1000).toFixed(1).replace('.', ',')} kg`;
      const voisins = (donnees.joueurs || []).filter((j) => !j.moi && j.m !== null && j.m !== undefined && j.m <= 5);
      return [tete('Mon sac', el('span', { class: 'pastille' }, `${kg(a.poids || 0)} sur ${kg(a.max || 20000)}`)),
        el('div', { class: 'charge' }, Object.assign(el('i'), { style: `width:${Math.min(100, ((a.poids || 0) / (a.max || 20000)) * 100)}%` })),
        el('div', { class: 'liste' },
          rang('buste', 'Carte d’identité', a.permis ? `Permis de port d’arme accordé` : 'Toujours sur toi', [bouton('Montrer', () => { fermer(); commande('/montrer'); }, 'doux'), bouton('Regarder', () => { fermer(); commande('/carte'); }, 'doux')]),
          ...s.map((o) => rang(DESSIN[o.cle] || 'sac', `${o.nom}${o.n > 1 ? ` × ${o.n}` : ''}`, o.main ? 'En main' : kg(o.poids * o.n), [
            bouton(o.arme ? (o.main ? 'Ranger' : 'Prendre') : 'Utiliser', () => commande(`/utiliser ${o.cle}`)),
            voisins[0] ? bouton(`Donner à ${voisins[0].nom.split(' ')[0]}`, () => commande(`/offrir ${voisins[0].id} ${o.cle} 1`), 'doux') : null,
            bouton('Jeter', () => commande(`/jeter ${o.cle} 1`), 'doux')].filter(Boolean), { pris: o.main }))),
        s.length ? null : el('p', { class: 'vide' }, 'Ton sac est vide. Les supérettes sont sur la carte.')].filter(Boolean);
    }],
    boutique: ['Magasins', () => {
      const a = donnees.affaires || {}, ici = MAGASINS.filter(([t]) => (pres(t) || {}).ici);
      if (!ici.length) return [tete('Magasins'), el('div', { class: 'liste' }, ...MAGASINS.map(([t, nom, texte, ic]) => rang(ic, nom, texte, lieu(t, nom))))];
      if (!ici.some(([t]) => t === magasin)) magasin = ici[0][0];
      const choix = ici.length > 1 ? el('div', { class: 'seg' }, ...ici.map(([t, nom]) => el('button', { 'data-v': true, class: t === magasin ? 'ici' : null, clic: () => { magasin = t; panier = {}; dessiner(); } }, nom))) : null;
      const titre = MAGASINS.find(([t]) => t === magasin)[1];
      if (magasin === 'vetements') return [tete(titre, choix), el('div', { class: 'liste' }, rang('buste', 'Essayer des habits', `${dollars(a.prix_habit || 80)} par pièce, payé seulement si tu gardes`, bouton('Entrer en cabine', () => { fermer(); commande('/essayer'); })))].filter(Boolean);
      if (magasin === 'concession') return [tete(titre, choix), el('div', { class: 'liste' }, ...(donnees.voitures || []).map((v) => { const cher = v.prix > (donnees.argent || 0); return rang('voiture', v.nom, cher ? `Il te manque ${dollars(v.prix - donnees.argent)}` : 'Plaque et papiers à ton nom', [el('em', {}, dollars(v.prix)), bouton('Essayer', () => { fermer(); commande(`/auto essayer ${v.cle}`); }, 'doux'), cher ? null : bouton('Acheter', () => commande(`/auto acheter ${v.cle}`))].filter(Boolean)); }))].filter(Boolean);
      const liste = (donnees.articles || []).filter((o) => o.ou === magasin), total = liste.reduce((t, o) => t + (panier[o.cle] || 0) * o.prix, 0), rayons = ['À manger', 'Boissons', 'Soins', 'Outils', 'Protection', 'Munitions', 'Armes'];
      const change = (o, n) => { panier[o.cle] = Math.max(0, Math.min(50, (panier[o.cle] || 0) + n)); dessiner(); };
      return [tete(titre, choix),
        magasin === 'armurerie' && !a.permis ? el('div', { class: 'liste' }, rang('armure', 'Permis de port d’arme', 'Carte d’identité et casier vierge depuis 7 jours', [el('em', {}, dollars(a.prix_permis || 1500)), bouton('Demander', () => commande('/permis'))])) : null,
        el('div', { class: 'etal' }, ...rayons.flatMap((r) => liste.filter((o) => o.rayon === r)).map((o) => {
          const n = panier[o.cle] || 0, bloque = o.permis && !a.permis;
          return el('div', { class: `produit ${n ? 'pris' : ''} ${bloque ? 'non' : ''}` }, icone(DESSIN[o.cle] || 'sac'), el('i', {}, o.rayon), el('b', {}, o.nom), el('em', {}, dollars(o.prix)),
            bloque ? el('small', {}, 'Permis obligatoire') : el('div', { class: 'compte-n' }, el('button', { 'aria-label': `Retirer ${o.nom}`, clic: () => change(o, -1) }, '−'), el('span', {}, n), el('button', { 'data-v': true, 'aria-label': `Ajouter ${o.nom}`, clic: () => change(o, 1) }, '+')));
        })),
        el('div', { class: 'caisse' }, el('span', {}, el('b', {}, dollars(total)), el('small', {}, total > (donnees.argent || 0) ? `Il te manque ${dollars(total - donnees.argent)}` : 'Liquide d’abord, puis ta carte')),
          total ? bouton('Vider', () => { panier = {}; dessiner(); }, 'doux') : null,
          el('button', { class: 'silver', 'data-v': true, disabled: !total || total > (donnees.argent || 0), clic: () => { commande(`/panier ${Object.entries(panier).filter(([, n]) => n).map(([c, n]) => `${c}:${n}`).join(' ')}`); panier = {}; dessiner(); } }, 'Payer'))].filter(Boolean);
    }],
    garage: ['Garage', () => {
      const a = donnees.affaires || {}, ici = (pres('garage') || {}).ici, l = a.autos || [];
      return [tete('Mes voitures', lieu('garage', 'Garage')), l.length ? el('div', { class: 'liste' }, ...l.map((v, i) => rang('voiture', v.nom, v.etat === 'dehors' ? 'En ville' : v.etat === 'fourriere' ? `À la fourrière : ${dollars(a.fourriere || 300)} pour la reprendre` : 'Au garage', [el('span', { class: 'plaque' }, v.plaque), ici ? (v.etat === 'dehors' ? bouton('Ranger', () => commande(`/auto ranger ${i + 1}`), 'doux') : bouton(v.etat === 'fourriere' ? 'Payer et sortir' : 'Sortir', () => { fermer(); commande(`/auto sortir ${i + 1}`); })) : null].filter(Boolean), { pris: v.etat === 'dehors' })))
        : el('p', { class: 'vide' }, 'Tu n’as pas encore de voiture. Le concessionnaire est sur la carte.')];
    }],
    metiers: ['Métiers', () => {
      const ici = (pres('metiers') || {}).ici;
      return [tete('Métiers', lieu('metiers', 'Agence')),
        el('div', { class: 'liste' }, ...(donnees.metiers || []).map((m) => rang({ police: 'armure', livreur: 'voiture', taxi: 'voiture', pompier: 'pompier', eboueur: 'eboueur' }[m.cle] || 'sante', m.nom, m.texte, [el('em', {}, m.salaire ? `${dollars(m.salaire)} / mois` : ''), m.cle === donnees.metier ? el('span', { class: 'pastille' }, 'Ton métier') : null].filter(Boolean),
          { pris: m.cle === donnees.metier, non: !ici && m.cle !== donnees.metier, clic: m.cle === donnees.metier ? undefined : () => commande(`/metier ${m.cle}`) })))];
    }],
    livraison: ['Missions', () => {
      const c = donnees.course, ici = (pres('depot') || {}).ici, m = donnees.missions || {}, v = m.valise, voisins = (donnees.joueurs || []).filter((j) => !j.moi && typeof j.m === 'number' && j.m <= 10);
      return [tete('Missions', lieu('depot', 'Dépôt de livraison')),
        el('div', { class: 'liste' },
          rang('etoile', v ? `La valise : ${dollars(v.prime)}` : 'La valise d’argent', v ? `${v.qui} en course. Le premier qui la livre gagne tout` : m.valise_prete ? 'Tous contre tous : trouve-la, porte-la, livre-la' : `La prochaine arrive dans ${m.attente_valise}`, v && v.dedans ? el('span', { class: 'pastille' }, 'En course') : null, { non: !v && !m.valise_prete, clic: v && v.dedans ? undefined : () => { fermer(); commande('/valise'); } }),
          rang('sante', 'Bagarre de bar', m.bagarre ? 'Suis le repère' : m.bagarre_prete ? 'Trois costauds à mettre au sol, 300 $' : 'Rien pour l’instant', m.bagarre ? bouton('Abandonner', () => commande('/bagarre'), 'doux') : null, { non: !m.bagarre && !m.bagarre_prete, clic: m.bagarre ? undefined : () => { fermer(); commande('/bagarre'); } }),
          rang('sac', 'Braquer la supérette', m.caisse ? (m.arme ? 'Tiens 60 secondes. La police est prévenue' : 'Prends une arme en main') : 'Va devant la caisse d’une supérette', null, { non: !m.caisse || !m.arme, clic: () => { fermer(); commande('/braquer'); } }),
          ...voisins.slice(0, 2).map((j) => rang('micro', `Duel avec ${j.nom}`, 'À mains nues : le premier au sol perd', [bouton('Sans mise', () => { fermer(); commande(`/duel ${j.id}`); }, 'doux'), bouton('500 $', () => { fermer(); commande(`/duel ${j.id} 500`); }, 'silver')])),
          c ? rang('voiture', `Colis à livrer à ${metres(c.m)}`, 'Suis le repère sur la carte', [el('em', {}, dollars(c.prime)), bouton('Arrêter', () => commande('/stop'), 'doux')], { pris: true })
          : rang('voiture', 'Partir livrer', ici ? 'Un colis, une adresse, et tu es payé à l’arrivée' : 'Va d’abord à un dépôt : il est sur la carte, onglet Mirage', null, { non: !ici, clic: () => commande('/livraison') }),
        rang('etoile', 'Le métier de livreur paie 25 % de plus', donnees.metier === 'livreur' ? 'C’est ton métier' : 'À prendre à l’agence des métiers', null))];
    }],
    service: ['Service', () => {
      const s = donnees.service || {}, ici = donnees.joueurs || [];
      const IC = { police: 'armure', pompier: 'pompier', eboueur: 'eboueur', taxi: 'voiture' };
      if (!s.quoi) return [tete('Prendre son service'), el('div', { class: 'liste' }, ...(s.liste || []).map((m) => rang(IC[m.cle], m.nom, m.texte, [m.en ? el('span', { class: 'pastille' }, `${m.en} en service`) : null, el('span', { class: `pastille ${m.ici ? '' : 'loin'}` }, m.ici ? 'Tu y es' : m.lieu)].filter(Boolean), { non: !m.ici, clic: () => commande(`/service ${m.cle}`) })))];
      const l = [];
      if (s.quoi === 'eboueur') l.push(s.tournee ? rang('eboueur', `Tournée : arrêt ${Math.min(s.tournee.i, s.tournee.n)} sur ${s.tournee.n}`, `${s.tournee.sacs} sacs chargés`, bouton('Arrêter', () => commande('/tournee'), 'doux'), { pris: true }) : rang('eboueur', 'Commencer une tournée', s.dehors ? 'Six arrêts en ville, 45 $ le sac et une prime au retour' : 'Sors d’abord ton camion', null, { non: !s.dehors, clic: () => commande('/tournee') }));
      if (s.quoi === 'taxi') l.push(rang('voiture', s.libre ? 'Tu es disponible' : 'Prendre des clients', s.libre ? 'La ville t’envoie du monde, reste au volant' : s.dehors ? 'Des gens de la ville, et les joueurs qui t’appellent' : 'Sors d’abord ton taxi, et monte dedans', s.libre ? bouton('Arrêter', () => commande('/taxi stop'), 'doux') : null, { pris: s.libre, non: !s.libre && !s.dehors, clic: s.libre ? null : () => commande('/taxi') }));
      if (s.quoi === 'eboueur' && !s.tournee) l.push(rang('micro', 'Rejoindre un collègue', 'Quatre par camion, à moins de 20 m du sien', null, { clic: () => commande('/rejoindre') }));
      if (s.quoi === 'pompier') l.push(rang('pompier', s.feux ? 'Un incendie est en cours' : 'Aucun feu pour l’instant', s.feux ? 'Suis le repère, gare le camion tout près, puis appuie sur E pour ouvrir l’eau' : 'La caserne t’appelle dès qu’il y en a un', null, { pris: s.feux }));
      if (s.quoi === 'police') l.push(s.appel ? rang('etoile', `Appel : ${s.appel}`, 'Retrouve le suspect, menotte-le, ramène-le', bouton('Abandonner', () => commande('/appel'), 'doux'), { pris: true }) : rang('etoile', 'Demander un appel', 'La radio en envoie aussi toute seule', null, { clic: () => commande('/appel') }));
      if (s.quoi === 'police') ici.filter((j) => (!j.moi || donnees.essai) && (j.moi || (j.m !== null && j.m !== undefined && j.m <= 8))).slice(0, 3).forEach((j) => {
        const pris = (s.menottes || []).includes(j.id);
        l.push(rang('micro', j.nom, pris ? 'Menotté' : 'À côté de toi', [bouton('Papiers', () => { fermer(); commande(`/controler ${j.id}`); }, 'doux'), bouton(pris ? 'Libérer' : 'Menotter', () => commande(`/menotter ${j.id}`), pris ? 'doux' : 'silver'), ...(pris ? [bouton('Escorter', () => commande(`/escorter ${j.id}`), 'doux'), bouton('Embarquer', () => commande(`/embarquer ${j.id}`), 'doux'), bouton('Sortir', () => commande(`/sortir ${j.id}`), 'doux'), bouton('Prison', () => commande(`/prison ${j.id} 3`), 'doux')] : [bouton('Amende 250 $', () => commande(`/amende ${j.id} 250`), 'doux')])], { pris }));
      });
      (s.vehicules || []).forEach((v, i) => l.push(rang('voiture', v, s.garage ? 'Sort au garage' : 'Va au garage pour le sortir', null, { non: !s.garage, clic: () => commande(`/vehicule ${i + 1}`) })));
      if (s.quoi === 'police' || s.quoi === 'pompier') l.push(rang(null, 'Poser devant toi', '20 objets au plus', [bouton('Cône', () => commande('/cone'), 'doux'), bouton('Barrière', () => commande('/barriere'), 'doux'), bouton('Ruban', () => commande('/ruban'), 'doux'), bouton('Ramasser', () => commande('/ramasser'), 'doux')]));
      l.push(rang('micro', 'Demander des renforts', 'Tes collègues en service voient où tu es', null, { clic: () => commande('/renforts') }));
      if (s.dehors) l.push(rang('voiture', 'Ranger le véhicule', null, null, { clic: () => commande('/ranger') }));
      l.push(rang(null, 'Fin de service', 'Tu reprends ta tenue', null, { clic: () => commande('/service') }));
      return [tete(s.nom, el('span', { class: 'pastille' }, 'En service')), el('div', { class: 'liste' }, ...l)];
    }],
    banque: ['Banque', () => {
      const c = donnees.compte || {}, ici = (pres('banque') || {}).ici, p = c.prevu || {}, h = (m) => `${Math.floor(m / 60)} h ${String(m % 60).padStart(2, '0')}`;
      const champ = el('input', { class: 'montant', inputmode: 'numeric', maxlength: 8, value: montant, 'aria-label': 'Montant' });
      champ.addEventListener('input', () => { champ.value = champ.value.replace(/\D/g, ''); montant = Number(champ.value) || 0; });
      const f = c.fiche, FM = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
      return [tete('Banque', lieu('banque', 'Banque')),
        el('div', { class: 'cartes' },
          el('div', { class: 'carte' }, el('small', {}, 'EN BANQUE'), el('b', {}, dollars(donnees.banque || 0)), el('p', {}, 'À l’abri si tu te fais voler')),
          el('div', { class: 'carte' }, el('small', {}, 'SUR TOI'), el('b', {}, dollars(donnees.liquide || 0)), el('p', {}, 'En liquide')),
          el('div', { class: 'carte' }, el('small', {}, 'PAIE DU 1ER DU MOIS'), el('b', {}, dollars(p.net || 0)), el('p', {}, c.salaire ? `${c.grade} · ${h(p.minutes || 0)} de service` : 'Prends un métier'))),
        el('div', { class: 'liste' },
          rang(null, 'Déposer ou retirer', ici ? 'Écris le montant, puis choisis' : 'Va à une banque : elle est sur la carte', [champ, bouton('Déposer', () => commande(`/banque depot ${montant}`)), bouton('Retirer', () => commande(`/banque retrait ${montant}`), 'doux')], { non: !ici }),
          rang(null, 'Tout déposer', 'Tout ton liquide va sur ton compte', null, { non: !ici || !donnees.liquide, clic: () => commande('/banque depot tout') }),
          f ? el('div', { class: 'fiche-paie' }, el('header', {}, el('b', {}, `Fiche de paie · ${FM[Number(f.mois.slice(5)) - 1]} ${f.mois.slice(0, 4)}`), el('em', {}, dollars(f.net))),
            ...Object.values(f.lignes || {}).map((l) => el('p', {}, el('span', {}, `${l.nom} · ${h(l.minutes)}`), el('span', {}, dollars(l.n)))),
            el('p', {}, el('span', {}, 'Salaire brut'), el('span', {}, dollars(f.brut))), el('p', {}, el('span', {}, 'Impôt de la ville'), el('span', {}, `− ${dollars(f.impot)}`)), el('p', { class: 'net' }, el('span', {}, 'Net versé'), el('span', {}, dollars(f.net)))) : null,
          ...(c.releve || []).map((l) => el('div', { class: 'mouvement' }, el('small', {}, l.q), el('span', {}, l.motif), el('em', { class: l.n < 0 ? 'moins' : null }, `${l.n < 0 ? '−' : '+'} ${dollars(Math.abs(l.n))}`))))].filter(Boolean);
    }],
    joueurs: ['Joueurs', () => {
      const autres = (donnees.joueurs || []).filter((j) => !j.moi);
      const choisi = autres.find((j) => j.id === cible);
      if (choisi) {
        const champ = el('input', { class: 'montant', inputmode: 'numeric', maxlength: 7, value: montant, 'aria-label': 'Montant' });
        champ.addEventListener('input', () => { champ.value = champ.value.replace(/\D/g, ''); montant = Number(champ.value) || 0; });
        return [tete(choisi.nom, el('span', { class: 'pastille' }, `N° ${choisi.id}`)),
          el('div', { class: 'liste' },
            rang(null, 'Argent', `${dollars(donnees.liquide || 0)} sur toi, ${dollars(donnees.banque || 0)} en banque`, [champ, bouton('Donner', () => { if (montant > 0) commande(`/donner ${choisi.id} ${montant}`); }), bouton('Virement', () => { if (montant > 0) commande(`/virement ${choisi.id} ${montant}`); }, 'doux'), bouton('Facture', () => { if (montant > 0) commande(`/facture ${choisi.id} ${montant}`); }, 'doux')]),
            rang('micro', choisi.muet ? 'Voix coupée pour toi' : 'Sa voix', 'Toi seul ne l’entends plus', bouton(choisi.muet ? 'Réentendre' : 'Couper', () => { choisi.muet = !choisi.muet; poster('muet', { id: choisi.id, muet: choisi.muet }); dessiner(); }, 'doux')),
            rang(null, 'Retour à la liste', null, null, { clic: () => { cible = null; vise = 0; dessiner(); } }))];
      }
      return [tete('Joueurs', el('span', { class: 'pastille' }, `${autres.length + 1} en ville`)),
        autres.length ? el('div', { class: 'liste' }, ...autres.map((j) => rang(null, j.nom, [j.metier, j.m ? metres(j.m) : null, j.etoiles ? `recherché, ${j.etoiles} étoile(s)` : null].filter(Boolean).join(' · '), el('em', {}, `N° ${j.id}`), { clic: () => { cible = j.id; vise = 0; dessiner(); } })))
          : el('p', { class: 'vide' }, 'Tu es seul en ville pour l’instant.')];
    }],
    reglages: ['Réglages', () => {
      const r = donnees.reglages || {};
      const choix = (cle, valeurs) => el('div', { class: 'seg' }, ...valeurs.map(([v, nom]) => el('button', { 'data-v': true, class: r[cle] === v ? 'ici' : null, clic: () => { r[cle] = v; donnees.reglages = r; poster('reglage', { cle, valeur: v }); applique(r); dessiner(); } }, nom)));
      const LANGUES = [['', 'Automatique'], ['fr', 'Français'], ['en', 'English'], ['de', 'Deutsch'], ['es', 'Español'], ['it', 'Italiano'], ['pl', 'Polski'], ['pt-BR', 'Português (Brasil)'], ['ru', 'Русский'], ['tr', 'Türkçe'], ['cs', 'Čeština'], ['zh-CN', '简体中文'], ['zh-TW', '繁體中文']];
      const la = Math.max(0, LANGUES.findIndex(([c]) => c === (r.langue || '')));
      const langue = (d) => { r.langue = LANGUES[(la + d + LANGUES.length) % LANGUES.length][0]; donnees.reglages = r; poster('reglage', { cle: 'langue', valeur: r.langue }); dessiner(); };
      return [tete('Réglages'),
        el('div', { class: 'liste' },
          rang(null, 'Langue', la ? null : 'Celle du launcher ou de Windows', el('div', { class: 'seg langue' }, el('button', { 'data-v': true, 'aria-label': 'Langue précédente', clic: () => langue(-1) }, '‹'), el('b', {}, LANGUES[la][1]), el('button', { 'data-v': true, 'aria-label': 'Langue suivante', clic: () => langue(1) }, '›'))),
          rang(null, 'Portée de ta voix', 'Jusqu’où on t’entend', choix('portee', [[1, 'Chuchoter'], [2, 'Normal'], [3, 'Crier']])),
          rang(null, 'Compteur de vitesse', null, choix('compteur', [[true, 'Affiché'], [false, 'Caché']])),
          rang(null, 'Sons des avis', 'Messages, alertes, argent', choix('sons', [[true, 'Activés'], [false, 'Coupés']])),
          rang(null, 'Heure et voix en haut à droite', null, choix('horloge', [[true, 'Affiché'], [false, 'Caché']])),
          rang(null, 'Chat', 'Les annonces restent visibles', choix('chat', [[true, 'Affiché'], [false, 'Caché']])))];
    }],
    admin: ['Admin', () => [tete('Admin', el('span', { class: 'pastille' }, `${donnees.points || 0} points sur la carte`)),
      el('div', { class: 'liste' },
        ...[['banque', 'Banque'], ['garage', 'Garage'], ['boutique', 'Supérette'], ['vetements', 'Magasin de vêtements'], ['armurerie', 'Armurerie'], ['concession', 'Concessionnaire'], ['metiers', 'Agence des métiers'], ['depot', 'Dépôt de livraison'], ['police', 'Commissariat'], ['eboueur', 'Dépôt de la propreté'], ['pompier', 'Caserne des pompiers']].map(([t, nom]) => rang(null, `Poser ici : ${nom}`, 'À l’endroit où tu es', null, { clic: () => commande(`/poser ${t}`) })),
        rang(null, 'Retirer le point le plus proche', 'À moins de 25 m', null, { clic: () => commande('/retirer') }))]],
  };
  const ICONES = { accueil: 'maison', carte: 'lieu', sac: 'sac', boutique: 'magasin', garage: 'voiture', metiers: 'metier', livraison: 'mission', service: 'armure', banque: 'banque', joueurs: 'gens', reglages: 'reglage', admin: 'etoile' };
  const visibles = () => Object.keys(VUES).filter((v) => v !== 'admin' || donnees.admin);
  function dessiner() {
    if (!visibles().includes(onglet)) onglet = 'accueil';
    $('onglets').replaceChildren(...visibles().map((v) => el('button', { class: v === onglet ? 'ici' : null, clic: () => aller(v) }, icone(ICONES[v] || 'etoile'), VUES[v][0])));
    $('menu-nom').textContent = donnees.nom || ''; $('menu-metier').textContent = donnees.metier_nom || 'Civil';
    // La carte garde sa place et son zoom tant qu'on la regarde.
    if (onglet === 'carte' && plan && $('vue').contains(plan)) return;
    if (onglet !== 'carte') plan = null;
    const haut = $('vue').scrollTop;
    $('vue').replaceChildren(...VUES[onglet][1]()); $('vue').scrollTop = haut;
    viser(vise);
  }
  const aller = (v) => { onglet = v; cible = null; vise = 0; $('vue').scrollTop = 0; $('vue').style.animation = 'none'; void $('vue').offsetWidth; $('vue').style.animation = ''; dessiner(); };
  const zone = () => (ouvert === 'pause' ? $('pause-choix') : $('vue'));
  function viser(i) {
    const tous = [...zone().querySelectorAll('[data-v]')];
    tous.forEach((e) => e.classList.remove('vise'));
    if (!tous.length) { vise = 0; return; }
    vise = Math.max(0, Math.min(tous.length - 1, i));
    tous[vise].classList.add('vise'); tous[vise].scrollIntoView({ block: 'nearest' });
  }
  function applique(r) {
    window.son.coupe = r.sons === false;
    $('chat').classList.toggle('coupe', r.chat === false); $('haut').hidden = r.horloge === false; $('compteur').style.visibility = r.compteur === false ? 'hidden' : '';
    $('lignes').style.visibility = r.chat === false ? 'hidden' : '';
  }

  // ---------------------------------------------------------------- pause, joueurs, mort
  let sur = false;
  const CHOIX = [['reprendre', 'Reprendre la partie'], ['menu', 'Menu Mirage'], ['carte', 'Carte'], ['reglages', 'Réglages du jeu'], ['touches', 'Touches du jeu'], ['quitter', 'Quitter le jeu']];
  function pause() {
    $('pause-serveur').textContent = donnees.serveur || 'Mirage Online';
    $('pause-choix').replaceChildren(...CHOIX.map(([cle, nom]) => el('button', { 'data-v': true, class: cle === 'quitter' ? 'fin' : null, clic: () => {
      if (cle === 'quitter' && !sur) { sur = true; pause(); viser(CHOIX.length - 1); return; }
      if (cle === 'menu' || cle === 'carte') return ouvrir('menu', cle);
      fermer(); if (cle !== 'reprendre') poster('jeu', { quoi: cle });
    } }, cle === 'quitter' && sur ? 'Appuie encore pour quitter' : nom)));
  }
  let ouvert_a = -9999; // la touche qui ouvre peut aussi arriver ici, un instant après : elle ne doit pas refermer
  function ouvrir(quoi, vue) {
    ouvert_a = performance.now();
    if (ouvert === 'chat') chat(false);
    ouvert = quoi; sur = false; vise = 0;
    $('menu').hidden = quoi !== 'menu'; $('pause').hidden = quoi !== 'pause'; $('joueurs').hidden = true;
    document.body.classList.toggle('ouvert', true);
    if (quoi === 'menu') { onglet = VUES[vue] ? vue : 'accueil'; cible = null; dessiner(); poster('menu'); } else { pause(); viser(0); }
  }
  function fermer(dire = true) {
    if (ouvert === 'chat') chat(false);
    ouvert = null; $('menu').hidden = $('pause').hidden = true; document.body.classList.remove('ouvert');
    if (dire) poster('fermer');
  }
  function joueurs(liste) {
    $('joueurs').hidden = !liste || !!ouvert; if (!liste) return;
    $('joueurs-n').textContent = `${liste.length}${donnees.max ? ` / ${donnees.max}` : ''}`;
    $('joueurs-liste').replaceChildren(...liste.map((j) => {
      const nom = el('span', {}, el('b', {}, j.nom)); if (j.parle) nom.append(icone('micro', 'parle')); for (let i = 0; i < (j.etoiles || 0); i++) nom.append(icone('etoile'));
      return el('div', { class: `membre ${j.moi ? 'moi' : ''}` }, el('span', {}, j.id), nom, el('span', {}, j.metier || ''), el('span', {}, j.moi ? 'toi' : j.m ? metres(j.m) : 'loin'), el('span', {}, typeof j.ping === 'number' ? j.ping : '-'));
    }));
  }

  addEventListener('keydown', (e) => {
    if (!ouvert) return;
    enMain(false);
    if (['Escape', 'F1', 'm', 'M'].includes(e.key) && ouvert !== 'chat' && (e.repeat || performance.now() - ouvert_a < 350)) { e.preventDefault(); return; }
    if (e.key === 'Escape') { e.preventDefault(); retour(); return; }
    if (ouvert === 'chat') {
      if (e.key === 'Tab') { e.preventDefault(); const c = $('aides').querySelector('b'); if (c && !$('aides').hidden) finir(c.textContent); }
      if (e.key === 'ArrowUp' || e.key === 'ArrowDown') { e.preventDefault(); ou = Math.max(-1, Math.min(passe.length - 1, ou + (e.key === 'ArrowUp' ? 1 : -1))); $('texte').value = passe[ou] || ''; aides(); }
      return;
    }
    const ecrit = document.activeElement?.tagName === 'INPUT';
    if (e.key === 'F1' && ouvert === 'menu') { e.preventDefault(); return fermer(); }
    if (e.key.toLowerCase() === 'm' && !ecrit && ouvert === 'menu' && onglet === 'carte') { e.preventDefault(); return fermer(); }
    if (e.key === 'ArrowDown') { e.preventDefault(); viser(vise + 1); } else if (e.key === 'ArrowUp') { e.preventDefault(); viser(vise - 1); }
    else if (e.key === 'Enter') { e.preventDefault(); zone().querySelectorAll('[data-v]')[vise]?.click(); }
    else if (ouvert === 'menu' && !ecrit && (e.key === 'ArrowRight' || e.key === 'ArrowLeft')) {
      e.preventDefault(); tourner(e.key === 'ArrowRight' ? 1 : -1);
    }
  });

  // ---------------------------------------------------------------- la manette (client.lua lit les boutons)
  const enMain = (oui) => document.body.classList.toggle('manette', !!oui);
  const retour = () => { if (ouvert === 'menu' && cible !== null) { cible = null; vise = 0; dessiner(); } else fermer(); };
  const tourner = (pas) => { const v = visibles(); aller(v[(v.indexOf(onglet) + pas + v.length) % v.length]); };
  function manette(b) {
    if (ouvert !== 'menu' && ouvert !== 'pause') return;
    enMain(true);
    if (document.activeElement?.tagName === 'INPUT') document.activeElement.blur();
    if (b === 'bas') viser(vise + 1);
    else if (b === 'haut') viser(vise - 1);
    else if (b === 'gauche' || b === 'droite') {
      const pas = b === 'droite' ? 1 : -1;
      // Chez un joueur, sur « Donner » : le montant. Ailleurs : le choix d'à côté.
      const champ = ouvert === 'menu' && vise === 0 ? $('vue').querySelector('.montant') : null;
      if (champ) { montant = Math.max(100, Math.min(9999900, (Math.floor(montant / 100) + pas) * 100)); champ.value = montant; } else if (ouvert === 'menu') viser(vise + pas);
    }
    else if (b === 'valider') zone().querySelectorAll('[data-v]')[vise]?.click();
    else if (b === 'retour') retour();
    else if (b === 'fermer') fermer();
    else if (ouvert === 'menu') tourner(b === 'apres' ? 1 : -1);
  }
  addEventListener('mousemove', (e) => { if (e.movementX || e.movementY) enMain(false); });

  // ---------------------------------------------------------------- ce que le jeu dit
  const RECU = {
    etat, ligne, note, alerte, carte, question, voiture: (m) => voiture(m.voiture),
    chat: () => chat(true),
    manette: (m) => manette(m.bouton),
    en_main: (m) => enMain(m.manette),
    ouvrir: (m) => ouvrir(m.quoi, m.vue),
    fermer: () => fermer(false),
    donnees: (m) => { donnees = { ...donnees, ...m.donnees }; compte(donnees.liquide ?? donnees.argent, donnees.argent); if (donnees.reglages) applique(donnees.reglages); if (ouvert === 'menu' && document.activeElement?.tagName !== 'INPUT') dessiner(); },
    joueurs: (m) => joueurs(m.liste),
    mort: (m) => { $('mort').hidden = !m.oui; if (m.oui) { fermer(); $('mort-par').textContent = m.par ? `Abattu par ${m.par}` : ''; } else $('mort-par').textContent = ''; },
    tueur: (m) => { $('mort-par').textContent = m.par ? `Abattu par ${m.par}` : ''; },
    sans_hud: (m) => { if (m.oui) fermer(false); document.body.classList.toggle('sans-hud', !!m.oui); },
    cacher: (m) => document.body.classList.toggle('jeu-pause', !!m.oui),
    au_choix: (m) => document.body.classList.toggle('au-choix', !!m.oui),
  };
  addEventListener('message', (e) => { const m = e.data; if (m && typeof m === 'object' && Object.hasOwn(RECU, m.type)) RECU[m.type](m); });
  dessiner_ciel(); jauge('sante', 100); compte(0); $('compte').hidden = false;
  poster('pret');
})();
