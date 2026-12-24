# Vínculos Além do Tempo (Godot)

Reimaginação em Godot 4.8 de [vatBattles](https://github.com/alexzjss/vatBattles): anime dramático, ação e combo, co-op online com um mestre de jogo.

## Abrir
Abra a pasta no Godot 4.8 e aperte F5.

## Jogar sem abrir o editor
**Windows (baixar pronto):**

1. No GitHub, abra **Releases** e escolha **Versão de teste** (marcada como *Pre-release*).
2. Baixe `VinculosAlemDoTempo-windows.zip`, extraia e abra `VinculosAlemDoTempo.exe`.
3. O Windows pode avisar que o programa é desconhecido (ele não é assinado): **Mais informações** e depois **Executar assim mesmo**.

A versão é refeita a cada push na `main` (leva alguns minutos; acompanhe na aba **Actions**). Cada execução também guarda o `.exe` como artefato `VinculosAlemDoTempo-windows`. Precisa de placa de vídeo com suporte a Vulkan.

**Gerar no seu computador:** instale os export templates na Godot 4.8 (**Editor > Gerenciar modelos de exportação**) e rode, no Linux ou no Git Bash:

```bash
GODOT=/caminho/godot tools/export.sh todos   # ou windows / linux
```

Os executáveis saem em `build/windows/` e `build/linux/`. Arquivos `.json` e `.bin` entram no pacote pelos filtros de `export_presets.cfg`.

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

As dicas na tela trocam sozinhas entre teclado e controle conforme o último botão apertado. Nos menus, A confirma e B volta.

Brilho **dourado** se apara. Círculo **vermelho** se esquiva. No ar, leve continua o combo e pesado derruba.

## Interface
- **Abertura** animada e menu com o caçador escolhido em cena.
- **Tutorial** (no menu): nove lições jogadas contra um Cronos que só ataca quando a lição pede.
- **Pausa:** continuar, lista de golpes (do que cada herói tem equipado; Q/E ou LB/RB troca de herói), opções, reiniciar e sair.
- Transições e tela de carregamento com dica entre o menu e as lutas.

Tudo em `scripts/ui/`. Testes: `tools/test_ui.gd`; capturas: `tools/ui_shot.gd`. Fontes Grenze Gotisch e Barlow Condensed (SIL OFL, em `assets/ui/fonts/`).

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

## Cenários

As 50 arenas têm cada uma o seu visual, definido em `scripts/arena_themes.gd`: céu (lua, aurora, cometa,
horizonte em silhueta, teto de caverna), piso pintado no shader (neve, terra, tábuas, metal, água, rocha em
brasa, mármore, gelo, carne, selo, areia, paralelepípedo), clima em partículas (`arena_weather.gd`), coisas
vivas ao fundo (`arena_life.gd`) e a resposta do chão a golpes fortes (`arena_react.gd`). Os `.glb` não mudaram.

- A opção Qualidade reduz partículas, luzes e relevo; no Baixa não há névoa volumétrica, SSAO nem reflexos.
- Para não esconder os avisos de perigo, os pisos claros são escurecidos, o brilho dos padrões é fraco dentro
  do ringue e as partículas somem perto da câmera.
- Fotos de arenas: `xvfb-run -a godot --path . --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60
  --resolution 1280x720 --script tools/arena_shot.gd -- nome --fx snow blaze` (saem em `build/`).

## Dificuldade e equilíbrio
Em **Opções**, Fácil, Normal ou Difícil mudam a vida dos chefes e o dano dos golpes deles (vale a partir da próxima luta). O ajuste por chefe fica em `scripts/combat/balance.gd`. `tools/test_balance.gd` põe o computador para lutar até o fim contra todos e mede vitórias, duração, vida que sobrou, custo por quadro, nós que ficam, personagens fora da arena e travamentos (`-- --dif=0|1|2 --seeds=3 --only=omega,one`). Os números vêm do computador jogando com o equipamento inicial, não de pessoas.

No controle, A confirma e B volta nos menus; `tools/test_pad.gd` percorre as telas e a luta só com o controle (simulado).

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
- Mundo aberto, história, cenas e diálogos, online.

## Objetivos das batalhas

Além da barra de vida, cada batalha tem o seu objetivo, mostrado no HUD com um medidor. Fica em `scripts/tasks/`: `task.gd` é a base (e a tabela chefe -> arquivo), um arquivo por objetivo, e `minion.gd`, `civilian.gd` e `target.gd` são os inimigos comuns, civis e objetos que se golpeiam.

- Ondas sem chefe: camp, square, procession, akademia, castle, muster.
- Civis: square, one, hooded (refém), procession (a regente).
- Objetos no cenário: alkor, guardian, headmaster, engine, gadreel, redgiant, agouro, azazel (sinos), trovao (dragão), x09 (correntes).
- Os demais são medidores ou regras próprias (ritual, fuga, beirada, barreira, torneio de mãos nuas etc.). A tabela `FILES` lista todos.

São versões resumidas do jogo web: seguem a ideia de cada luta, não os mesmos números nem todas as cenas. Ficaram sem objetivo (só a barra de vida e os golpes): cronos, omega, lancer, cultist, bruce e headsman (quando lutado sozinho; no portão ele entra junto com royal). Em x09 falta a primeira fase (soltar os grilhões aparando).

Teste: `$GODOT --headless --path . --fixed-fps 60 --script tools/test_tasks.gd` (heróis imortais; confirma o evento de cada objetivo e a vitória). Capturas: `tools/task_shot.gd`.


- No mundo aberto: a árvore dourada, o celeiro, o túnel, o vazio violeta e o castelo sem fim; missões, cavalos, comércio.
- Inventário e equipamento, árvore de habilidades, som e música, online.
