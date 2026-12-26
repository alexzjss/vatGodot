# Vínculos Além do Tempo — Unity

Reconstrução do zero de *Vínculos Além do Tempo* em **Unity 6 LTS (6000.0.32f1)** com a **Universal Render Pipeline (URP)**. A proposta é um jogo de ação em 3D com visual de anime, combate em trio e uma campanha ligada pela exploração em mundo aberto. A vertical slice cobre os três prólogos e o primeiro confronto, **Ataque ao Bunker**. A versão web em `vatBattles` é referência de conteúdo e fonte para as ferramentas de migração, não uma dependência para jogar.

## Abrir e testar no Unity

1. Instale o editor **6000.0.32f1** pelo [Unity Hub](https://unity.com/download). No Hub, em **Projects → Add → Add project from disk**, selecione a raiz deste repositório (a pasta que contém `Assets`, `Packages` e `ProjectSettings`).
2. Abra o projeto e aguarde a importação. O pipeline padrão em **Project Settings → Graphics** é `Assets/_Project/URP.asset`, com o **Universal Renderer** em modo **Forward**.
3. Em **Edit → Project Settings → Player → Active Input Handling**, selecione **Input System Package (New)**. Reinicie o editor se solicitado. O UGUI 2.0 inclui TextMesh Pro; se for usá-lo, importe os recursos essenciais em **Window → TextMeshPro → Import TMP Essential Resources**.
4. Execute **VAT → Bootstrap Vertical Slice Scene**. O menu gera a cena em `Assets/_Project/Scenes/` a partir dos seeds e dos FBXs. Pressione **Play** para percorrer os prólogos A, B e C no palco 3D e enfrentar Ômega no bunker. O trio usa os FBXs próprios; Ômega e os NPCs usam o manequim do esqueleto mestre, e a cenografia ainda é provisória.

| Ação | Teclado / mouse | Controle (nomes Xbox) |
|---|---|---|
| Avançar diálogo | Enter ou Espaço | A |
| Mover | WASD | Analógico esquerdo |
| Golpes leve / pesado | J ou clique esquerdo / K | X / Y |
| Guarda / aparo | Q | LB |
| Trocar de herói | Tab | RB |
| Supremo / frasco / levantar | R / H / F | RT / ↑ no direcional / A |
| Desistir com o trio caído / tentar novamente após derrota | Enter / Enter | Select / A |

O aparo perfeito exige iniciar a guarda até 0,11 s antes do impacto. O supremo carrega acertando golpes. Tentar novamente reinicia a batalha sem repetir os prólogos.

O bootstrap gera `Art/Animations/VAT_Character.controller` (também em **VAT → Build Character Animator**; um controller existente é mantido, então apague-o para regerar) e põe em cada modelo o Animator, o `SkeletonSocketBinder` e o `JointConstraintEnforcer`. O `VatCharacterAnimator`, na raiz do lutador, toca os clipes; `Core/Combat/CombatAnimationCatalog.cs` diz qual clipe corresponde a cada estado e golpe. Cada clipe de ação é acelerado para caber na janela de recuperação existente, e o dano sai no quadro de contato do clipe, sem eventos de animação: dash, esquiva ou dano recebido antes disso cancelam o golpe. Hitstun, queda e morte ainda não têm clipe próprio e seguem com a inclinação procedural sobre a guarda.

Sem o `VatCharacterAnimator`, vale o contrato anterior: um Animator no mesmo objeto do `FighterController` com `CombatState` e `Strike` inteiros, `Grounded` booleano e `Action` trigger, e os eventos de animação `Strike` e `EndRecovery`.

## Materiais

- `VAT/AnimeCelLit`: duas ou três faixas com limiares, suavidade e tintas de sombra ajustáveis. A cor usa a luz direcional principal e o ambiente das sondas. Use o contorno apenas em malhas fechadas com normais suavizadas; a espessura é em unidades do mundo.
- `VAT/Anime VFX Trail`: atribua a um Trail Renderer ou à malha de um golpe. UV.x percorre o traço, UV.y vai de uma borda à outra. Use **Additive** para energia ou **Alpha** para tinta; a textura modula cor e opacidade.

## Testes do Core

Instale o **SDK .NET 8** e execute na raiz. Os testes xUnit rodam sem o Editor Unity; validam as regras de combate, exploração, mapa e campanha, além da leitura do elenco de referência.

```sh
dotnet test Tests/VAT.Core.Tests/VAT.Core.Tests.csproj
```

## Esqueleto Humanoid mestre

Todos os modelos humanos devem partir de `Assets/_Project/Art/Rigging/VAT_HumanoidMasterRig.fbx` (60 ossos, T-pose) ou de um preset em `Art/Rigging/Presets/`. A especificação canônica fica em `Core/Rigging/` (ossos, limites articulares, sockets) e em `Tools/blender/vat_skeleton_spec.py`; o teste xUnit compara as duas pelo manifesto `Data/Seed/master_skeleton.json`.

- Sockets: +Y é o eixo do item (lâmina, topo) e +Z a frente/fio. A origem do item é o ponto de encaixe.
- Unity: `SkeletonSocketBinder` acopla equipamentos, `JointConstraintEnforcer` limita as rotações e **VAT → Validate Character Skeletons** confere os FBXs importados.
- Os modelos atuais de `Art/Models/` ainda usam o rig anterior; os clipes chegam a eles por retargeting Humanoid. As katanas continuam como malhas do próprio modelo, presas ao quadril, fora dos sockets.

```sh
# FBXs, manifesto e renders (depois de alterar a especificação Python)
blender -b --factory-startup --python Tools/blender/generate_master_skeleton.py -- --renders previa
# Validação headless em poses extremas
blender -b --factory-startup --python-exit-code 1 --python Tools/blender/validate_skeleton.py
# Prévia HTML interativa
python3 Tools/blender/build_skeleton_preview.py previa/vat_skeleton_preview.html
```

### Animações padrão

14 clipes no lugar (sem root motion), 30 fps, em `Art/Animations/Humanoid/VAT_HumanoidMasterRig@<Clipe>.fbx`: idle (calmo, respiração, guarda), andar, correr, corrida ninja, arrancada, pulo, jab, cruzado, gancho, palma dupla, chute giratório e selos de mão. São originais, inspirados no estilo de Demon Slayer, Genshin Impact e Naruto Storm. A fonte é `Tools/blender/vat_animations.py`; `Editor/VatAnimationImporter.cs` configura nome e loop na importação.

```sh
# Auditoria de todos os clipes em todos os presets
python3 Tools/blender/vat_animations.py
# FBXs e quadros de prévia; depois WebP animado e folhas de contato
blender -b --factory-startup --python Tools/blender/bake_animations.py -- --renders previa/quadros
python3 Tools/blender/assemble_previews.py previa/quadros previa/animacoes
```

## Pipeline gratuito

Execute os exemplos abaixo a partir da raiz. Para converter modelos ou migrar o elenco, mantenha o clone de `vatBattles` ao lado deste repositório ou ajuste os caminhos. Os arquivos em `AssetDownloads/` ficam fora da importação do Unity e do Git.

### Modelos: GLB → FBX

```sh
npm ci --prefix Tools/blender
blender --background --factory-startup --python-exit-code 1 \
  --python Tools/blender/convert_glb_to_fbx.py -- \
  ../vatBattles/fighters/shinkai/model.glb AssetDownloads/models/shinkai.fbx
```

Use **Blender 3.0.1 ou compatível**. O **Node.js 22+** é necessário somente para GLBs compactados como os de `vatBattles`: a etapa converte meshopt, atributos quantizados e WebP antes de importar. No Ubuntu 22.04, o Blender instalado via APT também precisa do pacote `python3-numpy` para importar glTF. O conversor aplica rotação e escala em malhas estáticas e preserva os transforms de hierarquias animadas. Confira escala, normais, skin e clipes no Unity antes de aprovar o FBX em `Assets/_Project/Art/Models/`.

### Texturas CC0

```sh
python3 Tools/assets/fetch_cc0_assets.py ambientcg Ground037 --list
python3 Tools/assets/fetch_cc0_assets.py ambientcg Ground037 --resolution 1K
python3 Tools/assets/fetch_cc0_assets.py polyhaven aerial_rocks_02 --resolution 1K
```

O script registra origem e licença em `source.json`. No Unity, importe só as texturas aprovadas: marque normais como **Normal map**, deixe mapas de dados sem sRGB e inverta o canal verde se usar normais DirectX.

### Áudio: SFX e BGM

Com **FFmpeg** no PATH, substitua os dois diretórios de origem abaixo pelos seus. A saída é normalizada para 48 kHz: WAV mono para efeitos e OGG estéreo para música.

```sh
bash Tools/audio/convert_audio.sh sfx "CAMINHO_DOS_EFEITOS" Assets/_Project/Audio/SFX
bash Tools/audio/convert_audio.sh bgm "CAMINHO_DAS_MUSICAS" Assets/_Project/Audio/BGM
```

### Dados da versão web

```sh
python3 Tools/migrate_vatbattles_data.py
```

Por padrão, lê `../vatBattles/fighters/roster.json` e gera `Assets/_Project/Data/Seed/roster_seed.json`. Use `--source` se o clone estiver em outro caminho, ou `--output` para conferir a saída sem substituir o seed.

### Ferramentas e acervos recomendados

| Ferramenta | Uso no projeto |
|---|---|
| [VRoid Studio](https://vroid.com/en/studio) | Criar bases humanoides de anime. Confira os termos de trajes e outros materiais de terceiros antes de usar. |
| [Mixamo](https://www.mixamo.com/) | Criar rigs e testar animações humanoides. Use os recursos dentro do jogo, não como pacotes de animação redistribuídos. |
| [Cascadeur Free](https://cascadeur.com/plans) | Estudar e ajustar poses de ação. Confira os limites de exportação e de uso comercial do plano gratuito antes de adotar no pipeline. |
| [ambientCG](https://ambientcg.com/) e [Poly Haven](https://polyhaven.com/) | Obter materiais PBR e outros recursos CC0; mantenha o registro de origem. |
| [Freesound](https://freesound.org/) | Buscar efeitos e ambiências. A licença varia por arquivo: prefira CC0 ou guarde a atribuição exigida; evite licenças não comerciais se o jogo puder ser vendido. |
| [Sonniss GDC Game Audio Bundles](https://sonniss.com/gameaudiogdc) | Buscar efeitos e ambiências com a licença do pacote. Confira os termos e não redistribua os arquivos brutos isoladamente. |

Antes de importar material de terceiros, guarde o link, o autor e a licença aplicável. Um download gratuito não implica permissão de redistribuição.
