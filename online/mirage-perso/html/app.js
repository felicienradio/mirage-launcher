// L'écran des personnages. client.lua tient l'état et le corps ; cette page le montre et renvoie les choix.
(() => {
  const $ = (id) => document.getElementById(id);
  const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'mirage-perso';
  const acte = (nom, d = {}) => fetch(`https://${RES}/acte`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ acte: nom, ...d }) }).catch(() => {});
  // GTA dessine son image en 16/9 : sur un écran plus haut, il laisse une bande noire en haut et en bas. On reste dans l’image.
  const taille = () => {
    const haut = Math.min(innerHeight, (innerWidth * 9) / 16), page = document.documentElement.style;
    page.fontSize = `${(16 * haut) / 1080}px`; page.setProperty('--bande', `${(innerHeight - haut) / 2}px`);
  };
  taille(); addEventListener('resize', taille);
  const el = (nom, attrs = {}, ...enfants) => {
    const e = document.createElement(nom);
    for (const [k, v] of Object.entries(attrs)) { if (k === 'clic') e.addEventListener('click', v); else if (v !== undefined && v !== null && v !== false) e.setAttribute(k, v === true ? '' : v); }
    e.append(...enfants.filter((x) => x !== null && x !== undefined && x !== false)); return e;
  };
  const FAMILLE = { heros: 'Héros du jeu', habitants: 'Habitants', soiree: 'Soirée', sport: 'Sport', plage: 'Plage', travail: 'Au travail' };
  const DETAIL = { neck_muscle: 'Cou', shoulder_muscle: 'Épaules', chest_muscle: 'Torse', biceps: 'Bras', belly_fat: 'Ventre', hip_width: 'Hanches', butt_size: 'Fesses', thigh_muscle: 'Cuisses', calf_muscle: 'Mollets' };
  const RAYON = { cheveux: 'Coiffure', couleur: 'Couleur des cheveux', hauts: 'T-shirts et débardeurs', chemises: 'Chemises', pulls: 'Pulls', sweats: 'Sweats', vestes: 'Vestes', gilets: 'Gilets', robes: 'Robes', combinaisons: 'Combinaisons', pantalons: 'Pantalons', shorts: 'Shorts', jupes: 'Jupes', collants: 'Collants', chaussures: 'Chaussures', chapeaux: 'Chapeaux', lunettes: 'Lunettes', masques: 'Masques', colliers: 'Colliers', montres: 'Montres', bracelets: 'Bracelets' };
  const TETE = ['cheveux', 'couleur'];
  const ONGLETS = ['Allure', 'Corps', 'Tête', 'Habits', 'Identité'];
  let e = null, onglet = 0, vise = 0, sur = false, avant = '';
  const VIDE = { prenom: '', nom: '', j: '', m: '', a: '', nation: 1, p1: '', p2: '' };
  let ident = { ...VIDE };
  const naissance = () => `${ident.a.padStart(4, '0')}-${ident.m.padStart(2, '0')}-${ident.j.padStart(2, '0')}`;
  const garder = () => acte('garder', { prenom: ident.prenom, nom: ident.nom, ne: naissance(), nation: e.nations[ident.nation], parents: [ident.p1.trim(), ident.p2.trim()] });
  const MOIS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
  const jolie = (ne) => { const [a, m, j] = ne.split('-').map(Number); return `${j === 1 ? '1er' : j} ${MOIS[m - 1]} ${a}`; };

  // Une ligne qu'on change avec les flèches : gauche, valeur, droite.
  const ligne = (titre, valeur, change, opt = {}) => {
    const r = el('div', { class: 'rang', 'data-v': true }, el('span', {}, el('b', {}, titre), opt.sous ? el('small', {}, opt.sous) : null),
      opt.oter ? el('button', { class: 'oter', clic: opt.oter }, 'Enlever') : null,
      el('div', { class: 'pas' }, el('button', { 'aria-label': 'Précédent', clic: () => change(-1) }, '‹'), el('em', {}, valeur, opt.part !== undefined ? el('span', { class: 'barre' }, Object.assign(el('i'), { style: `width:${opt.part * 100}%` })) : null), el('button', { 'aria-label': 'Suivant', clic: () => change(1) }, '›')));
    r.change = change; r.oter = opt.oter; return r;
  };
  const bouton = (texte, clic, classe = 'doux') => el('button', { class: classe, 'data-v': true, clic }, texte);
  const signe = (n) => (n > 0 ? `+${n}` : String(n));
  const corps = (titre, cle, v, bas, haut, pas, dit) => ligne(titre, dit || signe(v), (s) => acte('corps', { cle, valeur: Math.max(bas, Math.min(haut, v + s * pas)) }), { part: (v - bas) / (haut - bas) });
  const rayon = (r) => ligne(RAYON[r.cle] || r.cle, r.i ? `${r.i} / ${r.n}` : r.sans ? 'Rien' : 'D’origine', (pas) => acte('habit', { rayon: r.cle, pas }), { sous: `${r.n} modèles`, oter: r.oter && !r.sans ? () => acte('oter', { rayon: r.cle }) : null });

  const PAGES = [
    (p) => [el('div', { class: 'deux' }, bouton('Homme', () => acte('sexe', { sexe: 'm' }), `doux ${p.sexe === 'm' ? 'ici' : ''}`), bouton('Femme', () => acte('sexe', { sexe: 'f' }), `doux ${p.sexe === 'f' ? 'ici' : ''}`)),
      ligne('Style', FAMILLE[p.famille] || p.famille, (pas) => acte('famille', { pas })),
      ligne('Modèle', p.famille === 'heros' ? (p.sexe === 'm' ? 'Jason' : 'Lucia') : `${p.i} / ${p.sur}`, (pas) => acte('modele', { pas }), { sous: p.famille === 'heros' ? 'Le héros de l’histoire' : 'Une personne de la ville, avec ses habits' }),
      p.famille !== 'heros' ? bouton('Même style, autre visage', () => acte('tete')) : null,
      bouton('Au hasard', () => acte('hasard'))],
    (p) => [corps('Taille', 'taille', p.taille, 95, 115, 1, `${p.taille} %`), corps('Corpulence', 'gras', p.gras, -50, 50, 10), corps('Muscles', 'muscle', p.muscle, -50, 50, 10),
      ...e.details.map((d) => corps(DETAIL[d] || d, d, (p.detail || {})[d] || 0, -50, 50, 10))],
    (p) => p.rayons.filter((r) => TETE.includes(r.cle)).map(rayon),
    (p) => {
      // Une fois en ville, les habits s'achètent.
      if (e.liste[e.n - 1] && !e.cabine) return [el('p', { class: 'aide' }, 'Ses habits s’achètent en ville, dans un magasin de vêtements. Il est sur la carte.')];
      return [...(e.cabine ? [el('div', { class: 'deux' }, ...Array.from({ length: Math.min(6, e.cabine) }, (_, i) => bouton(`Tenue ${i + 1}`, () => acte('tenue', { n: i + 1 })))), el('p', { class: 'aide' }, 'Tes tenues gardées se remettent gratuitement. Un habit neuf coûte 80 $.')] : []),
        ...p.rayons.filter((r) => !TETE.includes(r.cle)).map(rayon)];
    },
    () => {
      const carte = (e.liste[e.n - 1] || {}).carte;
      if (carte) return [el('div', { class: 'fiche' }, el('small', {}, 'SUR SA CARTE D’IDENTITÉ'), el('b', {}, `${carte.prenom} ${carte.nom}`), el('p', {}, `Né${e.p.sexe === 'f' ? 'e' : ''} le ${jolie(carte.ne)}`), el('p', {}, `Nationalité ${carte.nation || 'américaine'}`), el('p', {}, `Parents : ${[].concat(Object.values(carte.parents || {})).join(' et ') || 'inconnus'}`), el('p', {}, `N° ${carte.numero}`)),
        el('p', { class: 'aide' }, 'L’identité ne change plus. Son allure, oui.')];
      const champ = (cle, id, max, vide, chiffres) => {
        const c = el('input', { id, maxlength: max, spellcheck: 'false', autocomplete: 'off', placeholder: vide, 'data-v': true, 'data-n': chiffres ? cle : null, 'aria-label': vide, value: ident[cle] });
        // Sur un clavier français, la rangée du haut donne les chiffres même sans Maj.
        if (chiffres) c.addEventListener('keydown', (k) => {
          const x = /^(?:Digit|Numpad)(\d)$/.exec(k.code || ''); if (!x || k.ctrlKey || k.altKey) return;
          k.preventDefault();
          const plein = c.selectionStart === c.selectionEnd && c.value.length >= max;
          if (!plein) { c.setRangeText(x[1], c.selectionStart, c.selectionEnd, 'end'); c.dispatchEvent(new Event('input')); }
        });
        c.addEventListener('input', () => {
          if (chiffres) c.value = c.value.replace(/\D/g, '');
          ident[cle] = c.value;
          // Jour, mois, année : passer au suivant tout seul.
          if (chiffres && c.value.length === max && cle !== 'a') $(cle === 'j' ? 'ne-m' : 'ne-a').focus();
        });
        return c;
      };
      return [el('label', { for: 'prenom' }, 'PRÉNOM'), champ('prenom', 'prenom', 16, 'Camille'), el('label', { for: 'nom' }, 'NOM'), champ('nom', 'nom', 20, 'Moreau'),
        el('label', { for: 'ne-j' }, 'DATE DE NAISSANCE'), el('div', { class: 'date' }, champ('j', 'ne-j', 2, 'Jour', true), champ('m', 'ne-m', 2, 'Mois', true), champ('a', 'ne-a', 4, 'Année', true)),
        ligne('Nationalité', e.nations[ident.nation], (pas) => { ident.nation = (ident.nation + pas + e.nations.length) % e.nations.length; dessiner(); }),
        el('label', { for: 'p1' }, 'SES PARENTS, SI TU VEUX'), champ('p1', 'p1', 36, 'Prénom Nom, ou inconnu'), champ('p2', 'p2', 36, 'Prénom Nom, ou inconnu'),
        el('p', { class: 'aide' }, 'Entre 18 et 90 ans. Tout cela sera sur sa carte, pour de bon.')];
    },
  ];
  function choix() {
    const l = e.liste[e.n - 1];
    const cases = e.liste.map((x, i) => el('button', { class: `case ${i + 1 === e.n ? 'ici' : ''} ${x ? '' : 'vide'}`, 'data-v': true, clic: () => (i + 1 === e.n && !x ? acte('creer') : acte('regarder', { n: i + 1 })) },
      el('i', {}, x ? x.nom[0].toUpperCase() : '+'), el('span', {}, el('b', {}, x ? x.nom : 'Emplacement libre'), el('small', {}, x ? (e.joue === i + 1 ? 'Tu joues avec' : x.profil.sexe === 'f' ? 'Femme' : 'Homme') : 'Crée un nouveau personnage'))));
    const bas = el('div', { class: 'bas' }, l ? bouton(e.joue === e.n ? 'Continuer' : 'Jouer', () => acte('jouer'), 'silver') : bouton('Créer mon personnage', () => acte('creer'), 'silver'),
      l ? bouton('Modifier', () => acte('creer')) : null,
      l && e.joue !== e.n ? bouton(sur ? `Appuie encore pour effacer ${l.nom}` : 'Effacer', () => { if (sur) { sur = false; acte('effacer'); } else { sur = true; dessiner(); } }, 'doux mal') : null);
    return [...cases, bas];
  }
  function dessiner() {
    if (!e) return;
    const creation = e.vue === 'creation' && e.p, cle = `${e.vue}/${e.n}`;
    if (cle !== avant) { avant = cle; sur = false; onglet = 0; if (creation) { vise = 0; ident = { ...VIDE }; } else vise = e.n - 1; }
    $('titre').textContent = creation && e.cabine ? 'Vêtements' : creation ? (e.liste[e.n - 1] ? 'Modifier' : 'Nouveau personnage') : 'Ton personnage';
    $('onglets').replaceChildren(...(creation && !e.cabine ? ONGLETS.map((t, i) => el('button', { class: i === onglet ? 'ici' : null, clic: () => aller(i) }, t)) : []));
    $('aide-cote').hidden = $('aide-tab').hidden = !creation;
    $('message').textContent = e.message || ''; $('attente').hidden = !e.occupe;
    document.querySelectorAll('[data-z]').forEach((b) => b.classList.toggle('ici', b.dataset.z === e.zoom));
    const ecrit = document.activeElement?.tagName === 'INPUT', haut = $('vue').scrollTop;
    if (ecrit && creation && onglet === 4) return;
    $('vue').replaceChildren(...(creation ? PAGES[onglet](e.p).filter(Boolean) : choix()));
    if (creation && e.cabine) $('vue').append(el('div', { class: 'bas' }, bouton('Payer et garder', garder, 'silver'), bouton('Sortir sans payer', () => acte('retour'))));
    else if (creation && onglet !== 4) $('vue').append(el('div', { class: 'bas' }, bouton('Suivant', () => aller(onglet + 1), 'silver'), bouton('Retour', () => acte('retour'))));
    else if (creation) $('vue').append(el('div', { class: 'bas' }, bouton('Enregistrer ce personnage', garder, 'silver'), bouton('Retour', () => acte('retour'))));
    $('vue').scrollTop = haut; viser(vise);
  }
  function aller(i) {
    if (e.cabine) return;
    onglet = (i + ONGLETS.length) % ONGLETS.length; vise = 0; $('vue').scrollTop = 0;
    document.activeElement?.blur?.(); acte('zoom', { vers: onglet === 2 ? 'visage' : 'corps' }); dessiner();
  }
  const tous = () => [...$('vue').querySelectorAll('[data-v]')];
  function viser(i) {
    const t = tous(); t.forEach((x) => x.classList.remove('vise')); if (!t.length) return;
    vise = Math.max(0, Math.min(t.length - 1, i)); t[vise].classList.add('vise'); t[vise].scrollIntoView({ block: 'nearest' });
  }
  function valider() { const x = tous()[vise]; if (!x) return; if (x.tagName === 'INPUT') x.focus(); else if (x.oter) x.oter(); else if (x.change) x.change(1); else x.click(); }
  // À la manette, jour, mois et année se règlent avec la croix.
  const BORNES = { j: [1, 31, 15], m: [1, 12, 6], a: [1937, 2008, 1996] };
  function cote(pas) { const x = tous()[vise]; if (x && x.dataset.n && document.body.classList.contains('manette')) { const [bas, max, milieu] = BORNES[x.dataset.n], v = Number(x.value) || 0; x.value = v ? Math.max(bas, Math.min(max, v + pas)) : milieu; ident[x.dataset.n] = x.value; } else if (x && x.change) x.change(pas); else if (x) viser(vise + pas); }
  const retour = () => { if (sur) { sur = false; dessiner(); } else acte('retour'); };

  addEventListener('keydown', (k) => {
    if (!e) return; document.body.classList.remove('manette');
    if (seance) { k.preventDefault(); if (k.key === 'Enter' || k.key === 'Escape') prendre(); return; }
    const ecrit = document.activeElement?.tagName === 'INPUT';
    if (k.key === 'Escape') { k.preventDefault(); if (ecrit) document.activeElement.blur(); else retour(); }
    else if (k.key === 'ArrowDown' || k.key === 'ArrowUp') { k.preventDefault(); if (ecrit) document.activeElement.blur(); viser(vise + (k.key === 'ArrowDown' ? 1 : -1)); }
    else if (k.key === 'Enter') { k.preventDefault(); if (ecrit) { const t = tous(), i = t.indexOf(document.activeElement); document.activeElement.blur(); viser(i + 1); valider(); } else valider(); }
    else if (k.key === 'Tab') { k.preventDefault(); if (e.vue === 'creation') aller(onglet + (k.shiftKey ? -1 : 1)); }
    else if (!ecrit && (k.key === 'ArrowLeft' || k.key === 'ArrowRight')) { k.preventDefault(); cote(k.key === 'ArrowRight' ? 1 : -1); }
  });
  function manette(b) {
    if (!e) return; document.body.classList.add('manette');
    if (seance) { if (b === 'valider' || b === 'retour') prendre(); return; }
    if (b === 'bas') viser(vise + 1); else if (b === 'haut') viser(vise - 1); else if (b === 'gauche') cote(-1); else if (b === 'droite') cote(1);
    else if (b === 'valider') valider(); else if (b === 'retour') retour();
    else if (b === 'avant' || b === 'apres') { if (e.vue === 'creation') aller(onglet + (b === 'apres' ? 1 : -1)); else acte('tourner', { pas: b === 'apres' ? 1 : -1 }); }
  }
  // Tourner autour du personnage : les boutons, ou glisser la souris.
  document.querySelectorAll('[data-t]').forEach((b) => b.addEventListener('click', () => acte('tourner', { pas: Number(b.dataset.t) })));
  document.querySelectorAll('[data-z]').forEach((b) => b.addEventListener('click', () => acte('zoom', { vers: b.dataset.z })));
  // ---------------------------------------------------------------- la séance photo, puis la carte remise
  let seance = false;
  function pose(m) {
    seance = 'pose'; document.body.classList.add('en-seance'); $('seance').hidden = false; $('remise').hidden = true; $('viseur').hidden = false;
    $('seance-dit').hidden = false; $('seance-dit').textContent = m.texte;
  }
  const eclair = () => { const f = $('eclair'); f.style.animation = 'none'; void f.offsetWidth; f.style.animation = 'eclair .7s ease-out'; };
  function remise(m) {
    seance = 'remise'; document.body.classList.add('en-seance'); $('seance').hidden = false; $('viseur').hidden = $('seance-dit').hidden = true;
    $('la-carte').replaceChildren(window.carteMirage(m.carte)); $('remise').hidden = false;
  }
  function fin_seance() { seance = false; document.body.classList.remove('en-seance'); $('seance').hidden = true; }
  const prendre = () => { if (seance === 'remise') { fin_seance(); acte('prise'); } };
  $('prendre').addEventListener('click', prendre);
  // La capture du jeu devient un petit portrait : le milieu de l'image, en 4 sur 5, éclairci si la scène est sombre.
  function portrait({ n, image }) {
    eclair();
    const i = new Image();
    i.onload = () => {
      const h = i.height, l = h * .8, c = document.createElement('canvas');
      c.width = 240; c.height = 300;
      const x = c.getContext('2d', { willReadFrequently: true }), poser = () => x.drawImage(i, (i.width - l) / 2, 0, l, h, 0, 0, 240, 300);
      poser();
      const p = x.getImageData(85, 75, 70, 85).data; let clair = 0;
      for (let k = 0; k < p.length; k += 4) clair += p[k] * .3 + p[k + 1] * .59 + p[k + 2] * .11;
      const gain = Math.max(1, Math.min(1.4, 100 / (clair / (p.length / 4) + 1)));
      if (gain > 1.05) { x.filter = `brightness(${gain.toFixed(2)})`; poser(); }
      fetch(`https://${RES}/photo`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ n, image: c.toDataURL('image/jpeg', .72) }) }).catch(() => {});
    };
    i.src = image;
  }
  let glisse = null, cumul = 0;
  addEventListener('mousedown', (m) => { if (!seance && !m.target.closest('main,#cadre')) { glisse = m.clientX; cumul = 0; } });
  addEventListener('mouseup', () => { glisse = null; });
  addEventListener('mousemove', (m) => {
    if (m.movementX || m.movementY) document.body.classList.remove('manette');
    if (glisse === null) return;
    cumul += (m.clientX - glisse) / innerHeight * 6; glisse = m.clientX;
    if (Math.abs(cumul) > 0.12) { acte('tourner', { pas: cumul }); cumul = 0; }
  });
  // Le chargement : le M se remplit vite puis de plus en plus doucement, et finit d'un coup quand l'endroit est prêt.
  let plein = 0, cible = 0, bat = 0, efface = 0;
  function voile(oui, texte) {
    clearTimeout(efface);
    const v = $('voile');
    if (oui) { if (!v.classList.contains('la')) plein = 0; cible = 0; $('voile-dit').textContent = texte || 'Chargement'; v.classList.add('la'); }
    else { if (!v.classList.contains('la')) return; cible = 1; efface = setTimeout(() => v.classList.remove('la'), 380); }
    cancelAnimationFrame(bat);
    const debut = performance.now(), depart = plein; let avant = debut;
    (function coule(t) {
      const dt = Math.min(.1, Math.max(0, t - avant) / 1000); avant = t;
      if (cible) plein += (1 - plein) * Math.min(1, dt * 11); else plein = depart + (.93 - depart) * (1 - Math.exp(-(Math.max(0, t - debut) / 1000) / 4.5));
      v.style.setProperty('--haut', `${(290 - 325 * plein).toFixed(1)}px`);
      if (v.classList.contains('la')) bat = requestAnimationFrame(coule);
    })(debut);
  }

  addEventListener('message', (x) => {
    const m = x.data; if (!m || typeof m !== 'object') return;
    if (m.type === 'montrer') { e = m; e.liste = [0, 1, 2].map((i) => (m.liste || [])[i] || null); document.body.classList.remove('rien'); dessiner(); }
    else if (m.type === 'page') { onglet = m.page; vise = 0; dessiner(); }
    else if (m.type === 'photo') portrait(m);
    else if (m.type === 'pose') pose(m);
    else if (m.type === 'voile') voile(!!m.oui, m.texte);
    else if (m.type === 'remise') remise(m);
    else if (m.type === 'fin_seance') fin_seance();
    else if (m.type === 'cacher') { fin_seance(); e = null; avant = ''; document.body.classList.add('rien'); } else if (m.type === 'manette') manette(m.bouton);
  });
})();
