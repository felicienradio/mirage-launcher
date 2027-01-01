// deno run -A essais/langue.js : le moteur de langue sur de vraies phrases, et les onze dictionnaires.
const D = new URL('../mirage-langue/html/', import.meta.url);
globalThis.document = { currentScript: null, documentElement: { lang: '' , nodeType: 9, closest: () => null }, createElement: () => ({}), head: { append() {} } };
globalThis.window = globalThis; globalThis.MutationObserver = class { observe() {} disconnect() {} }; globalThis.CanvasRenderingContext2D = class { fillText() {} strokeText() {} measureText() {} };
globalThis.location = { href: 'https://cfx-nui-mirage-langue/html/' };
(0, eval)(await Deno.readTextFile(new URL('langue.js', D)));
let ko = 0; const dit = (ok, t) => { if (!ok) { ko++; console.log('RATE ' + t); } };
const attendu = {
  'Il te manque 250 $.': "You're 250 $ short.", '  Police ': '  Police ', 'Acheter Burger pour 12 $ ?': 'Buy Burger for 12 $?',
  'Sur toi : 40 $. En banque : 2 500 $. Métier : Policier.': 'On you: 40 $. In the bank: 2 500 $. Job: Police officer.',
  'Compte : 40 $ · En service': 'Compte : 40 $ · On duty', 'Jean': 'Jean', 'Vêtements, 3 pièces': 'Clothes, 3 item(s)', 'Livraison en cours': 'Delivery in progress',
  'Visa pour la République de Vice : 90 $.': 'Visa for the Republic of Vice: 90 $.', 'Né le 3 mars 1990': 'Born 3 mars 1990',
};
const L = window.MIRAGE_LANGUE;
dit(L.choisir('pt-PT') === 'pt-BR' && L.choisir('zh-Hant-TW') === 'zh-TW' && L.choisir('zh') === 'zh-CN' && L.choisir('ja') === 'en' && L.choisir('') === 'fr' && L.choisir('de-AT') === 'de', 'choisir');
L.mettre('en');
globalThis.NodeFilter = { SHOW_TEXT: 4, SHOW_ELEMENT: 1 };
(0, eval)(await Deno.readTextFile(new URL('langues/en.js', D)));
for (const [a, b] of Object.entries(attendu)) { const v = L.dire(a); if (v !== b) console.log(JSON.stringify([a, v, b])); }
const t0 = performance.now(); for (let i = 0; i < 300; i++) L.dire(`Phrase inconnue numéro ${i}, sans rien de connu`); console.log('300 textes inconnus :', Math.round(performance.now() - t0), 'ms');
for (const e of Deno.readDirSync(new URL('langues/', D))) { let n = 0; window.MIRAGE_DICO = (c, d) => { n = Object.keys(d).length; dit(c + '.js' === e.name, e.name); }; (0, eval)(await Deno.readTextFile(new URL('langues/' + e.name, D))); dit(n > 1900, `${e.name} : ${n} textes`); }
console.log(ko ? `${ko} RATE` : 'langue : REUSSI');
