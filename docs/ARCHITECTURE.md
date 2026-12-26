# Arquitetura do port

O checkout de vatBattles é a referência de dados, regras e arte. O JavaScript e o Node são
ferramentas de produção de assets; as builds do jogo só executam o projeto Godot/GDScript.

## Camadas e contratos

| Camada | Responsabilidade e contrato |
|---|---|
| `tools/`, `assets/generated/` | Importação reproduzível dos assets de origem. Os caminhos retêm os IDs/nomes de origem. `data/source.json` publica a versão do manifesto, o commit e a lista de entrada; `data/tuning.json` é gerado de `TUNE`, `DIFF`, `MOVES`, `RULES` e os atributos de Shinkai. `data/cronos.json` traz a tabela de ataques, não seus comportamentos JS. `data/duel.json` liga os GLB derivados às escalas, clipes e clima. |
| `Session` (`scripts/core/session.gd`) | Único autoload inicial. `start_duel(descriptor)` aceita os IDs do catálogo e o `task` opcional resolvido pelo registro; sem argumentos abre `duel / [shinkai] / cronos / courtyard`. `shift_encounter(leg, live)` usa `EncounterShift` e emite `encounter_shifted(descriptor)` sem mudar de rota. Ao voltar ao menu, descarta o encontro. |
| `scenes/main.tscn`, `scripts/core/main.gd` | Dono da cena ativa. Reage a `Session.route_changed(route)`, substituindo a abertura/menu ou instanciando `scenes/combat/duel.tscn`. Nenhum estado de simulação sobrevive à troca de cena. |
| `scripts/combat/duel_state.gd` | Simulação sem nós, leitura de entrada ou dependência visual. Recebe ações com buffer de tempo e um vetor de movimentação, mantém posições/vida/postura/tempos. Publica `feedback(kind)` após o fato e `finished(result)` uma vez. |
| `scripts/combat/duel.gd` | Adapta entrada, arena 3D, animações, câmera e foley à simulação. Avança a missão a 120 Hz no mesmo relógio de combate (a missão pode dirigir trechos cinemáticos), encaminha golpes, fases e resultado e consome a troca de trecho sem finalizar a sessão. `encounter_feedback(source, kind, data)` publica as filas de chefe e missão para UI/VFX, com `source` igual a `boss` ou `task`. |
| `scripts/ui/` | `front.gd` emite ações para Session; `duel_hud.gd` apresenta valores, feedback e ações de pausa/volta. UI não decide dano. O sinal de retorno do HUD não muda as regras da simulação. |

### Identidade, escala e tempo

- Chaves de dados e assets preservam os IDs exatos de JS; mensagens em runtime usam
  `StringName` (JSON usa string). Nunca derive ID de um texto traduzido. Clipes preservam
  a caixa dos nomes de origem (por exemplo `dodgeB`).
- Posições em metros: +Y acima; yaw zero encara +Z, como o código original. A câmera Godot
  enxerga em −Z, então aponta com `look_at`. O input fica relativo ao rumo da câmera.
- Segundos, radianos para yaw, ângulos de hitbox importados em graus. Passo físico fixo
  de 120 Hz para resolver janelas curtas; tempos de golpes são segundos de clipe divididos
  pela taxa de reprodução. Hitstop congela a simulação, pausa congela o encontro inteiro.
- Entrada manda nomes semânticos: `move_{forward,back,left,right}`, `look_{up,down,left,right}`,
  `light`, `heavy`, `parry`, `dodge`, `lock_target`, `pause_game`.
  `scripts/core/controls.gd` instala padrões de teclado, mouse e controle. O buffer usa
  `TUNE.input.buffer`. Remapeamento, toque e mouse-look ficam para a camada de entrada completa.
- Fluxo entregue: `title → menu → combat`; dentro de combate, `intro → fight → end` e pausa
  local. Resultado é `victory` ou `defeat`. Seleção/viagem/cenas e slots de save vêm depois.
  Para persistência, reservar `user://` com versão de schema; salvar IDs/progresso, nunca
  caminhos absolutos de assets ou instâncias de nós. Não há leitura de saves web nesta fatia.

### Fronteira com mundo e campanha

O mundo/campanha deve pedir encontros por IDs através de Session, não montar combatentes.
Cena/arena/via de acesso pertence ao mundo; simulação e dano ficam em combate, lógica exclusiva
da missão em um adaptador. A saída `encounter_finished` deve permitir salvar progresso ou
retomar exploração sem o HUD conhecer missões. Se um GLB do ID da arena ou do personagem
não estiver disponível, o duelo usa a arte base (Pátio, Shinkai, Cronos) sem trocar os IDs
da simulação. O controle do jogador ainda usa as regras de Shinkai.

## Próximos blocos em paralelo

| Unidade | Fonte vatBattles → destino vatGodot |
|---|---|
| Combate jogável | `src/combat/{player,gear,arts,duel}.js`, `src/anim/{pose,strikes,playerClips}.js` → `scripts/combat/actors/`; combos, golpes, execução, recursos, aliados, formas, câmera e rig em tempo real. |
| Adversários e objetivos | `src/combat/{boss,bosses,attacks,hour}.js`, `src/anim/bossClips.js`, scripts de missões/caçadas/torneio → `scripts/combat/bosses/`, `scripts/tasks/`; completar Cronos e expandir o conteúdo. |
| Arte e ambientes de batalha | `forge/`, `src/world/` (arenas), `src/render/`, `src/vfx/` → `tools/`, `shaders/`, `scenes/arenas/`, `scripts/vfx/`; materiais de lutadores, traço ligado à arma, iluminação e comparação visual. |
| Exploração e mapa | `src/world/wild/`, `src/combat/wild/`, `src/ui/tacmap/` → `scripts/world/`, `scenes/world/`; mesmo relevo no mapa e nas colisões, segredos, masmorras e travessia. |
| História e direção | `src/story/{chapters,scenes,stage,voice}.js`, `src/ui/story.js` → `scripts/story/`, `scenes/story/`; atos, diálogos 3D, carregamento e conexão com encontros. |
| Interface e persistência | `src/ui/`, `src/core/binds.js`, `src/combat/gear.js` → `scripts/ui/`, `scripts/progress/` e serviço de save; seleção/menu final, progresso, equipamento, forja, opções e toque. |
| Áudio, distribuição e paridade | `src/audio/`, `sounds/`, testes e plataformas web → `scripts/audio/`, `tests/`, export; música adaptativa, matriz de paridade e smoke tests. |

Para evitar conflitos, cada frente é dona dos seus subdiretórios e propõe ajustes transversais
(IDs, Session, eventos, manifesto) antes de editar o núcleo. O bake dos lutadores, pátio e shaders
da fatia não implica fidelidade de todos os modos: ainda faltam ataques especiais/efeitos de
Cronos, materiais e iluminação equivalentes, trilha, título 3D e telas finais do original.
