# Vínculos Além do Tempo — Unity

Reconstrução do zero de *Vínculos Além do Tempo* em **Unity 6 LTS (6000.0.32f1)** com a **Universal Render Pipeline (URP)**. A proposta é um jogo de ação em 3D com visual de anime, combate em trio e uma campanha ligada pela exploração em mundo aberto. A vertical slice cobre os três prólogos e o primeiro confronto, **Ataque ao Bunker**. A versão web em `vatBattles` é referência de conteúdo e fonte para as ferramentas de migração, não uma dependência para jogar.

## Abrir e testar no Unity

1. Instale o editor **6000.0.32f1** pelo [Unity Hub](https://unity.com/download). No Hub, em **Projects → Add → Add project from disk**, selecione a raiz deste repositório (a pasta que contém `Assets`, `Packages` e `ProjectSettings`).
2. Abra o projeto e aguarde a importação. O pipeline padrão em **Project Settings → Graphics** é `Assets/_Project/URP.asset`, com o **Universal Renderer** em modo **Forward**.
3. Se o Unity perguntar se deve ativar os backends do novo sistema de entrada, clique em **Yes**. O Editor reinicia para ativar teclado, mouse e controle. Se já fechou o aviso, selecione **Input System Package (New)** em **Edit → Project Settings → Player → Active Input Handling**. O UGUI 2.0 inclui TextMesh Pro; se for usá-lo, importe os recursos essenciais em **Window → TextMeshPro → Import TMP Essential Resources**.
4. Execute **VAT → Bootstrap Vertical Slice Scene**. O menu gera a cena em `Assets/_Project/Scenes/` a partir dos seeds e dos FBXs. Pressione **Play** para percorrer os prólogos A, B e C no palco 3D e enfrentar Ômega no bunker. O trio e Ômega usam os modelos originais importados; os NPCs e a geometria da cenografia ainda são provisórios.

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

### Arena de testes

Abra **VAT → Abrir Arena de Testes (Sandbox)** e pressione **Play**. Na primeira vez, o menu gera e salva `Assets/_Project/Scenes/VAT_TrainingSandbox.unity`. Se você já gerou a cena em uma versão anterior, use **VAT → Regenerar Arena de Testes (Sandbox)** para atualizar os personagens e clipes. Ao dar Play, você já começa jogando, com o painel fechado: **WASD** move, **Espaço** pula, **Shift** dá dash, **J/clique esquerdo** ataca leve, **K/clique direito** ataca pesado, **Q/E** defende e **1–6** ativam as habilidades de Mikhail. Segure o **botão do meio** e arraste para orbitar; use a roda para aproximar.

**F1** ou **Tab** abre e fecha o painel. Escolha um herói do trio para testar clipes sem dano; os demais FBXs podem ser selecionados por nome para inspeção e controles básicos, sem aplicar as animações do trio a esqueletos não validados. Para examinar o modelo sem mover o lutador, escolha a câmera **Livre** e use **WASD**, **Q/E** e o botão do meio. Fechar o painel volta à órbita quando a câmera livre está ativa.

Na cena do prólogo gerada pelo bootstrap, **F1** abre uma versão do painel durante o combate, sem os controles exclusivos do dummy.

## Materiais

- `VAT/AnimeCelLit`: shader anime URP com sombra quente em duas ou três faixas, modo suave para o rosto, recorte de luz quente/frio, brilho de cabelo e contorno de nanquim. A espessura do contorno é em unidades do mundo com compensação limitada por distância. Nas faces com atlas, o recorte alfa fica ativo e o contorno fica desativado.
- `VAT/AnimeSky`: céu procedural de fim de tarde, com nuvens pintadas, halo solar e névoa no horizonte. O bootstrap e a arena de testes geram a iluminação com sol quente, preenchimento frio e sombras no chão. Regenere as cenas salvas para aplicar a iluminação nova.
- `Settings/VAT_AnimeVolumeProfile.asset`: perfil global com ACES, Bloom para acentos HDR, gradação de sombras frias e altas luzes quentes e vinheta discreta. Piso, rochas e cenografia usam URP Lit com mapas CC0 de cor, normal e oclusão e com brilho baixo.
- `VAT/Anime VFX Trail`: atribua a um Trail Renderer ou à malha de um golpe. UV.x percorre o traço, UV.y vai de uma borda à outra. Use **Additive** para energia ou **Alpha** para tinta; a textura modula cor e opacidade.

## Testes do Core

Instale o **SDK .NET 8** e execute na raiz. Os testes xUnit rodam sem o Editor Unity; validam as regras de combate, exploração, mapa e campanha, além da leitura do elenco de referência.

```sh
dotnet test Tests/VAT.Core.Tests/VAT.Core.Tests.csproj
```

A verificação estática do visual usa o SDK .NET 8, Python 3 e PyYAML: `python3 Tools/validate_anime_visual.py`. Para compilar as variantes do shader e conferir o resultado renderizado, abra a cena no Unity.

## Pipeline gratuito

Execute os exemplos abaixo a partir da raiz. Para converter modelos ou migrar o elenco, mantenha o clone de `vatBattles` ao lado deste repositório ou ajuste os caminhos. Os arquivos em `AssetDownloads/` ficam fora da importação do Unity e do Git.

### Modelos: GLB → FBX

```sh
npm ci --prefix Tools/blender
blender --background --factory-startup --python-exit-code 1 \
  --python Tools/blender/convert_glb_to_fbx.py -- \
  ../vatBattles/fighters/shinkai/model.glb AssetDownloads/models/shinkai.fbx
```

Use **Blender 3.0.1 ou compatível**. O **Node.js 22+** é necessário para GLBs compactados e para o modo `--web-model`: a etapa converte meshopt, atributos quantizados e WebP antes de importar. No Ubuntu 22.04, o Blender instalado via APT também precisa do pacote `python3-numpy` para importar glTF. O conversor aplica rotação e escala em malhas estáticas e preserva os transforms de hierarquias animadas. Confira escala, normais, skin e clipes no Unity antes de aprovar o FBX em `Assets/_Project/Art/Models/`.

### Modelos originais do jogo web

`Assets/_Project/Art/Models/ImportedFromWeb/<id>/model.fbx` contém as conversões dos 178 GLBs publicados em `vatBattles/fighters/<id>/model.glb`; os 25 trajes preservam os caminhos `<id>/gear/<traje>.fbx`. A origem é o commit `bd4cbd5666b755ca85132ad23fba4f75019a838f` de `vatBattles`. Não são modelos refeitos. Após instalar as dependências acima, reproduza a conversão com:

```sh
python3 Tools/blender/import_web_models.py ../vatBattles/fighters
```

As cores de vértice, UVs, atlas embutidos, pesos e formas faciais são dados dos modelos; os painéis de tecido mantêm a cor externa declarada no GLB. Na conversão, o Blender descarta triângulos sobrepostos com os mesmos índices e oito máscaras faciais que já eram um único ponto no original, sem superfície visível. O FBX não carrega o shader cel do navegador, os mapas externos de pregas, a simulação de tecido nem as animações feitas em código. Algumas variantes do jogo antigo reaproveitam outro modelo ou montam o corpo em JavaScript em vez de usar um GLB próprio; elas não ganham um FBX novo nesta conversão. Os trajes e os FBXs do elenco ficam disponíveis para integração sem substituir os assets já ligados às cenas.

O importador Unity aplica `VAT/AnimeCelLit` aos materiais internos dos FBXs dessa pasta e habilita as cores de vértice nas malhas pintadas. Os FBXs de Mikhail, Shinkai, Thomas e Ômega também guardam em UV1 os IDs originais de superfície (cabelo, pele, metal, olhos, emissivos e tecido/couro), porque o FBX agrupa essas regiões em uma mesma malha. Essa UV não altera o atlas facial nem a geometria. O atlas usa recorte alfa e os tecidos sem pintura de vértice usam a cor do material, sem multiplicação.

Reexecute **VAT → Bootstrap Vertical Slice Scene** para gerar os kits do trio. O bootstrap usa `Art/Animations/MikhailMotion.txt` para as animações básicas dos três heróis e as técnicas de Mikhail, e configura as poses procedurais das técnicas de Shinkai e Thomas. Os três pulam com **Espaço**, dão dash com **Shift** e correm com **Ctrl**.

| Herói | Habilidades, na ordem das teclas numéricas | Supremo — R / RT |
|---|---|---|
| Mikhail | 1 Passo do Cão-de-Caça; 2 Lâmina de Vento; 3 Canhão de Aura; 4 Tornado Cinético; 5 Forma Prateada | Wakaze |
| Shinkai | 1 Lâmina de Indra; 2 Raijin; 3 Passo Trovejante; 4 Absorver Carga / Descarga | Mil Trovões |
| Thomas | 1 Chute Doentio; 2 Esquiva Doentia; 3 Inconsciência; 4 Suplex; 5 Shukoudan | Soco Doentio |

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
