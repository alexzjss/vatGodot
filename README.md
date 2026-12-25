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
| Supremo / frasco / levantar | R / H / F | RT / ↑ no direcional / A |
| Desistir com o trio caído / tentar novamente após derrota | Enter / Enter | Select / A |

O aparo perfeito exige iniciar a guarda até 0,11 s antes do impacto. O supremo carrega acertando golpes. Tentar novamente reinicia a batalha sem repetir os prólogos.

Para ligar um Animator no mesmo objeto do `FighterController`, configure `CombatState` e `Strike` como inteiros, `Grounded` como booleano e `Action` como trigger. Use o evento de animação `Strike` no quadro do impacto; `EndRecovery` pode encerrar a recuperação no fim do clipe.

## Materiais

- `VAT/AnimeCelLit`: três faixas procedurais ou **Use Three-Tone Ramp Texture** (sombra profunda, meio-tom, luz, da esquerda para a direita). No material do rosto, ative **Use Face SDF** com um mapa linear no canal vermelho e indique frente e direita no espaço local do modelo. O shader espelha a amostra dependendo do lado da luz. Para o contorno, use malhas fechadas: grave normais suavizadas no quarto canal de UV (`TEXCOORD3`, XYZ em espaço local) e ative **Weight Ink by Vertex Alpha** se o alfa dos vértices tiver pesos de contorno. Sem esse canal de UV, o shader usa as normais da malha. **Ink Fade** define distâncias inicial e final e a fração de espessura que resta ao longe.
- `VAT/Anime VFX Trail`: atribua a um Trail Renderer ou à malha de um golpe. UV.x percorre o traço, UV.y vai de uma borda à outra. Use **Additive** para energia ou **Alpha** para tinta; a textura modula cor e opacidade.
- `VAT/VFX/*`: raio ramificado, fogo com brasas, fitas de vento, água com espuma, veneno, fumaça iluminada, trilha pintada, aura e vinheta. Nenhum efeito lê ou distorce a cor da câmera. Apenas fumaça e faíscas leem a textura de profundidade para suavizar interseções; se o renderer de outra cena não fornece essa textura antes das transparências, ajuste **Soft Intersection** para zero. Para usar as cores de vértice de partículas, ative **Use Vertex Tint** no material do elemento.

### Configurar VFX de combate

O bootstrap da vertical slice configura automaticamente os efeitos básicos, a trilha da arma (ou do golpe), o hit-stop no impacto confirmado e a aura e vinheta do supremo. **Esc / B** abrevia a vinheta; o combate e o escurecimento não dependem de uma cena de câmera. Os modelos provisórios ainda usam a pose do protótipo, não clipes de ataque dedicados.

Em outra cena, adicione um `HitStopDriver` e um `VfxPoolManager` à arena e um `ArenaDimmerDriver` à câmera principal com material **VAT/VFX/Arena Dimmer**. Registre no pool os prefabs com material compatível; a chave padrão corresponde ao elemento (por exemplo, `Lightning`). UV.x segue o raio ou o fluxo de vento/água; UV.y sobe no fogo, na fumaça e na aura. Use superfícies cruzadas ou partículas para os elementos e uma malha fechada com normais para a casca de transformação.

Adicione `SkillVfxDirector` ao lutador e vincule o pool, os drivers e a origem do efeito. No `SlashTrailRenderer`, use o material **VAT/VFX/Slash Trail** com dois pontos no socket da lâmina empunhada ou no membro que golpeia. O elemento seleciona a cor da tinta; o núcleo branco, o fluxo da pincelada e a dissolução das bordas têm controles separados. Em **Create → VAT → Skill VFX Profile**, configure as sequências de ativação e impacto confirmado e atribua o perfil ao `SkillDataSO`. O diretor usa o início da ação e o evento de animação `Strike` como gatilhos; um erro de alcance não gera VFX de impacto.

## Testes do Core

Instale o **SDK .NET 8** e execute na raiz. Os testes xUnit rodam sem o Editor Unity; validam as regras de combate, exploração, mapa e campanha, além da leitura do elenco de referência.

```sh
dotnet test Tests/VAT.Core.Tests/VAT.Core.Tests.csproj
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
