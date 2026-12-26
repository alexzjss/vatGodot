# Vínculos Além do Tempo — Unity

Reconstrução do zero de *Vínculos Além do Tempo* em **Unity 6 LTS (6000.0.32f1)** com a **Universal Render Pipeline (URP)**. A proposta é um jogo de ação em 3D com visual de anime, combate em trio e uma campanha ligada pela exploração em mundo aberto. A vertical slice cobre os três prólogos e o primeiro confronto, **Ataque ao Bunker**. A versão web em `vatBattles` é referência de conteúdo e fonte para as ferramentas de migração, não uma dependência para jogar.

## Abrir e testar no Unity

1. Instale o editor **6000.0.32f1** pelo [Unity Hub](https://unity.com/download). No Hub, em **Projects → Add → Add project from disk**, selecione a raiz deste repositório (a pasta que contém `Assets`, `Packages` e `ProjectSettings`).
2. Abra o projeto e aguarde a importação. O pipeline padrão em **Project Settings → Graphics** é `Assets/_Project/URP.asset`, com o **Universal Renderer** em modo **Forward**.
3. Em **Edit → Project Settings → Player → Active Input Handling**, selecione **Input System Package (New)**. Reinicie o editor se solicitado. O UGUI 2.0 inclui TextMesh Pro; se for usá-lo, importe os recursos essenciais em **Window → TextMeshPro → Import TMP Essential Resources**.
4. Execute **VAT → Bootstrap Vertical Slice Scene**. O menu gera a cena em `Assets/_Project/Scenes/` a partir dos seeds e dos FBXs. Pressione **Play** para percorrer os prólogos A, B e C no palco 3D e enfrentar Ômega no bunker. O trio usa os FBXs próprios; Ômega, os NPCs e a cenografia ainda são provisórios.

| Ação | Teclado / mouse | Controle (nomes Xbox) |
|---|---|---|
| Avançar diálogo | Enter ou Espaço | A |
| Mover | WASD | Analógico esquerdo |
| Golpes leve / pesado | J ou clique esquerdo / K | X / Y |
| Guarda / aparo | Q | LB |
| Trocar de herói | Tab | RB |
| Selecionar / usar habilidade | C / E | → no direcional / B |
| Supremo / frasco / levantar | R / H / F | RT / ↑ no direcional / A |
| Desistir com o trio caído / tentar novamente após derrota | Enter / Enter | Select / A |

O aparo perfeito exige iniciar a guarda até 0,11 s antes do impacto. O supremo carrega acertando golpes. Tentar novamente reinicia a batalha sem repetir os prólogos.

Para ligar um Animator no mesmo objeto do `FighterController`, configure `CombatState` e `Strike` como inteiros, `Grounded` como booleano e `Action` como trigger. Use o evento de animação `Strike` no quadro do impacto; `EndRecovery` pode encerrar a recuperação no fim do clipe.

## Materiais

- `VAT/AnimeCelLit`: duas ou três faixas com limiares, suavidade e tintas de sombra ajustáveis. A cor usa a luz direcional principal e o ambiente das sondas. Use o contorno apenas em malhas fechadas com normais suavizadas; a espessura é em unidades do mundo.
- `VAT/Anime VFX Trail`: atribua a um Trail Renderer ou à malha de um golpe. UV.x percorre o traço, UV.y vai de uma borda à outra. Use **Additive** para energia ou **Alpha** para tinta; a textura modula cor e opacidade.

## Testes do Core

Instale o **SDK .NET 8** e execute na raiz. Os testes xUnit rodam sem o Editor Unity; validam as regras de combate, exploração, mapa e campanha, além da leitura do elenco de referência.

```sh
dotnet test Tests/VAT.Core.Tests/VAT.Core.Tests.csproj
```

## Catálogo de habilidades

O catálogo reúne 56 técnicas de Shinkai, Thomas, Mikhail e Kaiser. As quatro técnicas
compartilhadas têm um único ID cada. Os nomes de forma no catálogo identificam as
técnicas disponíveis naquela forma (não são comandos de transformação).

- **Cena:** o bootstrap vincula `SkillAnimationDirector` e `SkillVfxTimelineBridge`
  a cada herói do trio. `FighterController` usa energia ou a barra de supremo e
  aplica dano nos eventos de impacto. A regra de sincronização entre aliados
  não é implementada pela reprodução do clipe individual.
- **Reprodução:** o diretor amostra a Timeline ou o clipe Humanoid vinculado;
  sem vínculo, usa as poses do catálogo. O catálogo continua sendo a fonte de
  deslocamento, fases, cancelamento, hit-stop e eventos.
- **Efeitos:** adicione `SkillVfxTimelineBridge` e associe partículas, trilhas e a
  fonte/clipes de áudio às chaves de evento desejadas. Indique uma câmera de
  close dedicada, com prioridade de renderização sobre a câmera de jogo, e as
  luzes da arena a atenuar. Deixe a luz de recorte dos lutadores fora dessa
  lista. Use `SkipCinematic()` para pular somente o corte.
- **Editor:** `VAT → Skills → Generate Humanoid AnimationClips & Timelines`
  gera `Assets/_Project/Art/Animations/Skills/VAT_Skills.controller` e as
  timelines em `Assets/_Project/GeneratedSkills`. Prefere os FBXs Humanoid
  daquela pasta e gera um `.anim` procedural apenas quando um FBX não existe.
  Para outro ator, configure seu personagem no diretor e use
  `SkillAnimationAssetGenerator.BindDirector(director)` no Editor.
  O catálogo e o controller incluem Kaiser, que ainda não tem modelo nem
  participação jogável na vertical slice.

Referências de movimento: [o passo de Zenitsu](https://tamashiiweb.com/item/15285/?wovn=en),
[a esfera de Rasengan](https://naruto-official.com/en/news/01_1802),
[a descarga do Kamehameha](https://en.dragon-ball-official.com/news/01_140.html)
e [a perda de cor no Tsukuyomi](https://naruto-official.com/en/news/01_1287).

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
