# Vínculos Além do Tempo (Godot)

Reimaginação em Godot 4.8 de [vatBattles](https://github.com/alexzjss/vatBattles): anime dramático, ação e combo, co-op online com um mestre de jogo.

## Abrir
Abra a pasta no Godot 4.8 e aperte F5.

## Jogar
Você controla um herói por vez; os outros dois são do computador.

| Ação | Teclado e mouse | Controle (Xbox) |
|---|---|---|
| Mover / câmera | WASD / — | analógicos |
| Golpe leve (até 4 seguidos) | J ou botão esquerdo | X |
| Golpe pesado; após 2 leves, lança para o alto | K ou E | Y |
| Esquiva (cancela golpes) | Espaço ou Shift | A |
| Parry | L ou botão direito | B ou LB |
| Habilidade | Q | RB |
| Supremo (barra cheia) | V ou R | direcional baixo |
| Trocar de herói | Tab ou C | direcional esquerda/direita |
| Pausa | Esc ou P | Menu |

Brilho **dourado** se apara. Círculo **vermelho** se esquiva. No ar, leve continua o combo e pesado derruba.

## Teste automático
O computador luta sozinho, sem tela:

```bash
godot --headless --path . --fixed-fps 60 -- --bot --frames=10800 --seed=1
```

`tools/play.sh 420,900 1` salva prints da luta nesses quadros.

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
