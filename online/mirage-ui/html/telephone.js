// Le téléphone Mirage. Il montre ce que le serveur garde (messages, contacts, appels, banque) et lui renvoie les choix.
// Tout texte passe par textContent : ce qu'un joueur écrit ne devient jamais du code.
(() => {
  const NS = 'http://www.w3.org/2000/svg';
  const ressource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'mirage-ui';
  const poster = (nom, corps = {}) => fetch(`https://${ressource}/${nom}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(corps) }).catch(() => {});
  const serveur = (quoi, a, b, c) => poster('tel', { quoi, a, b, c });
  const commande = (texte) => poster('commande', { texte });
  const el = (nom, attrs = {}, ...e) => {
    const x = document.createElement(nom);
    for (const [k, v] of Object.entries(attrs)) { if (k === 'clic') x.addEventListener('click', v); else if (v !== undefined && v !== null && v !== false) x.setAttribute(k, v === true ? '' : v); }
    x.append(...e.flat().filter((y) => y !== null && y !== undefined && y !== false)); return x;
  };
  const trace = (d) => { const s = document.createElementNS(NS, 'svg'), p = document.createElementNS(NS, 'path'); s.setAttribute('viewBox', '0 0 24 24'); p.setAttribute('d', d); p.setAttribute('fill-rule', 'evenodd'); s.append(p); return s; };
  const dollars = (n) => `${Math.floor(n || 0).toLocaleString('fr-FR')} $`;
  const deux = (n) => String(n).padStart(2, '0');
  const quand = (q) => { const d = new Date(q * 1000), a = new Date(); return d.toDateString() === a.toDateString() ? `${deux(d.getHours())}:${deux(d.getMinutes())}` : `${deux(d.getDate())}/${deux(d.getMonth() + 1)}`; };

  const P = {
    tel: 'M6.500 2.500l3.500 1 1 4.500-2.500 2a13 13 0 0 0 5.500 5.500l2-2.500 4.500 1 1 3.500c.2 2-1.300 4-3.500 4C10 21.500 2.500 14 2.500 6c0-2.200 2-3.700 4-3.500z',
    sms: 'M4 3h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2h-8l-6 5v-5H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z',
    contacts: 'M12 3a4.500 4.500 0 1 1 0 9 4.500 4.500 0 0 1 0-9zM3 21c0-4.500 4-7 9-7s9 2.500 9 7z',
    plan: 'M12 2a7 7 0 0 1 7 7c0 5-7 13-7 13S5 14 5 9a7 7 0 0 1 7-7zm0 4.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 0 0 0-5z',
    banque: 'M12 2l10 5v2H2V7zM4 11h3v7H4zm6.500 0h3v7h-3zM17 11h3v7h-3zM2 19.500h20V22H2z',
    garage: 'M5.500 6h13l2.500 6v7h-3v-2H6v2H3v-7zM7 8l-1.500 4h13L17 8zM6.500 13.500a1.300 1.300 0 1 0 0 2.600 1.300 1.300 0 0 0 0-2.600zm11 0a1.300 1.300 0 1 0 0 2.600 1.300 1.300 0 0 0 0-2.600z',
    emploi: 'M9 3h6a2 2 0 0 1 2 2v2h5v13H2V7h5V5a2 2 0 0 1 2-2zm0 2v2h6V5z',
    sos: 'M10 3h4l1.300 5H18l2 13H4L6 8h2.700zM11 10v3H8v2.500h3v3h2.500v-3h3V13h-3v-3z',
    identite: 'M2 5h20v14H2zm5.500 2.500a2.300 2.300 0 1 0 0 4.600 2.300 2.300 0 0 0 0-4.600zM4 16.500h7c0-2-1.500-3.300-3.500-3.300S4 14.500 4 16.500zM13.500 9H20v1.700h-6.500zm0 4H20v1.700h-6.500z',
    reglages: 'M10.500 2h3l.6 2.700 2 .9 2.400-1.500 2.100 2.100-1.500 2.400.9 2 2.700.6v3l-2.700.6-.9 2 1.500 2.400-2.100 2.100-2.400-1.500-2 .9-.6 2.700h-3l-.6-2.700-2-.9-2.400 1.500-2.100-2.100 1.500-2.400-.9-2L1.300 14v-3l2.700-.6.9-2-1.500-2.400L5.500 4l2.400 1.500 2-.9zM12 8.500a3.500 3.500 0 1 0 0 7 3.500 3.500 0 0 0 0-7z',
    retour: 'M15.500 4l2 2-6 6 6 6-2 2-8-8z', envoi: 'M3 3l19 9-19 9 3-8 8-1-8-1z', plus: 'M10.500 4h3v6.500H20v3h-6.500V20h-3v-6.500H4v-3h6.500z', fin: 'M12 8c4 0 7.500 1.200 9.500 3.500v4l-5 .5-.7-3.200a15 15 0 0 0-7.600 0L7.500 16l-5-.5v-4C4.500 9.200 8 8 12 8z',
  };
  const APPLIS = [
    ['banque', 'Banque', '#1d9bf0,#0b5cad'], ['garage', 'Voitures', '#8f7bff,#4b36c9'], ['emploi', 'Travail', '#c58bff,#7a3fd1'], ['sos', 'Urgences', '#ff6b7d,#c5213d'],
    ['identite', 'Identité', '#ffb36b,#d9672a'], ['reglages', 'Réglages', '#8b8a9b,#4d4b5e'],
    ['tel', 'Téléphone', '#5fdc8c,#1f9d53'], ['sms', 'Messages', '#6ee7a8,#17a06a'], ['contacts', 'Contacts', '#b9b3cc,#77708f'], ['plan', 'Carte', '#ff8fc7,#c13f8c'],
  ];
  const FONDS = { violet: 'radial-gradient(120% 70% at 20% 0,#7a4be0,transparent 60%),radial-gradient(120% 70% at 100% 100%,#d0559e,transparent 60%),#1a0f33', nuit: 'radial-gradient(130% 60% at 50% 110%,#4b2fa8,transparent 70%),linear-gradient(#07041a,#160c33)', aube: 'linear-gradient(170deg,#ff9d7a,#c9559f 45%,#40208a)', lagon: 'linear-gradient(170deg,#2a1a63,#2a6fb8 60%,#4fd0c0)' };

  let supp = [], pages = {};
  let sorti = false, ecran = 'accueil', fil = null, D = {}, jeu = {}, appel = null, debut = 0, heure = '--:--', saisie = {}, vise = 0;
  let fond = 'violet', muet = false;
  try { fond = localStorage.getItem('tel-fond') || 'violet'; muet = localStorage.getItem('tel-muet') === '1'; } catch { /* pas de mémoire */ }
  if (!FONDS[fond]) fond = 'violet';
  const boite = el('div', { id: 'telephone' }), vue = el('div', { class: 't-vue' }), barre = el('div', { class: 't-barre' }), bas = el('button', { class: 't-bas', 'aria-label': 'Accueil', clic: () => ouvrir('accueil') }), avis = el('div', { id: 'tel-avis' });
  boite.append(el('div', { class: 't-ecran' }, barre, vue, bas)); document.body.append(boite, avis);
  const nom_de = (num) => ((D.contacts || []).find((c) => c.num === num) || {}).nom || num;
  const non_lus = () => (D.fils || []).reduce((t, f) => t + (f.non_lus || 0), 0);

  function ouvrir(e, f = null) { ecran = e; fil = f; vise = 0; dessiner(true); if (e.startsWith('app:')) agir_app(e.slice(4), 'ouvrir'); if (e === 'sms' && f) serveur('lu', f); if (e === 'emploi' && !f) emploi('demande'); }
  // Clavier français : dans un champ de chiffres, la touche « ( » écrit 5 sans tenir Maj.
  const AZERTY = { '&': 1, 'é': 2, '"': 3, "'": 4, '(': 5, '-': 6, 'è': 7, '_': 8, 'ç': 9, 'à': 0 };
  // Un champ garde ce qu'on a tapé quand l'écran se redessine.
  const champ = (cle, attrs = {}) => {
    const c = el('input', { value: saisie[cle] || '', autocomplete: 'off', spellcheck: 'false', 'data-c': cle, ...attrs });
    c.addEventListener('input', () => { if (attrs.inputmode === 'numeric' && !attrs.numero) c.value = c.value.replace(/\D/g, (x) => AZERTY[x] ?? ''); saisie[cle] = c.value; });
    c.addEventListener('focus', () => poster('tel_ecrit', { oui: true }));
    c.addEventListener('blur', () => setTimeout(() => { if (!boite.contains(document.activeElement) || document.activeElement.tagName !== 'INPUT') poster('tel_ecrit', { oui: false }); }, 60));
    return c;
  };
  const tete = (titre, vers, ...fin) => el('header', {}, el('button', { class: 't-rond', 'aria-label': 'Retour', clic: () => (typeof vers === 'function' ? vers() : ouvrir(vers || 'accueil')) }, trace(P.retour)), el('h2', {}, titre), ...fin);
  const rond = (d, nom, clic, classe = '') => el('button', { class: `t-rond ${classe}`, title: nom, 'aria-label': nom, clic }, trace(d));
  const ligne = (titre, sous, fin, clic, lettre) => el(clic ? 'button' : 'div', { class: 't-ligne', clic }, lettre ? el('i', { class: 't-lettre' }, titre.slice(0, 1).toUpperCase()) : null, el('span', {}, el('b', {}, titre), sous ? el('small', {}, sous) : null), fin);
  const gros = (texte, clic, classe = '') => el('button', { class: `t-gros ${classe}`, clic }, texte);
  const vide = (t) => el('p', { class: 't-vide' }, t);
  const appeler = (num) => { serveur('appeler', num); };
  const numero_bon = (n) => { const c = String(n || '').replace(/\D/g, ''); return c.length === 7 ? `${c.slice(0, 3)}-${c.slice(3)}` : null; };

  // Une appli d'une autre ressource : le serveur décrit la page en blocs, l'aspect reste ici (voir PONT.md).
  const agir_app = (cle, action, valeur) => { const p = `app:${cle}:`, champs = {}; for (const k of Object.keys(saisie)) if (k.startsWith(p)) champs[k.slice(p.length)] = saisie[k]; poster('app', { cle, action, valeur, champs }); };
  const vue_app = (cle) => {
    const a = supp.find((x) => x.cle === cle), p = pages[cle];
    if (!a) return [tete('Appli'), vide(supp.length ? 'Cette appli n’est pas disponible.' : 'Ça arrive…')];
    const va = (b) => (b.action ? () => agir_app(cle, b.action, b.valeur) : null);
    const BLOCS = {
      titre: (b) => el('h3', {}, b.texte), texte: (b) => vide(b.texte), vide: (b) => vide(b.texte),
      ligne: (b) => ligne(String(b.titre || ''), b.sous, b.fin != null ? el('em', { class: b.genre || '' }, b.fin) : null, va(b)),
      bouton: (b) => gros(b.texte, va(b), b.genre || ''),
      champ: (b) => champ(`app:${cle}:${b.cle}`, { placeholder: b.texte || '', 'aria-label': b.texte || b.cle, maxlength: b.max || 60, ...(b.chiffres ? { inputmode: 'numeric' } : {}) }),
      jauge: (b) => el('div', { class: 't-jauge' }, el('span', {}, b.titre), el('u', {}, el('s', { style: `width:${Math.max(0, Math.min(100, Number(b.valeur) || 0))}%` }))),
    };
    return [tete((p && p.titre) || a.nom, p && p.retour ? () => agir_app(cle, p.retour) : 'accueil'), ...(p ? Object.values(p.blocs || {}).filter((b) => b && Object.hasOwn(BLOCS, b.t)).map((b) => BLOCS[b.t](b)) : [vide('Un instant…')])];
  };
  const VUES = {
    accueil: () => {
      const icone = ([cle, nom, c, d]) => el('button', { class: 't-appli', clic: () => ouvrir(cle) }, el('i', { style: `background:linear-gradient(150deg,${c})` }, trace(P[cle] || d || P.reglages), cle === 'sms' && non_lus() ? el('em', {}, non_lus()) : null), el('span', {}, nom));
      return [el('div', { class: 't-heure' }, el('b', {}, heure), el('small', {}, jeu.nom ? `Bonjour ${String(jeu.nom).split(' ')[0]}` : 'Mirage')), el('div', { class: 't-grille' }, [...APPLIS.slice(0, 6), ...supp.map((a) => [`app:${a.cle}`, a.nom, a.couleurs, a.icone])].map(icone)), el('div', { class: 't-quai' }, APPLIS.slice(6).map(icone))];
    },
    tel: () => {
      const c = champ('numero', { inputmode: 'numeric', numero: true, maxlength: 8, placeholder: '555-0000', 'aria-label': 'Numéro' });
      const taper = (t) => { const v = (c.value.replace(/\D/g, '') + t).slice(0, 7); c.value = v.length > 3 ? `${v.slice(0, 3)}-${v.slice(3)}` : v; saisie.numero = c.value; };
      return [tete('Téléphone'), el('small', { class: 't-moi' }, `Ton numéro : ${D.numero || '…'}`), el('div', { class: 't-numero' }, c, el('button', { 'aria-label': 'Effacer', clic: () => { const v = c.value.replace(/\D/g, '').slice(0, -1); c.value = v.length > 3 ? `${v.slice(0, 3)}-${v.slice(3)}` : v; saisie.numero = c.value; } }, '⌫')),
        el('div', { class: 't-clavier' }, [1, 2, 3, 4, 5, 6, 7, 8, 9].map((n) => el('button', { clic: () => taper(n) }, n)), el('span'), el('button', { clic: () => taper(0) }, 0), el('button', { class: 'vert', 'aria-label': 'Appeler', clic: () => { const n = numero_bon(c.value); if (n) appeler(n); } }, trace(P.tel))),
        el('h3', {}, 'Récents'), (D.appels || []).length ? D.appels.map((a) => ligne(nom_de(a.num), { entrant: 'Reçu', sortant: 'Passé', manque: 'Manqué' }[a.sens], el('em', { class: a.sens === 'manque' ? 'rouge' : '' }, quand(a.q)), () => appeler(a.num), true)) : vide('Aucun appel pour l’instant.')];
    },
    sms: () => {
      if (fil) {
        const f = (D.fils || []).find((x) => x.num === fil) || { l: [] }, c = champ(`sms${fil}`, { maxlength: 240, placeholder: 'Message', 'aria-label': 'Message' });
        const envoyer = () => { const t = c.value.trim(); if (!t) return; serveur('sms', fil, t); c.value = ''; saisie[`sms${fil}`] = ''; c.focus(); };
        c.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); envoyer(); } });
        return [tete(nom_de(fil), 'sms', rond(P.tel, 'Appeler', () => appeler(fil))), el('div', { class: 't-fil' }, Object.values(f.l).map((m) => el(m.lieu ? 'button' : 'p', { class: `t-bulle ${m.moi ? 'moi' : ''}`, clic: m.lieu ? () => { window.Plan.aller({ ...m.lieu, nom: `Position de ${m.moi ? 'toi' : nom_de(fil)}` }); } : undefined }, m.lieu ? trace(P.plan) : null, m.lieu ? 'Position : clique pour y aller' : m.t, el('small', {}, quand(m.q))))),
          el('div', { class: 't-ecrire' }, rond(P.plan, 'Envoyer ma position', () => serveur('sms', fil, '', true)), c, rond(P.envoi, 'Envoyer', envoyer, 'vert'))];
      }
      return [tete('Messages', 'accueil', rond(P.plus, 'Nouveau message', () => ouvrir('contacts'))), (D.fils || []).length ? D.fils.map((f) => { const l = Object.values(f.l), d = l[l.length - 1] || {}; return ligne(nom_de(f.num), `${d.moi ? 'Toi : ' : ''}${d.t || ''}`, el('em', { class: f.non_lus ? 'neuf' : '' }, f.non_lus || quand(d.q || 0)), () => ouvrir('sms', f.num), true); }) : vide('Aucun message. Choisis un contact pour écrire.')];
    },
    contacts: () => {
      if (fil === 'neuf') {
        return [tete('Nouveau contact', 'contacts'), el('label', { class: 't-champ' }, 'Nom', champ('c_nom', { maxlength: 30 })), el('label', { class: 't-champ' }, 'Numéro', champ('c_num', { maxlength: 8, placeholder: '555-0000' })),
          gros('Enregistrer', () => { const n = numero_bon(saisie.c_num); if (n && (saisie.c_nom || '').trim()) { serveur('contact', 'garder', n, saisie.c_nom); saisie.c_nom = saisie.c_num = ''; ouvrir('contacts'); } })];
      }
      const c = fil && (D.contacts || []).find((x) => x.num === fil);
      if (c) {
        return [tete(c.nom, 'contacts'), el('div', { class: 't-tete' }, el('i', { class: 't-lettre grande' }, c.nom.slice(0, 1).toUpperCase()), el('b', {}, c.nom), el('small', {}, c.num)),
          el('div', { class: 't-trois' }, gros('Appeler', () => appeler(c.num), 'vert'), gros('Écrire', () => ouvrir('sms', c.num)), gros('Virer', () => { saisie.v_num = c.num; ouvrir('banque', 'virement'); })),
          gros('Supprimer ce contact', () => { serveur('contact', 'retirer', c.num); ouvrir('contacts'); }, 'rouge')];
      }
      const pres = (jeu.joueurs || []).filter((j) => !j.moi && typeof j.m === 'number' && j.m <= 5);
      return [tete('Contacts', 'accueil', rond(P.plus, 'Ajouter', () => ouvrir('contacts', 'neuf'))), pres.map((j) => ligne(j.nom, 'Tout près de toi', el('button', { class: 't-puce', clic: () => serveur('partager', j.id) }, 'Donner mon numéro'))),
        (D.contacts || []).length ? D.contacts.map((x) => ligne(x.nom, x.num, null, () => ouvrir('contacts', x.num), true)) : vide('Aucun contact. Donne ton numéro à quelqu’un, ou ajoute le sien.')];
    },
    plan: () => [tete('Carte'), window.Plan.plan(false)],
    banque: () => {
      const c = jeu.compte || {}, p = c.prevu || {};
      if (fil === 'virement') {
        const envoyer = () => { const n = numero_bon(saisie.v_num), m = Number(saisie.v_n); if (n && m > 0) { serveur('virement', n, m); saisie.v_n = ''; ouvrir('banque'); setTimeout(() => poster('menu'), 500); } };
        return [tete('Virement', 'banque'), el('div', { class: 't-solde' }, el('small', {}, 'Disponible'), el('b', {}, dollars(jeu.banque))), el('label', { class: 't-champ' }, 'Numéro de la personne', champ('v_num', { maxlength: 8, placeholder: '555-0000' })),
          (D.contacts || []).length ? el('div', { class: 't-puces' }, D.contacts.slice(0, 8).map((x) => el('button', { class: `t-puce ${saisie.v_num === x.num ? 'ici' : ''}`, clic: () => { saisie.v_num = x.num; dessiner(); } }, x.nom))) : null,
          el('label', { class: 't-champ' }, 'Montant', champ('v_n', { inputmode: 'numeric', maxlength: 8, placeholder: '0' })), gros('Envoyer', envoyer)];
      }
      return [tete('Banque'), el('div', { class: 't-solde' }, el('small', {}, 'Compte courant'), el('b', {}, dollars(jeu.banque)), el('small', {}, `${dollars(jeu.liquide)} sur toi`)), gros('Faire un virement', () => ouvrir('banque', 'virement')),
        c.salaire ? ligne('Paie du 1er du mois', c.grade, el('em', {}, dollars(p.net))) : null, c.fiche ? ligne('Dernière fiche de paie', c.fiche.mois, el('em', { class: 'plus' }, `+ ${dollars(c.fiche.net)}`)) : null,
        el('h3', {}, 'Mouvements'), Object.values(c.releve || {}).map((l) => ligne(l.motif, l.q, el('em', { class: l.n < 0 ? 'rouge' : 'plus' }, `${l.n < 0 ? '−' : '+'} ${dollars(Math.abs(l.n))}`))), el('p', { class: 't-vide' }, 'Pour le liquide, passe à une banque.')];
    },
    garage: () => {
      const l = Object.values((jeu.affaires || {}).autos || {});
      return [tete('Mes voitures'), l.length ? l.map((v) => ligne(v.nom, { dehors: 'En ville', fourriere: 'À la fourrière' }[v.etat] || 'Au garage', el('em', { class: 't-plaque' }, v.plaque))) : vide('Tu n’as pas encore de voiture.'), gros('Garage le plus proche', () => proche('garage'))];
    },
    emploi: () => vue_emploi(),
    sos: () => {
      const s = D.secours || {};
      const sur = (cle, nom) => { const envoyer = () => { serveur('urgence', cle, saisie.sos || ''); saisie.sos = ''; ouvrir('accueil'); }; return gros(`${nom}${s[cle] ? ` · ${s[cle]} en service` : ' · personne en service'}`, envoyer, 'rouge'); };
      return [tete('Urgences'), el('p', { class: 't-vide' }, 'Les secours reçoivent ton message et ta position.'), el('label', { class: 't-champ' }, 'Que se passe-t-il ?', champ('sos', { maxlength: 120, placeholder: 'Accident, vol, incendie…' })), sur('police', 'Police'), sur('pompier', 'Pompiers')];
    },
    identite: () => [tete('Identité'), el('div', { class: 't-tete' }, el('i', { class: 't-lettre grande' }, String(jeu.nom || '?').slice(0, 1)), el('b', {}, jeu.nom || ''), el('small', {}, D.numero || '')), gros('Regarder ma carte', () => { ranger(); commande('/carte'); }), gros('La montrer à quelqu’un tout près', () => { ranger(); commande('/montrer'); })],
    reglages: () => [tete('Réglages'), ligne('Mon numéro', 'Donne-le à tes amis', el('em', {}, D.numero || '')), el('h3', {}, 'Fond d’écran'), el('div', { class: 't-fonds' }, Object.entries(FONDS).map(([k, v]) => el('button', { style: `background:${v}`, class: k === fond ? 'ici' : null, 'aria-label': `Fond ${k}`, clic: () => { fond = k; retenir('tel-fond', k); dessiner(); } }))),
      ligne('Silencieux', 'Aucun avis à l’écran, sauf les appels', el('button', { class: `t-puce ${muet ? 'ici' : ''}`, clic: () => { muet = !muet; retenir('tel-muet', muet ? '1' : '0'); dessiner(); } }, muet ? 'Oui' : 'Non'))],
  };
  // L'application Travail : `fil` dit où l'on est ('p:police' postuler, 'equipe', 'c:555-0000' un candidat, 'g:555-0000' un employé, 'entretien').
  const emploi = (quoi, a, b) => poster('emploi', { quoi, a, b });
  let E = {}, entretien = null, sur = null;
  function vue_emploi() {
    const [ou, id] = String(fil || '').split(/:(.*)/), q = E.equipe, va = (f) => { sur = null; ouvrir('emploi', f); };
    if (ou === 'entretien' && entretien) {
      const fini = entretien.questions.every((x) => x.note), total = entretien.questions.reduce((t, x) => t + x.note, 0);
      return [tete('Entretien', () => va('equipe')), el('div', { class: 't-solde' }, el('small', {}, entretien.metier), el('b', {}, entretien.nom), el('small', {}, fini ? `${total} / ${entretien.questions.length * 5}` : 'Montre une question, écoute, puis note')),
        entretien.questions.map((x, i) => el('div', { class: 't-question' }, el('p', {}, x.t), el('div', {}, el('button', { class: `t-puce ${x.posee ? 'ici' : ''}`, clic: () => emploi('poser', i + 1) }, x.posee ? 'Montrée' : 'Montrer'), el('span', {}, [1, 2, 3, 4, 5].map((n) => el('button', { class: n <= x.note ? 'oui' : null, 'aria-label': `Note ${n}`, clic: () => emploi('noter', i + 1, n) }, '★')))))),
        fini && q ? [el('h3', {}, 'Proposer un contrat'), q.grades.slice(0, mon_grade() - 1).map((g, i) => ligne(g.nom, `${dollars(g.salaire)} par mois`, el('em', {}, 'Donner'), () => emploi('contrat', i + 1)))] : null,
        gros('Ne pas retenir', () => { emploi('refuser', entretien.num); emploi('arreter'); va('equipe'); }, 'rouge')];
    }
    if (ou === 'p') {
      const o = (E.offres || []).find((x) => x.cle === id); if (!o) return [tete('Travail', () => va(null))];
      return [tete(o.nom, () => va(null)), el('div', { class: 't-solde' }, el('small', {}, `Débute : ${o.grade}`), el('b', {}, dollars(o.salaire)), el('small', {}, 'par mois, payé le 1er')), el('p', { class: 't-vide' }, o.texte),
        o.mien ? el('p', { class: 't-vide' }, 'C’est ton métier.') : o.demande ? el('p', { class: 't-vide' }, o.demande === 'convoque' ? 'Tu as un entretien : le rendez-vous est dans tes messages.' : 'Ta candidature est partie. On te répondra par message.')
          : !o.ouvert ? el('p', { class: 't-vide' }, 'Ce métier ne recrute pas en ce moment.')
            : o.entretien ? [el('label', { class: 't-champ' }, 'Pourquoi toi ?', champ('motif', { maxlength: 200, placeholder: 'Quelques mots pour le recruteur' })), gros('Envoyer ma candidature', () => { emploi('postuler', o.cle, saisie.motif || ''); saisie.motif = ''; va(null); })]
              : [el('p', { class: 't-vide' }, 'La ville embauche tout de suite, sur place.'), gros('Signer ici', () => emploi('postuler', o.cle, '')), gros('Y aller', () => proche(o.cle === 'livreur' ? 'depot' : o.cle))]];
    }
    if (ou === 'c' && q) {
      const c = q.candidats.find((x) => x.num === id); if (!c) { fil = 'equipe'; return vue_emploi(); }
      return [tete(c.nom, () => va('equipe')), el('div', { class: 't-tete' }, el('i', { class: 't-lettre grande' }, c.nom.slice(0, 1)), el('b', {}, c.nom), el('small', {}, `${c.num} · ${c.la ? 'en ville' : 'absent'}`)), el('p', { class: 't-bulle' }, c.texte),
        gros(c.convoque ? 'Redonner rendez-vous' : 'Donner rendez-vous', () => emploi('convoquer', c.num)), gros('Commencer l’entretien', () => emploi('commencer', c.num), 'vert'), gros('Appeler', () => appeler(c.num)), gros('Ne pas retenir', () => { emploi('refuser', c.num); va('equipe'); }, 'rouge')];
    }
    if (ou === 'g' && q) {
      const g = q.gens.find((x) => x.num === id); if (!g) { fil = 'equipe'; return vue_emploi(); }
      const moi = mon_grade();
      return [tete(g.nom, () => va('equipe')), el('div', { class: 't-tete' }, el('i', { class: 't-lettre grande' }, g.nom.slice(0, 1)), el('b', {}, g.nom), el('small', {}, `${q.grades[g.grade - 1].nom} · ${g.la ? 'en ville' : 'absent'}`)), gros('Appeler', () => appeler(g.num)),
        g.grade < moi ? [el('h3', {}, 'Grade'), q.grades.slice(0, moi - 1).map((x, i) => ligne(x.nom, `${dollars(x.salaire)} par mois`, el('em', { class: i + 1 === g.grade ? 'plus' : null }, i + 1 === g.grade ? 'Actuel' : 'Choisir'), i + 1 === g.grade ? undefined : () => emploi('grade', g.num, i + 1)))] : null,
        q.patron && !g.moi ? gros(sur === g.num ? 'Oui, terminer son contrat' : 'Terminer son contrat', () => { if (sur === g.num) { emploi('grade', g.num, 0); va('equipe'); } else { sur = g.num; dessiner(); } }, 'rouge') : null];
    }
    if (ou === 'equipe' && q) {
      return [tete('Mon équipe', () => va(null)), entretien ? gros(`Entretien avec ${entretien.nom}`, () => va('entretien'), 'vert') : null, ligne('Recrutement', q.ouvert ? 'On peut postuler' : 'Fermé', el('button', { class: `t-puce ${q.ouvert ? 'ici' : ''}`, clic: () => emploi('ouvrir', !q.ouvert) }, q.ouvert ? 'Ouvert' : 'Fermé')),
        el('h3', {}, 'Candidatures'), q.candidats.length ? q.candidats.map((c) => ligne(c.nom, c.convoque ? 'Rendez-vous donné' : c.texte, el('em', { class: c.la ? 'plus' : '' }, c.la ? 'En ville' : quand(c.q)), () => va(`c:${c.num}`), true)) : vide('Aucune candidature pour l’instant.'),
        el('h3', {}, `Équipe (${q.gens.length})`), q.gens.map((g) => ligne(g.nom, q.grades[g.grade - 1].nom, el('em', { class: g.la ? 'plus' : '' }, g.moi ? 'Toi' : g.la ? 'En ville' : 'Absent'), g.moi ? undefined : () => va(`g:${g.num}`), true))];
    }
    const m = E.moi;
    return [tete('Travail'), el('div', { class: 't-solde' }, el('small', {}, m ? m.nom : 'Ton métier'), el('b', {}, m ? m.grade : 'Sans contrat'), el('small', {}, m ? `${dollars(m.salaire)} par mois` : 'Choisis une offre')), q ? gros(`Mon équipe${q.candidats.length ? ` · ${q.candidats.length} candidature${q.candidats.length > 1 ? 's' : ''}` : ''}`, () => va('equipe')) : null,
      jeu.course ? ligne('Livraison en cours', `${dollars(jeu.course.prime)} à l’arrivée`, el('button', { class: 't-puce', clic: () => commande('/stop') }, 'Arrêter')) : null,
      el('h3', {}, 'Offres'), (E.offres || []).filter((o) => !o.mien).map((o) => ligne(o.nom, o.demande === 'convoque' ? 'Entretien prévu' : o.demande ? 'Candidature envoyée' : !o.ouvert ? 'Ne recrute pas' : o.entretien ? 'Sur entretien' : 'Embauche tout de suite', el('em', {}, dollars(o.salaire)), () => va(`p:${o.cle}`))),
      m ? gros(sur === 'moi' ? 'Oui, je démissionne' : 'Démissionner', () => { if (sur === 'moi') { sur = null; emploi('partir'); } else { sur = 'moi'; dessiner(); } }, 'rouge') : null];
  }
  const mon_grade = () => ((E.equipe || {}).gens || []).find((g) => g.moi)?.grade || 0;
  const retenir = (k, v) => { try { localStorage.setItem(k, v); } catch { /* pas de mémoire */ } };
  function proche(type) {
    const { V, aller } = window.Plan, l = V.lieux.filter((p) => p.type === type).sort((a, b) => Math.hypot(a.x - V.ici.x, a.y - V.ici.y) - Math.hypot(b.x - V.ici.x, b.y - V.ici.y));
    if (V.ici && l[0]) { aller(l[0]); ouvrir('plan'); }
  }
  const ranger = () => poster('tel_ranger');
  function vue_appel() {
    const s = Math.max(0, Math.floor((Date.now() - debut) / 1000));
    return [el('div', { class: 't-appel' }, el('i', { class: 't-lettre grande' }, (appel.nom || '#').slice(0, 1).toUpperCase()), el('b', {}, appel.nom || appel.num || ''), el('small', { id: 't-duree' }, { sonne: 'Ça sonne…', recu: 'Appel entrant', parle: `${deux(Math.floor(s / 60))}:${deux(s % 60)}`, fini: appel.raison || 'Appel terminé' }[appel.etat]),
      appel.etat === 'fini' ? null : el('div', {}, appel.etat === 'recu' ? rond(P.tel, 'Décrocher', () => serveur('decrocher'), 'vert enorme') : null, rond(P.fin, 'Raccrocher', () => serveur('raccrocher'), 'rouge enorme')))];
  }
  function dessiner(neuf) {
    barre.replaceChildren(el('b', {}, heure), el('span', {}, muet ? 'Silencieux' : 'Mirage'));
    boite.style.setProperty('--fond', FONDS[fond]);
    boite.classList.toggle('accueil', ecran === 'accueil' && !appel);
    if (!sorti) return;
    const actif = !neuf && document.activeElement?.dataset?.c, haut = neuf ? 0 : vue.scrollTop, en_bas = vue.querySelector('.t-fil');
    const colle = !en_bas || neuf || en_bas.scrollHeight - en_bas.scrollTop - en_bas.clientHeight < 60, reste = en_bas ? en_bas.scrollTop : 0;
    // La carte garde sa place et son zoom : on ne la refait pas à chaque nouvelle.
    if (!neuf && !appel && ecran === 'plan' && vue.querySelector('.plan')) return;
    vue.replaceChildren(...(appel ? vue_appel() : (ecran.startsWith('app:') ? vue_app(ecran.slice(4)) : VUES[ecran]())).flat().filter(Boolean));
    vue.scrollTop = haut;
    const f = vue.querySelector('.t-fil'); if (f) f.scrollTop = colle ? f.scrollHeight : reste;
    if (actif) { const c = vue.querySelector(`[data-c="${CSS.escape(actif)}"]`); if (c) { c.focus(); c.setSelectionRange(c.value.length, c.value.length); } }
  }
  function prevenir(titre, texte, quoi, num, dure = 6000, long = false) {
    const a = el('div', { class: `t-avis ${long ? 'long' : ''}` }, el('i', {}, trace(P[quoi] || P.sms)), el('span', {}, el('b', {}, titre), el('small', {}, texte)), sorti ? null : el('kbd', {}, '↑'));
    if (sorti) a.addEventListener('click', () => { a.remove(); ouvrir(quoi, num); });
    if (window.son) window.son(quoi === 'tel' ? 'appel' : 'message');
    avis.replaceChildren(a); if (!sorti && !appel) { ecran = quoi; fil = num || null; }
    clearTimeout(prevenir.t); if (dure) prevenir.t = setTimeout(() => a.remove(), dure);
  }

  // La manette : la croix va au bouton le plus proche dans ce sens.
  let vise_e = null;
  function manette(b) {
    if (!sorti) return;
    if (b === 'retour') { const r = vue.querySelector('header .t-rond'); if (r) r.click(); else ranger(); return; }
    if (b === 'fermer') return ranger();
    const tous = [...vue.querySelectorAll('button')].filter((x) => x.offsetParent);
    if (!tous.length) return;
    if (!tous.includes(vise_e)) vise_e = null;
    if (b === 'valider') { (vise_e || tous[0]).click(); return; }
    const sens = { haut: [0, -1], bas: [0, 1], gauche: [-1, 0], droite: [1, 0] }[b];
    if (!sens) return;
    let mieux = null;
    if (!vise_e) [mieux] = tous; else {
      const c = (x) => { const r = x.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; }, [x0, y0] = c(vise_e);
      let note = Infinity;
      for (const x of tous) { const [x1, y1] = c(x), avant = (x1 - x0) * sens[0] + (y1 - y0) * sens[1], cote = Math.abs((x1 - x0) * sens[1]) + Math.abs((y1 - y0) * sens[0]); if (x !== vise_e && avant > 4 && avant + cote * 2 < note) { note = avant + cote * 2; mieux = x; } }
    }
    if (mieux) { vise_e?.classList.remove('t-vise'); vise_e = mieux; mieux.classList.add('t-vise'); mieux.scrollIntoView({ block: 'nearest' }); }
  }

  const RECU = {
    tel_manette: (m) => manette(m.bouton),
    tel_applis: (m) => { supp = Object.values(m.liste || {}).sort((a, b) => String(a.nom).localeCompare(b.nom, 'fr')); if (sorti && (ecran === 'accueil' || ecran.startsWith('app:'))) dessiner(); },
    tel_page: (m) => { pages[m.cle] = m.p; for (const k of Object.values(m.p.vider || {})) delete saisie[`app:${m.cle}:${k}`]; if (sorti && ecran === `app:${m.cle}`) dessiner(); },
    tel: (m) => { sorti = !!m.oui; boite.classList.toggle('la', sorti); document.body.classList.toggle('tel', sorti); if (sorti) { if (!appel) avis.replaceChildren(); dessiner(true); if (ecran === 'sms' && fil) serveur('lu', fil); if (ecran.startsWith('app:')) agir_app(ecran.slice(4), 'ouvrir'); } else { document.activeElement?.blur?.(); ecran = 'accueil'; fil = null; } },
    tel_donnees: (m) => { D = m.d || {}; D.fils = Object.values(D.fils || {}); D.contacts = Object.values(D.contacts || {}); D.appels = Object.values(D.appels || {}); dessiner(); if (sorti && ecran === 'sms' && fil && (D.fils.find((f) => f.num === fil) || {}).non_lus) { serveur('lu', fil); D.fils.find((f) => f.num === fil).non_lus = 0; } },
    emploi_donnees: (m) => { E = m.d || {}; if (E.equipe) for (const k of ['candidats', 'gens', 'grades']) E.equipe[k] = Object.values(E.equipe[k] || {}); E.offres = Object.values(E.offres || {}); if (sorti && ecran === 'emploi') dessiner(); },
    emploi_entretien: (m) => { const avant = entretien; entretien = m.d ? { ...m.d, questions: Object.values(m.d.questions) } : null; if (entretien && !avant) { ecran = 'emploi'; fil = 'entretien'; } if (!entretien && fil === 'entretien') fil = 'equipe'; if (sorti && ecran === 'emploi') dessiner(); },
    donnees: (m) => { jeu = { ...jeu, ...m.donnees }; if (sorti) dessiner(); },
    etat: (m) => {
      for (const k of ['banque', 'liquide']) if (k in m) jeu[k] = m[k];
      if ('metier' in m) jeu.metier_nom = m.metier;
      if ('heure' in m && m.heure !== false) { const h = `${deux(m.heure)}:${deux(m.minute)}`; if (h !== heure) { heure = h; const b = barre.querySelector('b'); if (b) b.textContent = h; const g = vue.querySelector('.t-heure b'); if (g) g.textContent = h; } }
    },
    tel_notif: (m) => { const d = m.d || {}, q = { messages: 'sms', banque: 'banque', emploi: 'emploi' }[d.quoi] || (String(d.quoi).startsWith('app:') ? d.quoi : 'sms'); if (sorti && ecran === q && fil === d.num) return; if (!muet || d.long) prevenir(d.titre || '', d.texte || '', q, q === 'sms' ? d.num : null, d.long ? 20000 : 6000, d.long); if (q === 'banque' && sorti) poster('menu'); },
    tel_appel: (m) => {
      const d = m.d || {};
      appel = { ...(appel || {}), ...d };
      if (d.etat === 'parle') debut = Date.now();
      if (d.etat === 'recu' && !sorti) prevenir(d.nom || d.num, 'Appel entrant : flèche du haut pour répondre', 'tel', null, 0); else if (d.etat !== 'recu') avis.replaceChildren();
      if (d.etat === 'fini') setTimeout(() => { if (appel && appel.etat === 'fini') { appel = null; dessiner(true); } }, 1600);
      dessiner(true);
    },
    cacher: (m) => { boite.classList.toggle('cache', !!m.oui); },
  };
  setInterval(() => { const d = document.getElementById('t-duree'); if (d && appel && appel.etat === 'parle') { const s = Math.floor((Date.now() - debut) / 1000); d.textContent = `${deux(Math.floor(s / 60))}:${deux(s % 60)}`; } }, 500);
  addEventListener('message', (e) => { const m = e.data; if (m && typeof m === 'object' && Object.hasOwn(RECU, m.type)) RECU[m.type](m); });
  addEventListener('keydown', (e) => { if (!sorti) return; if (e.key === 'Escape') { e.preventDefault(); e.stopImmediatePropagation(); if (document.activeElement?.tagName === 'INPUT' && e.key === 'Escape') document.activeElement.blur(); else ranger(); } });
})();
