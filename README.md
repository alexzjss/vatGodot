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

## Modos

- **Campanha:** os capítulos do jogo web, um oponente depois do outro.
- **Duelo:** qualquer um dos oponentes portados, em qualquer arena.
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

- Lutadores que o jogo web desenha por código: a Besta do Kansas, a Fera da cela e as três versões doentes dos heróis, Radamanto, Sata, a Serpente, o Trovão, o Piasa, o Corvo e o Coração.
- Mecânicas próprias de cada batalha (lasers, invocações, veículos, dragão voador, caçadas, tiro do telhado, mãos nuas no torneio). Cada chefe usa só os ataques de corpo, projéteis e ondas.
- Mundo aberto, inventário e equipamento, árvore de habilidades, história, cenas e diálogos, som e música, online.

## Objetivos das batalhas

Além da barra de vida, cada batalha tem o seu objetivo, mostrado no HUD com um medidor. Fica em `scripts/tasks/`: `task.gd` é a base (e a tabela chefe -> arquivo), um arquivo por objetivo, e `minion.gd`, `civilian.gd` e `target.gd` são os inimigos comuns, civis e objetos que se golpeiam.

- Ondas sem chefe: camp, square, procession, akademia, castle, muster.
- Civis: square, one, hooded (refém), procession (a regente).
- Objetos no cenário: alkor, guardian, headmaster, engine, gadreel, redgiant, agouro, azazel (sinos), trovao (dragão), x09 (correntes).
- Os demais são medidores ou regras próprias (ritual, fuga, beirada, barreira, torneio de mãos nuas etc.). A tabela `FILES` lista todos.

São versões resumidas do jogo web: seguem a ideia de cada luta, não os mesmos números nem todas as cenas. Ficaram sem objetivo (só a barra de vida e os golpes): cronos, omega, lancer, cultist, bruce e headsman (quando lutado sozinho; no portão ele entra junto com royal). Em x09 falta a primeira fase (soltar os grilhões aparando).

Teste: `$GODOT --headless --path . --fixed-fps 60 --script tools/test_tasks.gd` (heróis imortais; confirma o evento de cada objetivo e a vitória). Capturas: `tools/task_shot.gd`.

