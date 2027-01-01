// La mini-carte, en véhicule ou quand un trajet est lancé : même fond, mêmes lieux et même trajet que la grande carte
// (plan.js). Elle est posée sur celle du jeu, qui ne sait pas tracer un itinéraire demandé par un script.
(() => {
  const F = window.Fond, P = window.Plan;
  if (!F || !P) return;
  const V = P.V, boite = document.getElementById('mini'), toile = boite.querySelector('canvas'), texte = boite.querySelector('p');
  const fond = document.createElement('canvas'), dessins = new Map();
  const trace = (d) => { if (!dessins.has(d)) dessins.set(d, new Path2D(d)); return dessins.get(d); };
  const FLECHE = 'M12 2l7 19-7-4.500L5 21z';
  let x = null, y = 0, cap = 0, z = 0, avant = '';

  function pastille(g, px, py, rem, couleur, d) {
    g.beginPath(); g.arc(px, py, 0.75 * rem, 0, 7); g.fillStyle = couleur; g.fill(); g.lineWidth = 0.1 * rem; g.strokeStyle = '#fff'; g.stroke();
    if (!d) return;
    const e = (0.95 * rem) / 24; g.save(); g.translate(px - 12 * e, py - 12 * e); g.scale(e, e); g.fillStyle = '#160c2c'; g.fill(trace(d), 'evenodd'); g.restore();
  }
  function dessiner() {
    const visible = document.body.classList.contains('avec-carte') && !document.body.classList.contains('jeu-pause') && V.ici;
    if (boite.hidden === !!visible) { boite.hidden = !visible; x = null; }
    if (!visible) return;
    const rem = parseFloat(getComputedStyle(document.documentElement).fontSize), r = devicePixelRatio || 1, l = boite.clientWidth, h = boite.clientHeight, ici = V.ici;
    if (!l || !h) return;
    // Entre deux positions reçues, la carte glisse ; après un grand saut, elle y va d'un coup.
    const voulu = 0.05 * rem;
    if (x === null || Math.hypot(ici.x - x, ici.y - y) > 80) { x = ici.x; y = ici.y; cap = ici.h; z = voulu; }
    x += (ici.x - x) * 0.35; y += (ici.y - y) * 0.35;
    cap += Math.atan2(Math.sin(ici.h - cap), Math.cos(ici.h - cap)) * 0.25; z += (voulu - z) * 0.1;
    const etat = [x.toFixed(1), y.toFixed(1), cap.toFixed(3), z.toFixed(3), l, h, V.version].join();
    if (etat === avant) return;
    avant = etat;
    if (toile.width !== Math.round(l * r) || toile.height !== Math.round(h * r)) { toile.width = Math.round(l * r); toile.height = Math.round(h * r); }
    const mx = l / 2, my = h * 0.66, R = Math.ceil(Math.hypot(mx, my)) + 2, cote = Math.round(2 * R * r);
    // Le fond est dessiné nord en haut, puis tourné d'un bloc : pas de joint visible entre les images.
    if (fond.width !== cote) { fond.width = cote; fond.height = cote; }
    const f = fond.getContext('2d'), g = toile.getContext('2d');
    f.setTransform(r, 0, 0, r, 0, 0); F.dessiner(f, x - R / z, y + R / z, z, 2 * R, 2 * R, r);
    const plat = (a, b) => [R + (a - x) * z, R - (b - y) * z];
    if (V.but && V.route) {
      const t = V.route.points; f.beginPath(); f.moveTo(R, R);
      for (let i = V.route.ou + 1; i < t.length; i++) f.lineTo(...plat(t[i][0], t[i][1]));
      f.lineTo(...plat(V.but.x, V.but.y));
      f.lineJoin = f.lineCap = 'round'; f.lineWidth = 0.75 * rem; f.strokeStyle = '#2a1550'; f.stroke(); f.lineWidth = 0.5 * rem; f.strokeStyle = '#b05cff'; f.stroke();
    }
    g.setTransform(r, 0, 0, r, 0, 0); g.save(); g.translate(mx, my); g.rotate(cap); g.imageSmoothingQuality = 'high'; g.drawImage(fond, -R, -R, 2 * R, 2 * R); g.restore();
    const c = Math.cos(cap), s = Math.sin(cap), bord = 1.1 * rem;
    const vers = (a, b) => { const dx = (a - x) * z, dy = -(b - y) * z; return [mx + dx * c - dy * s, my + dx * s + dy * c]; };
    const dedans = ([a, b]) => a > -bord && b > -bord && a < l + bord && b < h + bord;
    // Ce qui est loin mais utile reste au bord, dans sa direction.
    const auBord = ([a, b]) => { const dx = a - mx, dy = b - my, k = Math.min(1, (dx > 0 ? l - bord - mx : mx - bord) / Math.max(1, Math.abs(dx)), (dy > 0 ? h - bord - my : my - bord) / Math.max(1, Math.abs(dy))); return [mx + dx * k, my + dy * k]; };
    for (const p of V.lieux) { if (V.caches.has(p.type)) continue; const q = vers(p.x, p.y); if (dedans(q)) { const la = P.GENRES[p.type] || ['', '#c9a8ff', null]; pastille(g, ...q, rem, la[1], la[2]); } }
    for (const p of V.gens) { const q = vers(p.x, p.y); if (!dedans(q)) continue; g.beginPath(); g.arc(...q, 0.42 * rem, 0, 7); g.fillStyle = '#ffe08a'; g.fill(); g.lineWidth = 0.12 * rem; g.strokeStyle = '#1b1130'; g.stroke(); }
    for (const p of V.reperes.values()) { if (p.discret && !dedans(vers(p.x, p.y))) continue; pastille(g, ...auBord(vers(p.x, p.y)), rem, p.couleur || '#ffcf7a', p.dessin || null); }
    if (V.but) { const q = auBord(vers(V.but.x, V.but.y)); g.beginPath(); g.arc(...q, 0.6 * rem, 0, 7); g.fillStyle = '#ffcf7a'; g.fill(); g.lineWidth = 0.22 * rem; g.strokeStyle = '#1a1030'; g.stroke(); }
    const e = (1.9 * rem) / 24; g.save(); g.translate(mx, my); g.rotate(cap - ici.h); g.scale(e, e); g.translate(-12, -12); g.fillStyle = '#fff'; g.strokeStyle = '#3b1a86'; g.lineWidth = 2.2; g.lineJoin = 'round'; g.stroke(trace(FLECHE)); g.fill(trace(FLECHE)); g.restore();
    texte.hidden = !V.but; if (V.but) { const t = P.reste(); if (texte.textContent !== t) texte.textContent = t; }
  }
  setInterval(dessiner, 40);
})();
