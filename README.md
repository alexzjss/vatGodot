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

**Controles:** WASD/setas ou stick esquerdo; J/clique esquerdo ou X para leve; E/K/clique direito
ou Y para pesado (segure para carregar); L/clique do meio ou B/LB para aparar; F ou A para esquivar;
Tab/R3 para fixar a câmera, stick direito para orbitar; Esc/P/Start para pausar.

## Exportar para Windows e Linux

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
```

[Arquitetura e fronteiras do port](docs/ARCHITECTURE.md).
