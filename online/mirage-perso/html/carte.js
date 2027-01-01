'use strict';
// La carte d'identité. Le même fichier sert à mirage-perso (quand elle est remise) et à mirage-ui (quand on la montre).
window.carteMirage = (c) => {
  const MOIS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
  const jour = (d) => { const [a, m, j] = String(d || '').split('-').map(Number); return a ? `${j === 1 ? '1er' : j} ${MOIS[m - 1]} ${a}` : '-'; };
  const el = (nom, classe, ...dedans) => { const x = document.createElement(nom); if (classe) x.className = classe; x.append(...dedans); return x; };
  const dessin = (boite, chemin) => { const N = 'http://www.w3.org/2000/svg', s = document.createElementNS(N, 'svg'), p = document.createElementNS(N, 'path'); s.setAttribute('viewBox', boite); p.setAttribute('d', chemin); s.append(p); return s; };
  const champ = (nom, v, classe) => el('div', classe, el('small', '', nom), el('b', '', String(v)));
  let photo;
  if (typeof c.photo === 'string' && c.photo.startsWith('data:image/jpeg;base64,')) { photo = el('img'); photo.src = c.photo; photo.alt = 'Photo'; }
  else photo = dessin('0 0 80 100', 'M40 14c12 0 20 9 20 22 0 9-3 17-8 22v7l17 7c7 3 11 9 11 17v11H0V89c0-8 4-14 11-17l17-7v-7c-5-5-8-13-8-22 0-13 8-22 20-22z');
  const f = c.sexe === 'f', parents = Object.values(c.parents || {}).join(' et ');
  const carte = el('article', 'carte-id',
    el('header', '', dessin('40 60 320 280', 'M40 340V60h78l82 130L282 60h78v280h-76V196l-84 130-84-130v144z'), el('span', '', el('b', '', 'Ville de Mirage'), el('small', '', 'CARTE D’IDENTITÉ')), el('em', '', c.numero || '')),
    el('div', 'corps', el('div', 'photo', photo),
      el('div', 'infos', champ('NOM', c.nom, 'gros'), champ('PRÉNOM', c.prenom, 'gros'), champ(f ? 'NÉE LE' : 'NÉ LE', jour(c.ne)), champ('ÂGE', `${c.age} ans`), champ('SEXE', f ? 'F' : 'M'), champ('NATIONALITÉ', c.nation || '-'), champ('PARENTS', parents || 'Inconnus'), champ('DÉLIVRÉE LE', jour(c.faite)))));
  if (typeof c.etoiles === 'number') carte.append(el('footer', c.etoiles ? 'mal' : '', c.etoiles ? `Personne recherchée : ${c.etoiles} étoile${c.etoiles > 1 ? 's' : ''}` : 'Rien à signaler'));
  carte.append(el('i', 'reflet'));
  return carte;
};
