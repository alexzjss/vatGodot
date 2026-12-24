# Vínculos Além do Tempo (Godot)

Reimaginação em Godot 4.8 de [vatBattles](https://github.com/alexzjss/vatBattles): anime dramático, ação e combo, co-op online com um mestre de jogo.

## Abrir
Abra a pasta no Godot 4.8 e aperte F5.

## Converter os lutadores de novo
Os modelos e animações em `assets/` são gerados a partir do jogo web:

```bash
cd ../vatBattles && npm ci
```

```bash
cd ../vatGodot/tools && npm i && node convert.mjs ../../vatBattles
```

## Fotos sem tela
`GODOT=/caminho/godot tools/shot.sh wide` (`wide`, `duel`, `hero`, `boss`) grava em `build/`.
