// L'interface de Mirage en jeu. Elle ne décide de rien : client.lua lui dit quoi montrer, et ce que le joueur choisit
// repart en commandes (« /acheter soin ») que le serveur vérifie comme si elles étaient écrites dans le chat.
(() => {
  const $ = (id) => document.getElementById(id);
  const RESSOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'mirage-ui';
  const poster = (nom, corps = {}) => fetch(`https://${RESSOURCE}/${nom}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(corps) }).catch(() => {});
  const taille = () => { document.documentElement.style.fontSize = `${(16 * innerHeight) / 1080}px`; };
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
  const COMMANDES = [['/me', 'Décrire ce que tu fais'], ['/argent', 'Ton compte et ton métier'], ['/donner', 'Numéro du joueur, puis le montant'], ['/acheter', 'soin, gilet, reparation, buggy, montagne'],
    ['/metier', 'civil, livreur, police'], ['/livraison', 'Partir livrer depuis un dépôt'], ['/stop', 'Arrêter la livraison'], ['/recherches', 'Qui est recherché'], ['/voiture', 'buggy ou montagne'], ['/aide', 'Toutes les commandes']];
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
  const JAUGES = [['sante', 'Santé', '#ff8fa3'], ['armure', 'Armure', '#c9a8ff'], ['faim', 'Faim', '#ffcf7a'], ['soif', 'Soif', '#8fd3ff']];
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
  function compte(n) {
    if (typeof n !== 'number' || n === argent) return;
    const ecart = argent === null ? 0 : n - argent; argent = n;
    $('argent').replaceChildren(...(ecart ? [el('em', { class: ecart < 0 ? 'moins' : null }, `${ecart > 0 ? '+' : '−'}${dollars(Math.abs(ecart))}`)] : []), dollars(n));
    $('menu-argent').textContent = dollars(n);
  }
  function etoiles(n) {
    $('etoiles').replaceChildren(...(n > 0 ? [1, 2, 3, 4, 5].map((i) => icone('etoile', i > n ? 'non' : '')) : []));
  }
  const JOURS = ['DIMANCHE', 'LUNDI', 'MARDI', 'MERCREDI', 'JEUDI', 'VENDREDI', 'SAMEDI'];
  const PORTEES = ['CHUCHOTER', 'VOIX', 'CRIER'];
  function etat(m) {
    for (const [cle] of JAUGES) if (cle in m) jauge(cle, m[cle]);
    if ('heure' in m) {
      const h = m.heure, deux = (x) => String(x).padStart(2, '0');
      $('horloge').hidden = typeof h !== 'number';
      if (typeof h === 'number') { $('heure').textContent = `${deux(h)}:${deux(m.minute || 0)}`; $('jour').textContent = JOURS[m.jour] || ''; $('astre').className = h < 6 || h >= 20 ? 'nuit' : ''; }
    }
    if ('voix' in m) {
      const v = m.voix; $('voix').hidden = !v;
      if (v) {
        $('voix').className = `${v.parle ? 'parle' : ''} ${v.muet ? 'muet' : ''}`;
        $('voix').style.setProperty('--son', Math.min(1, (v.son || 0) * 6));
        $('voix-nom').textContent = v.muet ? 'COUPÉE' : PORTEES[v.portee - 1] || 'VOIX';
        document.querySelectorAll('.barres i').forEach((b, i) => b.classList.toggle('la', i < v.portee));
      }
    }
    if ('parleurs' in m) $('parleurs').replaceChildren(...(m.parleurs || []).slice(0, 6).map((n) => el('div', {}, n, icone('micro'))));
    if ('argent' in m) compte(m.argent);
    if ('metier' in m) $('metier').textContent = m.metier || '';
    if ('etoiles' in m) etoiles(m.etoiles || 0);
    if ('course' in m) { $('course').hidden = !m.course; if (m.course) { $('course-m').textContent = metres(m.course.m); $('course-p').textContent = dollars(m.course.prime); } }
    if ('point' in m) { $('invite').hidden = !m.point; if (m.point) { $('invite-nom').textContent = m.point.nom; $('invite-aide').textContent = m.point.aide; } }
  }
  function note({ texte, genre }) {
    const n = el('div', { class: `note verre ${genre || ''}` }, String(texte ?? ''));
    $('notes').append(n);
    while ($('notes').children.length > 4) $('notes').firstChild.remove();
    setTimeout(() => { n.classList.add('part'); setTimeout(() => n.remove(), 320); }, Math.min(9000, 3500 + String(texte).length * 45));
  }
  function voiture(m) {
    $('compteur').hidden = !m; if (!m) return;
    const kmh = Math.round(Math.abs(m.vitesse) * 3.6), max = Math.max(120, (m.max || 60) * 3.6);
    $('kmh').textContent = kmh;
    $('aiguille').setAttribute('stroke-dasharray', `${Math.min(100, (kmh / max) * 100)} 200`);
    $('aiguille').style.opacity = kmh < 1 ? 0 : 1;
    const e = Math.max(0, Math.min(100, (m.moteur ?? 1000) / 10));
    $('etat-moteur').style.width = `${e}%`; $('etat-moteur').style.background = e > 60 ? '#a8ecc8' : e > 30 ? '#ffcf7a' : '#ff8fa3';
  }

  // ---------------------------------------------------------------- menu Mirage
  const commande = (texte) => poster('commande', { texte });
  const ICONES = { voiture: 'voiture', soin: 'soin', gilet: 'gilet', reparer: 'reparer' };
  let onglet = 'accueil', cible = null, montant = 500, vise = 0;
  const pres = (type) => (donnees.pres || {})[type];
  const lieu = (type, nom) => {
    const p = pres(type) || {};
    return el('span', { class: `pastille ${p.ici ? '' : 'loin'}` }, p.ici ? 'Tu y es' : p.m ? `${nom} à ${metres(p.m)}` : `Va à ${nom.toLowerCase()}`);
  };
  const tete = (titre, ...suite) => el('div', { class: 'tetiere' }, el('h1', { class: 'titre' }, titre), ...suite);
  const rang = (ic, titre, sous, fin, opt = {}) => el(opt.clic ? 'button' : 'div', { class: `rang ${opt.non ? 'non' : ''} ${opt.pris ? 'pris' : ''}`, 'data-v': opt.clic && !opt.non ? true : null, clic: opt.non ? undefined : opt.clic }, ic ? icone(ic) : null, el('span', {}, el('b', {}, titre), sous ? el('small', {}, sous) : null), ...[].concat(fin ?? []));
  const bouton = (texte, clic, classe = 'silver') => el('button', { class: classe, 'data-v': true, clic }, texte);

  const VUES = {
    accueil: ['Accueil', () => {
      const c = donnees.course;
      return [tete(`Salut ${donnees.nom || ''}`),
        el('div', { class: 'cartes' },
          el('div', { class: 'carte' }, el('small', {}, 'COMPTE'), el('b', {}, dollars(donnees.argent)), el('p', {}, `Prochain salaire dans ${Math.max(1, donnees.salaire_dans || 10)} min`)),
          el('div', { class: 'carte' }, el('small', {}, 'MÉTIER'), el('b', {}, donnees.metier_nom || 'Civil'), el('p', {}, `${dollars(donnees.salaire)} toutes les 10 min`)),
          el('div', { class: 'carte' }, el('small', {}, 'EN VILLE'), el('b', {}, `${(donnees.joueurs || []).length} joueur${(donnees.joueurs || []).length > 1 ? 's' : ''}`), el('p', {}, donnees.etoiles ? `Tu es recherché : ${donnees.etoiles} étoile(s)` : 'Tu n’es pas recherché'))),
        el('div', { class: 'liste' },
          rang('voiture', 'Boutique', 'Véhicules, soin, gilet, réparation', lieu('boutique', 'Boutique'), { clic: () => aller('boutique') }),
          rang('micro', 'Agence des métiers', 'Livreur, policier ou civil', lieu('metiers', 'Agence'), { clic: () => aller('metiers') }),
          c ? rang('etoile', 'Livraison en cours', `${metres(c.m)} · ${dollars(c.prime)} à l’arrivée`, bouton('Arrêter', () => commande('/stop'), 'doux')) : rang('etoile', 'Livraison', 'Porte un colis et sois payé à l’arrivée', lieu('depot', 'Dépôt'), { clic: () => aller('livraison') }))];
    }],
    boutique: ['Boutique', () => {
      const ici = (pres('boutique') || {}).ici;
      return [tete('Boutique', lieu('boutique', 'Boutique')),
        el('div', { class: 'liste' }, ...(donnees.articles || []).map((a) => {
          const cher = a.prix > (donnees.argent || 0);
          return rang(ICONES[a.quoi] || 'etoile', a.nom, !ici ? a.texte : cher ? `Il te manque ${dollars(a.prix - donnees.argent)}` : a.texte, el('em', {}, dollars(a.prix)), { non: !ici || cher, clic: () => commande(`/acheter ${a.cle}`) });
        }))];
    }],
    metiers: ['Métiers', () => {
      const ici = (pres('metiers') || {}).ici;
      return [tete('Métiers', lieu('metiers', 'Agence')),
        el('div', { class: 'liste' }, ...(donnees.metiers || []).map((m) => rang({ police: 'armure', livreur: 'voiture' }[m.cle] || 'sante', m.nom, m.texte, [el('em', {}, `${dollars(m.salaire)} / 10 min`), m.cle === donnees.metier ? el('span', { class: 'pastille' }, 'Ton métier') : null].filter(Boolean),
          { pris: m.cle === donnees.metier, non: !ici && m.cle !== donnees.metier, clic: m.cle === donnees.metier ? undefined : () => commande(`/metier ${m.cle}`) })))];
    }],
    livraison: ['Livraison', () => {
      const c = donnees.course, ici = (pres('depot') || {}).ici;
      return [tete('Livraison', lieu('depot', 'Dépôt')),
        el('div', { class: 'liste' }, c ? rang('voiture', `Colis à livrer à ${metres(c.m)}`, 'Suis le repère jaune sur la carte', [el('em', {}, dollars(c.prime)), bouton('Arrêter', () => commande('/stop'), 'doux')], { pris: true })
          : rang('voiture', 'Partir livrer', ici ? 'Un colis, une adresse, et tu es payé à l’arrivée' : 'Va d’abord à un dépôt : il est sur la carte, onglet Mirage', null, { non: !ici, clic: () => commande('/livraison') }),
        rang('etoile', 'Le métier de livreur paie 25 % de plus', donnees.metier === 'livreur' ? 'C’est ton métier' : 'À prendre à l’agence des métiers', null))];
    }],
    joueurs: ['Joueurs', () => {
      const autres = (donnees.joueurs || []).filter((j) => !j.moi);
      const choisi = autres.find((j) => j.id === cible);
      if (choisi) {
        const champ = el('input', { class: 'montant', inputmode: 'numeric', maxlength: 7, value: montant, 'aria-label': 'Montant' });
        champ.addEventListener('input', () => { champ.value = champ.value.replace(/\D/g, ''); montant = Number(champ.value) || 0; });
        return [tete(choisi.nom, el('span', { class: 'pastille' }, `N° ${choisi.id}`)),
          el('div', { class: 'liste' },
            rang(null, 'Donner de l’argent', `Tu as ${dollars(donnees.argent)}`, [champ, bouton('Donner', () => { if (montant > 0) commande(`/donner ${choisi.id} ${montant}`); })]),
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
      return [tete('Réglages'),
        el('div', { class: 'liste' },
          rang(null, 'Portée de ta voix', 'Jusqu’où on t’entend', choix('portee', [[1, 'Chuchoter'], [2, 'Normal'], [3, 'Crier']])),
          rang(null, 'Compteur de vitesse', null, choix('compteur', [[true, 'Affiché'], [false, 'Caché']])),
          rang(null, 'Heure et voix en haut à droite', null, choix('horloge', [[true, 'Affiché'], [false, 'Caché']])),
          rang(null, 'Chat', 'Les annonces restent visibles', choix('chat', [[true, 'Affiché'], [false, 'Caché']])))];
    }],
    admin: ['Admin', () => [tete('Admin', el('span', { class: 'pastille' }, `${donnees.points || 0} points sur la carte`)),
      el('div', { class: 'liste' },
        ...[['boutique', 'Boutique'], ['metiers', 'Agence des métiers'], ['depot', 'Dépôt de livraison']].map(([t, nom]) => rang(null, `Poser ici : ${nom}`, 'À l’endroit où tu es', null, { clic: () => commande(`/poser ${t}`) })),
        rang(null, 'Retirer le point le plus proche', 'À moins de 25 m', null, { clic: () => commande('/retirer') }))]],
  };
  const visibles = () => Object.keys(VUES).filter((v) => v !== 'admin' || donnees.admin);
  function dessiner() {
    if (!visibles().includes(onglet)) onglet = 'accueil';
    $('onglets').replaceChildren(...visibles().map((v) => el('button', { class: v === onglet ? 'ici' : null, clic: () => aller(v) }, VUES[v][0])));
    const haut = $('vue').scrollTop;
    $('vue').replaceChildren(...VUES[onglet][1]()); $('vue').scrollTop = haut;
    viser(vise);
  }
  const aller = (v) => { onglet = v; cible = null; vise = 0; $('vue').scrollTop = 0; dessiner(); };
  const zone = () => (ouvert === 'pause' ? $('pause-choix') : $('vue'));
  function viser(i) {
    const tous = [...zone().querySelectorAll('[data-v]')];
    tous.forEach((e) => e.classList.remove('vise'));
    if (!tous.length) { vise = 0; return; }
    vise = Math.max(0, Math.min(tous.length - 1, i));
    tous[vise].classList.add('vise'); tous[vise].scrollIntoView({ block: 'nearest' });
  }
  function applique(r) {
    $('chat').classList.toggle('coupe', r.chat === false); $('haut').hidden = r.horloge === false; $('compteur').style.visibility = r.compteur === false ? 'hidden' : '';
    $('lignes').style.visibility = r.chat === false ? 'hidden' : '';
  }

  // ---------------------------------------------------------------- pause, joueurs, mort
  let sur = false;
  const CHOIX = [['reprendre', 'Reprendre'], ['menu', 'Menu Mirage'], ['carte', 'Carte et pause du jeu'], ['reglages', 'Réglages du jeu'], ['touches', 'Touches du jeu'], ['quitter', 'Quitter le jeu']];
  function pause() {
    $('pause-serveur').textContent = donnees.serveur || 'Mirage Online';
    $('pause-choix').replaceChildren(...CHOIX.map(([cle, nom]) => el('button', { 'data-v': true, class: cle === 'quitter' ? 'fin' : null, clic: () => {
      if (cle === 'quitter' && !sur) { sur = true; pause(); viser(CHOIX.length - 1); return; }
      if (cle === 'menu') return ouvrir('menu');
      fermer(); if (cle !== 'reprendre') poster('jeu', { quoi: cle });
    } }, cle === 'quitter' && sur ? 'Appuie encore pour quitter' : nom)));
  }
  function ouvrir(quoi, vue) {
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
    if (e.key === 'Escape') { e.preventDefault(); retour(); return; }
    if (ouvert === 'chat') {
      if (e.key === 'Tab') { e.preventDefault(); const c = $('aides').querySelector('b'); if (c && !$('aides').hidden) finir(c.textContent); }
      if (e.key === 'ArrowUp' || e.key === 'ArrowDown') { e.preventDefault(); ou = Math.max(-1, Math.min(passe.length - 1, ou + (e.key === 'ArrowUp' ? 1 : -1))); $('texte').value = passe[ou] || ''; aides(); }
      return;
    }
    const ecrit = document.activeElement?.tagName === 'INPUT';
    if (e.key === 'F1' && ouvert === 'menu') { e.preventDefault(); return fermer(); }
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
    etat, ligne, note, voiture: (m) => voiture(m.voiture),
    chat: () => chat(true),
    manette: (m) => manette(m.bouton),
    en_main: (m) => enMain(m.manette),
    ouvrir: (m) => ouvrir(m.quoi, m.vue),
    fermer: () => fermer(false),
    donnees: (m) => { donnees = { ...donnees, ...m.donnees }; compte(donnees.argent); if (donnees.reglages) applique(donnees.reglages); if (ouvert === 'menu' && document.activeElement?.tagName !== 'INPUT') dessiner(); },
    joueurs: (m) => joueurs(m.liste),
    mort: (m) => { $('mort').hidden = !m.oui; if (m.oui) { fermer(); $('mort-par').textContent = m.par ? `Abattu par ${m.par}` : ''; } else $('mort-par').textContent = ''; },
    tueur: (m) => { $('mort-par').textContent = m.par ? `Abattu par ${m.par}` : ''; },
    cacher: (m) => document.body.classList.toggle('jeu-pause', !!m.oui),
  };
  addEventListener('message', (e) => { const m = e.data; if (m && typeof m === 'object' && Object.hasOwn(RECU, m.type)) RECU[m.type](m); });
  jauge('sante', 100); compte(0); $('compte').hidden = false;
  poster('pret');
})();
