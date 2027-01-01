// Les sons de l'interface : quelques notes douces fabriquées ici, sans fichier. window.son('note'), et window.son.coupe pour se taire.
(() => {
  // [fréquence, départ en s, durée, volume], et la forme de l'onde.
  const SONS = {
    note: ['sine', [784, 0, .16, .5], [1175, .07, .28, .4]],
    bien: ['sine', [659, 0, .14, .45], [880, .08, .16, .45], [1319, .17, .36, .4]],
    mal: ['triangle', [392, 0, .16, .5], [294, .12, .32, .5]],
    alerte: ['triangle', [880, 0, .13, .6], [660, .15, .13, .6], [880, .3, .13, .6], [660, .45, .26, .6]],
    question: ['sine', [587, 0, .14, .5], [784, .12, .3, .5]],
    message: ['sine', [1047, 0, .1, .45], [1397, .09, .1, .45], [1047, .2, .24, .35]],
    appel: ['sine', [880, 0, .18, .5], [1109, .2, .18, .5], [880, .4, .18, .5], [1109, .6, .3, .5]],
    argent: ['sine', [1319, 0, .07, .4], [1760, .07, .3, .4]],
    panne: ['square', [220, 0, .12, .28], [220, .2, .12, .28], [165, .4, .3, .28]],
  };
  let ctx = null, sortie = null;
  const dernier = {};
  function son(nom) {
    const s = SONS[nom], t0 = performance.now();
    if (!s || son.coupe || t0 - (dernier[nom] || -1e9) < 250) return;
    dernier[nom] = t0;
    try {
      if (!ctx) { ctx = new AudioContext(); sortie = ctx.createGain(); sortie.gain.value = .22; const f = ctx.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = 4200; sortie.connect(f); f.connect(ctx.destination); }
      if (ctx.state === 'suspended') ctx.resume().catch(() => {});
      for (const [hz, d, dure, fort] of s.slice(1)) {
        const o = ctx.createOscillator(), g = ctx.createGain(), t = ctx.currentTime + .02 + d;
        o.type = s[0]; o.frequency.value = hz;
        g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(fort, t + .012); g.gain.exponentialRampToValueAtTime(.0008, t + dure);
        o.connect(g); g.connect(sortie); o.start(t); o.stop(t + dure + .03);
      }
    } catch { /* pas de son sur ce PC */ }
  }
  son.coupe = false; son.etat = () => (ctx ? ctx.state : 'aucun');
  window.son = son;
})();
