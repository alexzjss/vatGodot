# Pipeline de personagens modulares

## 1. Referências e ambiente

- Guarde a ficha oficial em `Assets/_Project/Art/Concept/<nome>_sheet.png` e separe referências de cabeça em frente, ¾, perfil e costas. Trate os ângulos como referência de volume, não como mapas de textura.
- Use Blender 4.2 LTS, ImageMagick (com DejaVu Sans), Python com Pillow/NumPy/SciPy e um ambiente PyTorch para TripoSR. A base é **VRoid Studio Base_Male, da pixiv, CC0** ([fonte](https://opengameart.org/content/vroid-studio-cc0-models)). Guarde o VRM em `~/.cache/anime_base/Base_Male.vrm` e exponha o mesmo arquivo como `Base_Male.glb` para o importador glTF.
- Deixe o TripoSR, os pesos e o cache U²-Net em `~/.cache/{TripoSR,vat-triposr-weights,vat-rembg-models}`, respectivamente. Confirme `torch.cuda.is_available()` antes de escolher `cuda:0` na T4; use `--device cpu` se não houver GPU.
- Use os FBXs da branch `devin/unity-master-skeleton-rig` em `Assets/_Project/Art/Rigging/Presets/`. Enquanto essa branch não estiver integrada, extraia os três presets para o cache e use `--master-rigs` na montagem e na validação. A revisão de referência é `74909b7243e1e023110e47f094f54d70d35c6ca5`:

```sh
git fetch origin devin/unity-master-skeleton-rig
rigs="$HOME/.cache/vat-trio-blend/master-rigs"
mkdir -p "$rigs"
for hero in Shinkai Thomas Mikhail; do
    name="VAT_Rig_${hero}.fbx"
    git show "74909b7243e1e023110e47f094f54d70d35c6ca5:Assets/_Project/Art/Rigging/Presets/$name" > "$rigs/$name"
done
```

## 2. Receita e arte

Para um personagem novo, adicione a receita nas tabelas `HEROES` (altura, gola, punho, cotovelo e pele) de `build_trio_hybrid.py` e `CROPS` de `run_triposr_trio.py`. Defina os parâmetros de `refine_face`, os cortes e paletas de `generate_trio_textures_2k.py` e as mechas em `trio_hair.py`. Adapte as receitas às proporções da ficha e mantenha a cor de pele base do rosto e do corpo igual.

Use uma malha VRoid contínua para anatomia, o preset VAT Mestre para rig, mechas 3D sobrepostas em quads para cabelo e Face SDF (`FaceSDF.png`) mais normais ajustadas para o rosto neutro. Copie o método de acabamento de Genshin (linha fina, cor limpa, sombras dirigidas), não assets do jogo. Preserve os pesos coincidentes da costura cabeça–corpo; o traje não deve empurrar o pescoço para fora dela. Ajuste massa e relevo anatômico em `trio_anatomy.py`: a montagem escreve `Body.png` e `BodyNormal.png` em 2K e vincula os pesos ao preset, mantendo o bind mestre em T-pose e a apresentação no Blender em A-pose.

## 3. Gerar, montar e verificar

Execute na raiz do repositório. O exemplo recria só Shinkai sem alterar a espada existente. Use o Python do ambiente TripoSR para as duas primeiras etapas.

```sh
python Tools/blender/run_triposr_trio.py --device cuda:0 --resolution 256 --only Shinkai-body
python Tools/blender/generate_trio_textures_2k.py --character Shinkai
blender -b --python-exit-code 1 --python Tools/blender/build_trio_hybrid.py -- --character Shinkai --skip-weapons --master-rigs "$rigs"
blender -b --python-exit-code 1 --python Tools/blender/validate_character_fbx.py -- --character Shinkai --master-rigs "$rigs"
blender -b --python-exit-code 1 --python Tools/blender/render_character_qc.py -- --character Shinkai
dotnet test Tests/VAT.Core.Tests/VAT.Core.Tests.csproj
git diff --check
```

`--character` pode ser repetido ou omitido para processar o trio. Sem `--skip-weapons`, a montagem usa também os GLBs das lâminas de Shinkai e Mikhail. A montagem salva os blends em `~/.cache/vat-trio-blend/`; lá ficam os comparativos `qc-<Nome>-base-and-outfit.png`, com corpo inteiro e encaixe em ¾, com e sem traje.

O FBX principal sai sem Traje Original: o corpo anatômico completo tem apenas uma camada inferior neutra para apresentação. Cada FBX em `Models/Outfits` contém o traje, seu contorno e `<Nome>_OutfitSkin`, uma variante de mãos/pescoço recortada para a roupa não atravessar o corpo. A verificação compara todos os ossos e matrizes de repouso dos dois FBXs com o preset mestre, incluindo os 23 ossos Humanoid e os 4 sockets; `VAT_face` é exclusivo do rosto do modelo base e `VAT_iris` fica só nos olhos.

## 4. Importar e equipar no Unity

1. Mantenha o **FBX principal** como fonte do Avatar Humanoid. O bootstrap posa os braços em A para a apresentação inicial e resolve as texturas pelos slots VAT, incluindo `Body.png` e `BodyNormal.png` no `VAT_skin`. Não equipa o Traje Original por padrão.
2. Para equipar, instancie só os renderizadores de `Outfit_<Nome>_Original` sob o personagem e redirecione `bones` e `rootBone` para os transforms de mesmo nome na armature principal, mantendo a ordem de `bones` e os transforms/bindposes de repouso. O FBX do traje inclui o esqueleto de referência, não um segundo Avatar ativo. Use `Cloth.png` e `ClothNormal.png` do herói no material `VAT_coal` e compartilhe o `VAT_skin` gerado para o corpo.
3. Para o Traje Original, desligue `<Nome>_Body` enquanto `<Nome>_OutfitSkin` estiver visível. Ao desequipar, remova esses renderizadores e reative `<Nome>_Body`. Um traje futuro pode manter o corpo inteiro ou fornecer máscara própria; não use o recorte do Traje Original para roupas de outra cobertura.
4. Confira no Editor o Avatar, a costura em repouso e com pescoço/ombros animados, as cores e o clipping. A reimportação no Blender não substitui esse teste.
