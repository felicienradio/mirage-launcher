// L'écran de chargement de Mirage : les photos et les musiques du panel, le volume, et où en est l'arrivée.
(() => {
  const $ = (id) => document.getElementById(id);
  const taille = () => { document.documentElement.style.fontSize = `${16 * Math.min(innerHeight / 1080, innerWidth / 1700)}px`; };
  taille(); addEventListener('resize', taille);
  // Les codes couleur de FiveM (^1, ^*) ne se lisent pas.
  const net = (s) => String(s ?? '').replace(/\^[0-9*_~=r]/g, '').trim();
  const garde = { lire(c, d) { try { return JSON.parse(localStorage.getItem(c)) ?? d; } catch { return d; } }, ecrire(c, v) { try { localStorage.setItem(c, JSON.stringify(v)); } catch { /* sans mémoire */ } } };
  const melange = (l) => { l = [...l]; for (let i = l.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [l[i], l[j]] = [l[j], l[i]]; } return l; };
  const du_panel = (u, dossier) => typeof u === 'string' && new RegExp(`^/files/${dossier}/[0-9]+\\.(jpg|png|mp3)$`).test(u);
  const { panel, photos: PHOTOS, musiques: MUSIQUES } = window.MEDIA;
  // La même page sert deux fois : dans la fenêtre du launcher qui couvre l'ouverture du jeu, puis sur le serveur. Photo et
  // musique suivent l'horloge, comme une radio : on passe de l'une à l'autre sans rien voir ni entendre.
  const COUVRE = window.COUVERTURE || null;
  const heure = () => Date.now() / 1000;

  // ---------------------------------------------------------------- la langue
  // Celle du launcher ; sinon celle de la dernière visite, puis celle du PC. Le français est la clé, « {} » ce qui change.
  function choisir(code) {
    const c = String(code || 'fr').replace('_', '-').toLowerCase(), base = c.split('-')[0];
    if (base === 'zh') return /hant|tw|hk|mo/.test(c) ? 'zh-TW' : 'zh-CN';
    if (base === 'pt') return 'pt-BR';
    return base === 'fr' || base in window.LANGUES ? base : 'en';
  }
  let langue = choisir(COUVRE?.langue || garde.lire('langue', navigator.language));
  const T = (fr, ...v) => { let n = 0; return ((window.LANGUES[langue] || {})[fr] ?? fr).replace(/\{(\d*)\}/g, (_, k) => v[k ? k - 1 : n++] ?? ''); };
  // Chaque texte posé se souvient de son français : la page se redit si la langue change en route.
  const dits = new Map();
  const dire = (id, fr, ...v) => { dits.set(id, [fr, v]); $(id).textContent = T(fr, ...v); };
  function parler() {
    document.documentElement.lang = langue;
    for (const [id, fr] of [['precedent', 'Précédente'], ['suivant', 'Suivante'], ['couper', 'Couper le son']]) $(id).title = T(fr);
    for (const [id, [fr, v]] of dits) $(id).textContent = T(fr, ...v);
  }
  dits.set('etape', ['Connexion au serveur', []]); parler();

  // ---------------------------------------------------------------- les photos
  const DUREE = 7000;
  const choisies = (l) => [...new Set(l.filter((u) => du_panel(u, 'slides')))].sort();
  let file = choisies(COUVRE?.photos?.length ? COUVRE.photos : garde.lire('photos', PHOTOS)), minuterie = 0, essais = 0;
  function photo() {
    clearTimeout(minuterie);
    if (!file.length) return;
    const img = new Image(), tour = Math.floor(heure() * 1000 / DUREE);
    img.onload = () => {
      essais = 0;
      const avant = [...$('photos').children];
      $('photos').append(img);
      img.getBoundingClientRect(); img.style.animationDelay = `${tour * DUREE - heure() * 1000}ms`; img.className = 'la';
      setTimeout(() => avant.forEach((a) => a.remove()), 2000);
      minuterie = setTimeout(photo, Math.max(300, (tour + 1) * DUREE - heure() * 1000));
    };
    img.onerror = () => { if (++essais < file.length) photo(); else minuterie = setTimeout(photo, 5000); }; // enlevée du panel, ou pas de réseau
    img.src = panel + file[(tour + essais) % file.length];
  }

  // ---------------------------------------------------------------- la musique
  const son = new Audio();
  let volume = garde.lire('volume', .5), coupe = garde.lire('coupe', false), liste = MUSIQUES, joue = -1, du = 'ici', fondu = 1, fini = false;
  const regler = () => {
    son.volume = coupe ? 0 : Math.max(0, Math.min(1, volume * volume * fondu));
    $('niveau').style.width = `${coupe ? 0 : volume * 100}%`; $('lecteur').classList.toggle('coupe', coupe || volume === 0);
    dire('etat-son', coupe || volume === 0 ? 'Son coupé' : 'En musique');
  };
  const mettre = (v) => { volume = Math.max(0, Math.min(1, v)); coupe = false; garde.ecrire('volume', volume); garde.ecrire('coupe', false); regler(); };
  const couper = () => { coupe = !coupe; garde.ecrire('coupe', coupe); regler(); };
  const adresse = (m) => (du_panel(m.url, 'music') ? panel + m.url : m.url);
  const changer = (pas) => { if (fini || !liste.length) return; son.onloadedmetadata = null; fondu = 1; joue = (joue + pas + liste.length) % liste.length; jouer(liste[joue]); };
  const suivante = () => changer(1);
  // Le premier morceau est pris en route, là où en est la « radio ».
  function en_route(l) {
    joue = Math.floor(heure() / 600) % l.length; fondu = 0;
    son.onloadedmetadata = () => { son.onloadedmetadata = null; if (son.duration > 0) son.currentTime = heure() % son.duration; const t = setInterval(() => { if (fini) return clearInterval(t); fondu = Math.min(1, fondu + .08); regler(); if (fondu === 1) clearInterval(t); }, 40); };
    jouer(l[joue]);
  }
  function jouer(m) { son.src = adresse(m); dire('morceau', m.titre); $('lecteur').hidden = false; regler(); son.play().catch(() => {}); }
  son.onended = suivante;
  son.onerror = () => { if (du === 'panel') { du = 'ici'; liste = melange(MUSIQUES); joue = -1; suivante(); } else $('lecteur').hidden = true; };
  // Celles du panel remplacent la nôtre dès que l'une d'elles est prête, sans blanc entre les deux.
  function musiques_du_panel(l) {
    l = l.filter((m) => m && du_panel(m.url, 'music')).map((m) => ({ titre: net(m.titre).slice(0, 80), url: m.url }));
    if (!l.length || du === 'panel') return;
    const depart = Math.floor(heure() / 600) % l.length;
    const essai = new Audio(); essai.preload = 'auto';
    essai.oncanplaythrough = () => { essai.oncanplaythrough = null; if (fini) return; du = 'panel'; liste = l; en_route(l); };
    essai.src = adresse(l[depart]);
  }
  // Le M : le vrai son quand le navigateur le laisse lire, sinon un mouvement inventé.
  son.crossOrigin = 'anonymous';
  const barres = [...$('niveaux').children], haut = barres.map(() => .12);
  let analyse = null, donnees = null;
  try {
    const ctx = new AudioContext();
    const brancher = () => { if (analyse || ctx.state !== 'running') return; analyse = ctx.createAnalyser(); analyse.fftSize = 512; analyse.smoothingTimeConstant = .72; donnees = new Uint8Array(analyse.frequencyBinCount); const s = ctx.createMediaElementSource(son); s.connect(analyse); analyse.connect(ctx.destination); };
    brancher(); ctx.onstatechange = brancher;
  } catch { /* sans analyse */ }
  const COUPES = [1, 2, 3, 4, 6, 9, 14, 22, 36, 60]; // du grave à l'aigu, du milieu du M vers ses bords
  const bas = Array(9).fill(1), pic = Array(9).fill(0); // chaque colonne se règle sur le morceau : son plus bas, son plus fort
  const PLACE = [4, 3, 5, 2, 6, 1, 7, 0, 8];
  (function battre(t) {
    if (fini && !fondu) return;
    const muet = coupe || volume === 0 || son.paused; let coup = 0;
    if (analyse) analyse.getByteFrequencyData(donnees);
    for (let k = 0; k < 9; k++) {
      let v = 0;
      if (!muet && analyse) { let n = 0; for (let q = COUPES[k]; q < COUPES[k + 1]; q++, n++) v += donnees[q]; v /= n * 255; bas[k] = Math.min(v, bas[k] + .0012); pic[k] = Math.max(v, pic[k] - .0012); v = pic[k] - bas[k] < .04 ? .2 : .15 + .85 * ((v - bas[k]) / (pic[k] - bas[k])) ** 1.4; }
      else if (!muet) v = .45 + .4 * Math.sin(t / (170 + k * 37) + k * 1.9);
      const b = PLACE[k]; haut[b] += (Math.max(.12, v) - haut[b]) * (v > haut[b] ? .5 : .14);
      barres[b].style.transform = `scaleY(${haut[b].toFixed(3)})`; if (k < 2) coup += haut[b] / 2;
    }
    $('ondes').style.setProperty('--b', muet ? 1 : (1 + coup * .09).toFixed(3));
    requestAnimationFrame(battre);
  })(0);
  $('suivant').onclick = suivante; $('precedent').onclick = () => changer(-1); $('couper').onclick = couper;
  const viser = (e) => { const b = $('volume').getBoundingClientRect(); mettre((e.clientX - b.left) / b.width); };
  let tient = false;
  $('volume').addEventListener('mousedown', (e) => { tient = true; viser(e); });
  addEventListener('mousemove', (e) => { if (tient) viser(e); }); addEventListener('mouseup', () => { tient = false; });
  $('lecteur').addEventListener('wheel', (e) => mettre(volume - Math.sign(e.deltaY) * .05));
  addEventListener('keydown', (e) => {
    if (e.key === 'ArrowUp' || e.key === 'ArrowRight') mettre(volume + .05);
    else if (e.key === 'ArrowDown' || e.key === 'ArrowLeft') mettre(volume - .05);
    else if (e.key.toLowerCase() === 'm') couper();
    else return;
    e.preventDefault();
  });

  // ---------------------------------------------------------------- où en est l'arrivée
  const ETAPES = { connect: 'Connexion au serveur', resources: 'Préparation de Mirage Online', world: 'Chargement de la ville', waiting: 'Presque prêt', ready: 'Bienvenue en ville' };
  let conseils = [], n = 0, minuteur = 0, titre = false;
  const conseil = () => { $('conseil').classList.add('cache'); setTimeout(() => { dire('conseil', conseils[n++ % conseils.length]); $('conseil').classList.remove('cache'); }, 350); };
  const RECU = {
    setup(m) {
      langue = choisir(m.langue || COUVRE?.langue || navigator.language); garde.ecrire('langue', langue); parler();
      if (m.title) { titre = true; $('titre').textContent = net(m.title); }
      if (m.tagline) dire('sous', net(m.tagline)); else if (m.player) dire('sous', 'Bienvenue, {}', net(m.player));
      conseils = melange((Array.isArray(m.tips) ? m.tips : []).map(String).filter(Boolean));
      clearInterval(minuteur);
      if (conseils.length) { conseil(); minuteur = setInterval(conseil, Math.max(3, Number(m.tipSeconds) || 7) * 1000); }
    },
    vimpServer(m) { RECU.info(m); },
    vimpConnecting(m) { if (m.message) dire('etape', net(m.message)); },
    info(m) {
      if (!titre && m.hostname) $('titre').textContent = net(m.hostname);
      if (m.players != null) dire('gens', ...(m.max > 0 ? ['{} / {} joueurs en ville', m.players, m.max] : ['{} en ville', m.players]));
      if (Array.isArray(m.photos)) {
        const l = m.photos.filter((u) => du_panel(u, 'slides'));
        if (l.length) { garde.ecrire('photos', l); if (l.some((u) => !file.includes(u)) || l.length !== file.length) { file = choisies(l); if (!$('photos').children.length) photo(); } }
      }
      if (Array.isArray(m.musiques)) musiques_du_panel(m.musiques);
    },
    state(m) {
      const p = Math.round(Math.max(0, Math.min(1, Number(m.progress) || 0)) * 100);
      $('pct').textContent = `${p} %`; $('barre').style.width = `${p}%`;
      dire('etape', ETAPES[m.phase] || ETAPES.resources);
    },
    hide() {
      fini = true; $('ecran').classList.add('parti');
      const t = setInterval(() => { fondu = Math.max(0, fondu - .05); regler(); if (!fondu) { clearInterval(t); son.pause(); } }, 60);
    },
  };
  addEventListener('message', (e) => { const m = e.data; if (m && Object.hasOwn(RECU, m.type)) RECU[m.type](m); });
  // La fenêtre du launcher monte doucement jusqu'à 14 % ; la page du serveur reprend là.
  const montrer = (p) => { $('pct').textContent = `${Math.round(p)} %`; $('barre').style.width = `${p}%`; };
  if (COUVRE) {
    dire('etape', 'Ouverture du jeu');
    if (COUVRE.nom) dire('sous', 'Bienvenue, {}', net(COUVRE.nom));
    window.debuter = () => { const t0 = heure(); setInterval(() => montrer(14 * (1 - Math.exp((t0 - heure()) / 6))), 200); photo(); en_route(liste); };
    window.partir = () => { fini = true; const t = setInterval(() => { fondu = Math.max(0, fondu - .12); regler(); if (!fondu) { clearInterval(t); son.pause(); } }, 40); };
  } else { montrer(14); photo(); en_route(liste); }
})();
