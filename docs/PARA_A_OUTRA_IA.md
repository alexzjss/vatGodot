# Instruções para a segunda IA

Este repositório é a reescrita em **Godot 4.8** (GDScript) do jogo web "Vínculos Além do Tempo"
(repositório `alexzjss/vatBattles`, que você precisa ter aberto ao lado, **somente para leitura**).
O objetivo é refazer o jogo inteiro com visual melhor (anime dramático: traço forte, luz contrastada,
efeitos exagerados), mais ação e combos, textos em português. **Online fica para depois: não faça.**

## Sua parte (metade do que falta)

### A. Lutadores desenhados por código
`tools/convert.mjs` pula os oponentes que não têm modelo pronto (rode-o para ver a lista `skipped`):
a Besta do Kansas (`src/characters/beast.js`, animada por alvos de mãos, cabeça e caudas), a fera da
cela e os três heróis "doentes", Radamanto, Sata, a Serpente, o Trovão, o Piasa, o Corvo, o Coração,
e os sem tabela de ataques (kansas, prison, wyrm, hunts). Em `src/combat/bosses.js`, `figure`/`own`
dizem como cada corpo é construído. Devem aparecer no Duelo e na Campanha (o capítulo "beast" está
desativado no menu) e passar em `tools/test_all.sh`. Comece pelos que destravam capítulos inteiros.

### B. História, diálogos e português
Falas, aberturas, cenas de fase e finais do jogo web (`src/campaign.js`, `src/ui`, os `hud.talk` e
`hud.cine` em `src/combat/*.js`, `journey.js`, `hour.js`, `last.js`, `omen.js`), traduzidos para
português em `assets/data/story_*.json`. Na Godot: cena antes de cada luta (câmera na arena, caixa de
diálogo, avançar e pular com teclado e controle), falas no meio da luta, final por capítulo, progresso
em `user://`. Traduza também títulos de chefes, fases e arenas que ainda aparecem em inglês.

### C. Mundo aberto
Há um **começo não verificado**: `tools/world.mjs` exporta o mundo do jogo web para `assets/world/`
(terreno, cenário, alturas, `world.json`). Nada no jogo usa isso ainda; confira antes de confiar.
Falta: andar com os três heróis, câmera livre, inimigos comuns que entram em combate, pontos de
interesse, chefes do mundo (`w_*`, sata, mamonwild, wild em `bosses.js`), mapa/bússola, entrada no
menu e progresso salvo. O combate atual assume um chefe e uma arena circular: prefira uma camada
própria a reescrever `game.gd`.

## Não mexa (a outra sessão está fazendo)
- Habilidades, árvore, equipamento, armas, inventário: `scripts/progress/`, `tools/weapons.mjs`, `assets/weapons/`
- Objetivos das batalhas (ondas, civis, correntes, etc.): `scripts/tasks/`
- Visual e opções: `shaders/`, `scripts/fx.gd`, `scripts/fighter.gd`, `scripts/settings.gd`

## Para não haver conflito
1. Trabalhe num branch seu, saído da `main` (por exemplo `outra-ia`). **Não faça push direto na `main`.**
2. Sua lógica vai em pastas próprias: `scripts/story/`, `scripts/world/`.
3. Em arquivos compartilhados (`scripts/combat/game.gd`, `hero.gd`, `boss.gd`, `hud.gd`,
   `scripts/menu.gd`, `project.godot`, `README.md`) faça só ganchos pequenos.
4. Antes de entregar: `git merge origin/main` e rode os testes.

## Como rodar e testar
- Depois de criar `class_name` ou adicionar asset: `godot --headless --path . --import`
- Testes: `godot --headless --path . --fixed-fps 60 --script tools/test_flow.gd` (também
  `test_input.gd`, `test_mech.gd`) e `GODOT=/caminho/godot tools/test_all.sh`
- Use sempre um limite de tempo: um erro de sintaxe pode travar o processo.
- Capturas: `tools/play.sh`, `tools/mech_shot.gd`. Olhe as imagens antes de dar algo por pronto.
- A Godot não lê `KHR_mesh_quantization`: exporte normais em ponto flutuante.
- Mais detalhes no `README.md`.
