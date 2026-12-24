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
| Habilidades 1, 2 e 3 | Q, F, G | RB, LT, RT |
| Ferramenta (acessório) | H | direcional cima |
| Supremo (barra cheia) | V ou R | direcional baixo |
| Despertar (aura cheia ou pouca vida) | X | R3 |
| Trocar de herói | Tab ou C | direcional esquerda/direita |
| Pausa | Esc ou P | Menu |

Brilho **dourado** se apara. Círculo **vermelho** se esquiva. No ar, leve continua o combo e pesado derruba.

## Habilidades, equipamento e progresso
No menu, **Equipe e habilidades**: equipar (3 habilidades, supremo, arma, 3 acessórios), árvore de habilidades e atributos. Vencer dá experiência (o nível libera itens), almas (atributos) e pontos (árvore); o progresso fica em `user://progresso.json`. O terceiro espaço de habilidade abre na árvore.

Combos: um golpe que acerta cancela em habilidade, ferramenta ou supremo; pesado com o inimigo no ar persegue; no ar, a esquiva troca de lado e recomeça a sequência, e habilidades continuam o combo.

### Formas, trajes e forja
- **Despertar:** Shinkai vira a Forma Dourada (golpe leve acerta duas vezes, corrente que queima de perto, Caça-Relâmpago e Azrael); Mikhail, a Forma Prateada (esquiva mais longa, passos rápidos, Alice e Soco de Tornado). Dura 18 s. Thomas não tem outra forma, como no jogo web. As quatro habilidades de forma não se equipam.
- **Armas:** cada arma trocada luta no seu próprio estilo, com os tempos e a empunhadura dela (`tools/styles.mjs`); Mikhail ganhou o Sambo.
- **Suplex** ergue o inimigo e emenda até três (leve na queda). **Rifle:** segure H, mire e solte; na cabeça quase em dobro. **Picareta:** fica no chão até alguém passar por cima.
- **Trajes:** Natal, Armadura Gótica, Vestes de Caçador e Corpo Base (`tools/outfits.mjs`).
- **Forja e relíquias** (menu da equipe): vitórias deixam material; têmpera +1 a +5 (8% de dano cada), Lança de Geada e Machado de Chifre só existem depois de forjados; cada relíquia dá 6% de vida. O material também se compra com almas. `Progress.add_mats` e `Progress.add_relic` servem para o mundo aberto entregar achados.

A lógica está em `scripts/progress/`. Testes: `tools/test_progress.gd` (usa um arquivo de progresso separado). Modelos e animações das armas e trajes: `cd tools && node weapons.mjs ../../vatBattles && node styles.mjs ../../vatBattles && node outfits.mjs ../../vatBattles`. Conferência visual: `tools/weapon_sheet.gd` e `tools/formas_shot.gd`.

Várias habilidades continuam mais simples que no jogo web, e não entraram Disparo Elétrico, Raijin, Veneno, Cinético, Genjutsu e Ventania. As habilidades especiais usam a empunhadura da arma original do herói.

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
- Mundo aberto, história, cenas e diálogos, online.
