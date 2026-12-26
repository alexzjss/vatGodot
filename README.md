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
o checkout de origem. Os presets Windows e Linux usam os templates de exportação da mesma versão
do Godot e escrevem em `build/` (crie as subpastas antes de exportar).

**Controles:** WASD/setas ou stick esquerdo; J/clique esquerdo ou X para leve; E/K/clique direito
ou Y para pesado (segure para carregar); L/clique do meio ou B/LB para aparar; F ou A para esquivar;
Tab/R3 para fixar a câmera, stick direito para orbitar; Esc/P/Start para pausar.

## Teste

```sh
godot --headless --path . --fixed-fps 120 --script tests/duel_flow.gd
godot --headless --path . --fixed-fps 120 --script tests/boss_flow.gd
```

Para regenerar o catálogo versionado de adversários: `node tools/export_boss_catalog.mjs ../vatBattles`.

[Arquitetura e fronteiras do port](docs/ARCHITECTURE.md).
