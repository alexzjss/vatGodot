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

Os que o jogo web desenha por código saem de `tools/creatures.mjs` e `tools/wild.mjs`, chamados pelo `convert.mjs`. `tools/foe_shot.gd` fotografa qualquer oponente.

Os modelos e animações em `assets/` são gerados a partir do jogo web:

```bash
cd ../vatBattles && npm ci
```

```bash
cd ../vatGodot/tools && npm i && node convert.mjs ../../vatBattles
```

## Fotos sem tela
`GODOT=/caminho/godot tools/shot.sh wide` (`wide`, `duel`, `hero`, `boss`) grava em `build/`.

## Modos

- **Campanha:** os capítulos do jogo web, um oponente depois do outro.
- **Duelo:** qualquer um dos oponentes portados, em qualquer arena.
- **Mundo aberto:** os três andam pela terra (WASD/analógico, mouse/analógico direito para a câmera, Shift/RB corre, E/A interage, Tab troca quem vai à frente, M/Select mapa, Esc/Start pausa). Bandos que alcançam o grupo começam uma luta; os grandes esperam um desafio; fogueiras salvam e permitem viajar. Progresso em `user://world.json`. Código em `scripts/world/`, testes em `tools/test_world.gd`, fotos com `tools/world_shot.gd`, dados gerados por `tools/world.mjs`.
- **História:** antes de cada luta da campanha há uma cena (Enter, Espaço ou A avançam; Esc ou Start pulam), com falas nas mudanças de fase e no fim. Textos em `assets/data/story_*.json`, nomes em português em `assets/data/pt_titles.json`, código em `scripts/story/`, progresso em `user://story.json`, teste em `tools/test_story.gd`.
- **Menu:** M, Backspace ou Select na pausa ou no fim da luta.

## Gerar os dados de novo a partir do jogo web

```bash
cd tools && npm install && cd ..
```
```bash
node tools/convert.mjs ../vatBattles && node tools/arenas.mjs ../vatBattles
```

`tools/test_all.sh` põe o computador para lutar contra todos os oponentes e acusa erros de script; `tools/test_flow.gd` confere menu, campanha e volta ao menu.

## Ainda não portado

- Mecânicas próprias de cada batalha (lasers, invocações, veículos, dragão voador, caçadas, tiro do telhado, mãos nuas no torneio). Cada chefe usa só os ataques de corpo, projéteis e ondas.
- No mundo aberto: a árvore dourada, o celeiro, o túnel, o vazio violeta e o castelo sem fim; missões, cavalos, comércio.
- Inventário e equipamento, árvore de habilidades, som e música, online.
