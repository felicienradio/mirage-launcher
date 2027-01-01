// Le fond de carte et les itinéraires. Les images (fond/) sont relevées sur la carte du jeu et ne sont pas dans le dépôt :
// sans elles, plan.js dessine ses propres rues. fond/index.js dit où elles sont : { x0, y0, s, t, niveaux, noms }.
(() => {
  const F = window.FOND;
  if (!F) return;
  const images = new Map(), GARDEES = 48;
  let suite = () => {};

  // L'image d'une case, ou null tant qu'elle n'est pas là. Les plus anciennes sont oubliées.
  function prendre(n, c, r, demander) {
    const cle = `${n}/${c}_${r}`, la = images.get(cle);
    if (la) { images.delete(cle); images.set(cle, la); return la.pret ? la.img : null; }
    if (!demander) return null;
    const img = new Image(), e = { img, pret: false };
    images.set(cle, e);
    img.onload = () => { e.pret = true; suite(); };
    img.onerror = () => { e.pret = false; };
    img.src = `fond/${cle}.webp`;
    while (images.size > GARDEES) images.delete(images.keys().next().value);
    return null;
  }

  // Dessine ce que montre la fenêtre : (gx, gy) monde au coin haut gauche, z pixels par mètre.
  function dessiner(g, gx, gy, z, l, h, net) {
    g.fillStyle = F.mer; g.fillRect(0, 0, l, h);
    const voulu = Math.max(0, Math.min(F.niveaux.length - 1, Math.floor(Math.log2(F.s / (z * net)) + 0.35)));
    // Le niveau le plus grossier d'abord : il bouche les trous pendant que le bon arrive.
    for (const n of voulu === F.niveaux.length - 1 ? [voulu] : [F.niveaux.length - 1, voulu]) {
      const cote = (F.t * 2 ** n) / F.s, la = F.niveaux[n]; // en mètres
      const c0 = Math.floor((gx - F.x0) / cote), c1 = Math.floor((gx + l / z - F.x0) / cote);
      const r0 = Math.floor((F.y0 - gy) / cote), r1 = Math.floor((F.y0 - gy + h / z) / cote);
      for (let r = Math.max(0, r0); r <= Math.min(la.r - 1, r1); r++) {
        for (let c = Math.max(0, c0); c <= Math.min(la.c - 1, c1); c++) {
          if (la.mer.includes(r * la.c + c)) continue; // rien que la mer : pas d'image
          const img = prendre(n, c, r, true);
          if (!img) continue;
          const x = Math.round((F.x0 + c * cote - gx) * z), y = Math.round((gy - F.y0 + r * cote) * z);
          const x2 = Math.round((F.x0 + (c + 1) * cote - gx) * z), y2 = Math.round((gy - F.y0 + (r + 1) * cote) * z);
          g.drawImage(img, x, y, x2 - x, y2 - y);
        }
      }
    }
  }

  // ---------------------------------------------------------------- l'itinéraire
  // routes.png : une case par F.pas mètres. 0 la mer, 40 la terre, 90 une piste d'aéroport, 100 à 200 une rue, 220 et plus une voie rapide.
  let grille = null, attente = null;
  function charger() {
    attente = attente || new Promise((oui) => {
      const img = new Image();
      img.onerror = () => oui(null);
      img.onload = () => {
        const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
        const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(img, 0, 0);
        const d = g.getImageData(0, 0, c.width, c.height).data, n = c.width * c.height, v = new Uint8Array(n);
        for (let i = 0; i < n; i++) v[i] = d[i * 4];
        grille = { l: c.width, h: c.height, v, cout: new Float32Array(n), venu: new Int32Array(n), tour: new Uint16Array(n), no: 0 };
        oui(grille);
      };
      img.src = 'fond/routes.png';
    });
    return attente;
  }
  const prix = (v) => (v >= 220 ? 0.75 : v >= 100 ? 1.35 - (v - 100) / 300 : v >= 80 ? 5 : v >= 40 ? 14 : 90);
  // La case de rue la plus proche : on part et on arrive sur la route.
  function rue(x, y) {
    const { l, h, v } = grille, cx = Math.round(x), cy = Math.round(y);
    for (let k = 0; k < 60; k++) {
      let mieux = -1, m = 1e9;
      for (let dy = -k; dy <= k; dy++) {
        for (let dx = -k; dx <= k; dx += Math.abs(dy) === k ? 1 : 2 * k || 1) {
          const X = cx + dx, Y = cy + dy;
          if (X < 0 || Y < 0 || X >= l || Y >= h || v[Y * l + X] < 80) continue;
          const d = dx * dx + dy * dy; if (d < m) { m = d; mieux = Y * l + X; }
        }
      }
      if (mieux >= 0) return mieux;
    }
    return Math.max(0, Math.min(h - 1, cy)) * l + Math.max(0, Math.min(l - 1, cx));
  }
  // Rend la suite des points du trajet par les rues, et sa longueur en mètres.
  async function trajet(a, b) {
    if (!await charger()) return null;
    const { l, h, v, cout, venu, tour } = grille, P = F.pas;
    const no = grille.no = (grille.no % 65000) + 1;
    if (no === 1) tour.fill(0);
    const de = rue((a.x - F.x0) / P - 0.5, (F.y0 - a.y) / P - 0.5), a_ = rue((b.x - F.x0) / P - 0.5, (F.y0 - b.y) / P - 0.5);
    const bx = a_ % l, by = (a_ / l) | 0, reste = (i) => { const x = Math.abs((i % l) - bx), y = Math.abs(((i / l) | 0) - by); return 0.75 * (Math.max(x, y) + 0.41421 * Math.min(x, y)); };
    const cles = [], idx = [];
    const pousser = (k, i) => { let p = cles.length; cles.push(k); idx.push(i); while (p) { const q = (p - 1) >> 1; if (cles[q] <= k) break; cles[p] = cles[q]; idx[p] = idx[q]; p = q; } cles[p] = k; idx[p] = i; };
    const tirer = () => { const r = idx[0], k = cles.pop(), i = idx.pop(), n = cles.length; if (n) { let p = 0; for (;;) { let q = 2 * p + 1; if (q >= n) break; if (q + 1 < n && cles[q + 1] < cles[q]) q++; if (cles[q] >= k) break; cles[p] = cles[q]; idx[p] = idx[q]; p = q; } cles[p] = k; idx[p] = i; } return r; };
    cout[de] = 0; venu[de] = -1; tour[de] = no; pousser(reste(de), de);
    const DX = [1, -1, 0, 0, 1, 1, -1, -1], DY = [0, 0, 1, -1, 1, -1, 1, -1];
    let vus = 0, trouve = false;
    while (cles.length && vus < 2500000) {
      const k = cles[0], i = tirer(); if (i === a_) { trouve = true; break; }
      if (k > cout[i] + reste(i) + 0.01) continue; // une meilleure route y est déjà passée
      vus++;
      const x = i % l, y = (i / l) | 0;
      for (let d = 0; d < 8; d++) {
        const X = x + DX[d], Y = y + DY[d]; if (X < 0 || Y < 0 || X >= l || Y >= h) continue;
        const j = Y * l + X, c = cout[i] + prix(v[j]) * (d > 3 ? 1.41421 : 1);
        if (tour[j] !== no || c < cout[j]) { tour[j] = no; cout[j] = c; venu[j] = i; pousser(c + reste(j), j); }
      }
    }
    if (!trouve) return null;
    let t = [];
    for (let i = a_; i !== -1; i = venu[i]) t.push([F.x0 + ((i % l) + 0.5) * P, F.y0 - (((i / l) | 0) + 0.5) * P]);
    t.reverse();
    // Les marches d'escalier de la grille sont lissées.
    for (let f = 0; f < 3; f++) t = t.map((p, i) => (i && i < t.length - 1 ? [(t[i - 1][0] + 2 * p[0] + t[i + 1][0]) / 4, (t[i - 1][1] + 2 * p[1] + t[i + 1][1]) / 4] : p));
    let m = 0; for (let i = 1; i < t.length; i++) m += Math.hypot(t[i][0] - t[i - 1][0], t[i][1] - t[i - 1][1]);
    return { points: t, metres: m };
  }
  window.Fond = { dessiner, trajet, noms: F.noms || [], quand: (f) => { suite = f; } };
})();
