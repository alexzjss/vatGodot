# Vínculos Além do Tempo — Godot

Port nativo em GDScript do [vatBattles](https://github.com/alexzjss/vatBattles).
A primeira fatia cobre abertura → menu → Shinkai contra Cronos, no Pátio em ruínas.
Não é ainda o jogo completo.

## Preparar e rodar

Use Godot 4.8 (Forward+) e Node.js 22. Com os dois repositórios lado a lado:

```sh
npm --prefix ../vatBattles ci
node tools/convert_assets.mjs ../vatBattles
godot --headless --path . --import
godot --path .
```

O conversor lê os assets versionados no checkout de origem e as fontes instaladas pelo lockfile.
Use um checkout limpo do commit desejado. `assets/generated/data/source.json` registra o commit e o
inventário. Os derivados e o cache de importação não entram no Git; refaça a conversão após trocar
o checkout de origem.

Para regenerar somente as arenas e seus manifestos, rode `node tools/bake_arenas.mjs ../vatBattles`.
O bake exclui o mundo aberto (`wild`) e registra o estado inicial das arenas. Os GLB usam
`COLOR_0` para a cor RGBA e `TEXCOORD_1.x` (`UV2.x` no Godot) para o índice inteiro de material
do cel shader. Os nomes das malhas e dos materiais dão a categoria do shader; os efeitos
animados continuam a depender da implementação de runtime.

Instancie `scenes/arenas/arena_stage.tscn` e chame `load_arena(id)` para trocar o cenário,
a iluminação e o clima. A chamada retorna os metadados da arena ou um dicionário vazio se a cena
não estiver disponível, mantendo a arena anterior. O loader não altera a simulação.

**Controles:** WASD/setas ou stick esquerdo; J/clique esquerdo ou X para leve; E/K/clique direito
ou Y para pesado (segure para carregar); L/clique do meio ou B/LB para aparar; F ou A para esquivar;
Tab/R3 para fixar a câmera, stick direito para orbitar; Esc/P/Start para pausar.
No menu, **Duelo em trio** abre o combate em grupo. No teclado, B troca de herói,
H usa o frasco, Q/I usa a habilidade, R (segure) carrega aura e zênite,
T ativa a forma e V executa o supremo. A tela **Controles** permite remapear os botões.

## Exportar para Windows e Linux

A ação **Exportação Windows e Linux** testa o jogo e publica o executável Windows
e o pacote Linux x86_64 na [pré-release contínua `latest`](https://github.com/alexzjss/vatGodot/releases/tag/latest)
a cada push em `main` ou execução manual. Tags `v*` também geram uma release com
a versão da tag. A descrição da pré-release indica o commit da build atual.

Em um ambiente Bash com Godot 4.8 estável e Python 3:

```sh
tools/export_release.sh all --install-templates
tools/export_release.sh linux --skip-convert
tools/export_release.sh windows --vatbattles-dir "/caminho/para/vatBattles"
```

O alvo padrão é `all`. Por padrão, o script instala as dependências do checkout limpo de
vatBattles com `npm ci` e reconverte os assets. Use `--skip-convert` para reaproveitar os
assets já gerados, sem precisar de Node no ambiente de build. O script confere o manifesto,
importa os recursos no Godot e verifica o PCK embutido nos executáveis.

`--install-templates` baixa o arquivo oficial do Godot 4.8 (1,35 GB) se faltarem os templates
de release do alvo. Os executáveis ficam em `build/linux/VinculosAlemDoTempo.x86_64` e
`build/windows/VinculosAlemDoTempo.exe`. Distribua apenas o executável da plataforma: o jogo
não precisa de Node, do checkout ou de um PCK separado.

## Teste

```sh
godot --headless --path . --fixed-fps 120 --script tests/duel_flow.gd
godot --headless --path . --script tests/art_runtime.gd
godot --headless --path . --fixed-fps 120 --script tests/duel_trio_flow.gd
godot --headless --path . --fixed-fps 120 --script tests/boss_flow.gd
godot --headless --path . --fixed-fps 120 --script tests/story_flow.gd
```

Retire `--headless` do teste de arte para exercitar a compilação dos shaders no renderizador
Forward+ e verificar as pilhas de texturas importadas. Os lutadores convertidos preservam
`_MAT` e espelham seu índice em `UV2.x`, o atributo lido pelo shader.

Para regenerar o catálogo versionado de adversários: `node tools/export_boss_catalog.mjs ../vatBattles`.

[Arquitetura e fronteiras do port](docs/ARCHITECTURE.md).
[Campanha e direção de cenas](docs/CAMPANHA.md).
