# Le moteur Mirage

Le moteur Mirage est [Suspect Native](https://github.com/DKSus17/Suspect) (GPL-3.0-or-later, lui-même issu de Darner et de Hustler) avec quelques changements de Mirage. Il reste sous GPL-3.0-or-later. Mirage ne fournit pas le jeu.

Les changements sont dans `mirage.py`, qui les applique au code de Suspect Native :

- les panneaux en jeu prennent le violet nuit de Mirage au lieu du bleu glace ;
- le petit overlay dit « Mirage », sans le S de Suspect ;
- le menu en jeu du moteur ne s'ouvre plus (F1, F10, manette) : ses réglages sont dans le launcher, et le menu pause du jeu n'a plus l'entrée « Menu Suspect » ;
- les overlays sont ceux des maquettes de Mirage.

Version de départ actuelle : Suspect Native 3.1.0.

## Le compiler (Linux, comme le launcher)

Il faut Rust, cargo-xwin, clang et lld. Avec le code source d'une version de Suspect Native (`Suspect-Native-<version>-source.zip` de leur release) décompressé dans `moteur-src` :

```sh
python3 moteur/mirage.py moteur-src
(cd moteur-src/native && cargo xwin build --release --target x86_64-pc-windows-msvc -p suspect-native-maker)
mkdir -p pieces/native pieces/d3d12
cp moteur-src/native/target/x86_64-pc-windows-msvc/release/suspect_native.dll moteur-src/native/target/x86_64-pc-windows-msvc/release/suspect-native-maker.exe pieces/native/
# pieces/d3d12/D3D12Core.dll : le runtime Direct3D de Microsoft (Agility SDK 620), celui que le programme de Suspect embarque.
(cd moteur-src && SUSPECT_NATIVE_NATIVE_DIR=$PWD/../pieces/native SUSPECT_NATIVE_D3D12_DIR=$PWD/../pieces/d3d12 SUSPECT_NATIVE_COMMIT=mirage \
  cargo xwin build --release --target x86_64-pc-windows-msvc -p suspect-native)
MIRAGE_ENGINE=$PWD/moteur-src/target/x86_64-pc-windows-msvc/release/suspect-native.exe sh installer/build.sh
```

L'installateur met alors le moteur dans `moteur\mirage-native.exe`. Au lancement du jeu, le launcher le copie à côté de celui de Suspect, dans le même dossier, pour retrouver le jeu déjà préparé ; celui de Suspect n'est pas touché et reste disponible dans Réglages.

À chaque nouvelle version de Suspect Native : reprendre son code, relancer `mirage.py` (il s'arrête si un endroit a changé), recompiler.
