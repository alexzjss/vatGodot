# Campanha e direção de cenas

Os IDs, ordem, textos, elenco, trocas de arena, locais e ícones vêm de vatBattles.
O conversor gera `data/{chapters,scenes,story}.json`, os modelos de cena e o palco
a partir do mesmo checkout. O jogo não carrega JavaScript. Para atualizar as
falas ou os capítulos, reconverta a origem conforme o README.

## Fluxo

- **História** abre o quadro de atos. Partes não escritas na origem continuam
  “Em produção”. Cenas são revisáveis; finais abrem com a vitória. As seis caçadas
  ocupam dois ramos que se juntam na Fronteira.
- Ao escolher uma batalha não vencida (fora o tutorial), o destino vai para o
  mundo. Ao chegar, a equipe é escolhida e a abertura toca antes de iniciar o
  encontro. Na revisão da batalha, “Só a batalha” pula a abertura; tentar de
  novo também não a repete. A Costa da Natureza abre o mundo sem encontro.
- Na cena, confirme, clique ou toque para avançar; segure por 900 ms ou use
  Voltar/Pular para terminar. Narração não tem nome; quem fala tem um traço de
  tinta na sua cor. Elenco e câmera são do palco, não da simulação.
- O progresso de capítulo e a melhor nota ficam, provisoriamente, em
  `user://campanha.cfg` (schema 1). Sem nota informada pelo combate, a vitória
  aparece com ✓. A persistência por slot continua a cargo da frente de saves.

## Integração

O nó `main.story` expõe entradas para as outras frentes, sem um novo autoload:

| Adaptador | Contrato |
|---|---|
| `encounter_factory(request) -> Node` | Recebe descritor de `Session`: `mode`, `chapter`, `party`, `boss`, `arena`, `chapter_boss`, `from`, `tutorial`, `return_to_world`. A caçada começa no chefe/arena do caso. Emite o desfecho final com `Session.finish_encounter(&"victory")` ou `&"defeat"`; transições intermediárias não encerram o capítulo. Se houver nota, chama `flow.set_encounter_rank(0…3)` **antes** de finalizar. |
| `world_factory(destination) -> Node` | Recebe `chapter` e `places` (IDs do atlas; vazio se não há código publicado). Se o mundo já está em cena, escuta `Session.story_destination_changed`. Na interação que inicia o capítulo, chama `Session.arrive_story_destination(id)`. O mundo deve reter a trilha/posição da ida para restaurá-la na volta. |
| `atlas_factory() -> Node` | Abre o mesmo mapa da exploração; use `flow.travel(chapter)` ou `flow.start_chapter(id)` conforme a escolha do mapa. |
| `party_factory(chapter, allowed, confirm, cancel)` | Seleção de equipe e equipamento. Chama `confirm(party)` em ordem ou `cancel()`. Sem adaptador, a seleção fina permite escolher somente o elenco válido. |
| `arena_factory(id) / actor_factory(id) -> Node3D` | Opcional, devolve uma instância própria para o palco. Pode devolver `null` para usar o GLB derivado. Não transfere os nós vivos de uma luta ao palco. |

O Prólogo A tem a abertura especial da estrela e do sino. O início da missão
pode chamar `main.story.play_prologue_opening(resume)` quando seu roteiro chegar
a esse ponto. A despedida dirigida do tutorial pertence à sequência especial
do encontro (após a luta, antes de voltar ao título), não às falas de `CENAS`.
Chamando `flow.play_encounter_scene(&"aula", resume)`, a missão do Sol usa as
falas dirigidas da aula no ponto correto do encontro.

Enquanto não há adaptadores de missões/mundo, o jogo mostra o destino solicitado
em vez de simular uma batalha fictícia. Os palcos derivados trazem geometria
e cores dos cenários originais, com luz e desfoque de fundo em Godot; materiais
procedurais em movimento, roupas/armas selecionadas e o terreno contínuo de
`wild` dependem dos módulos de arte, equipamento e exploração.

## Verificação

```sh
godot --headless --path . --fixed-fps 120 --script tests/story_flow.gd
godot --headless --path . --fixed-fps 120 --script tests/duel_flow.gd
```
