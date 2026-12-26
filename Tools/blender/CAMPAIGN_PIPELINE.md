# Pipeline dos personagens da campanha

## Organização

- Use os IDs dos seeds para o cadastro no Unity. Guarde os modelos em `Assets/_Project/Art/Models/Campaign/Humanoids/<id>.fbx` e `Assets/_Project/Art/Models/Campaign/Creatures/<id>.fbx`, cada um com seu `.meta`. A montaria de John tem FBX e rig próprios em `Creatures`.
- Guarde texturas 2048 × 2048 por ID em `Assets/_Project/Art/Textures/Characters/Campaign/<id>/`. Importe o Face SDF de humanos como dados lineares (sem sRGB); em material facial, vincule `_FaceSDF` e ative `_UseFaceSDF` em `VAT/AnimeCelLit`. O efeito é desligado nos materiais existentes.
- Guarde fontes editáveis, reconstruções intermediárias e renders na área de trabalho persistente fora de `Assets`. As referências são entradas de produção, não texturas do jogo. Registre a origem e a licença da geometria incorporada.

## Reconstruir e preparar

Use Blender 4.2 LTS, ImageMagick com DejaVu Sans, Pillow, NumPy e SciPy. Para inferência, use o checkout público do [TripoSR](https://github.com/VAST-AI-Research/TripoSR) em `~/.cache/TripoSR`, [pesos oficiais](https://huggingface.co/stabilityai/TripoSR) em `~/.cache/vat-triposr-weights` e o cache U²-Net em `~/.cache/vat-rembg-models`. O script usa PyTorch CUDA para inferência e scikit-image para extrair a malha em CPU, sem a extensão torchmcubes. Com NumPy 2, use trimesh 4.6.13 em vez da versão 4.0.5 indicada pelo TripoSR, que falha ao exportar o GLB.

Use uma base anatômica contínua [VRoid CC0, da pixiv](https://opengameart.org/content/vroid-studio-cc0-models) para os humanos, e volumes e topologia apropriados à anatomia para cada criatura. Mantenha `Base_Male.vrm` e `Base_Female.vrm` em `~/.cache/anime_base` e exponha cada arquivo também com a extensão `.glb` para o importador glTF. Reconstruções de uma imagem são guias de volume, não malhas prontas para animar.

```sh
python Tools/blender/run_triposr_trio.py --device cuda:0 --image caminho/referencia.png --output caminho/reconstrucoes
```

O contrato humanoide está em `Tools/blender/vat_skeleton_spec.py` e `Assets/_Project/Data/Seed/master_skeleton.json`. Use o `VAT_HumanoidMasterRig.fbx` ou o preset `VAT_Rig_NPC_Standard.fbx` de `Assets/_Project/Art/Rigging/` como referência de hierarquia, pose de repouso e sockets. Não aplique o Avatar Humanoid a criaturas.

`build_trio_hybrid.py`, `trio_master_binding.py`, `trio_anatomy.py`, `trio_hair.py` e `generate_trio_textures_2k.py` são a implementação de referência: as receitas, os cortes e os presets nomeados do trio não atendem diretamente a novos personagens. Adapte o encaixe e as texturas à anatomia e à arte de cada ID. A saída precisa preservar pesos e materiais distintos para rosto, olhos, cabelo e traje.

O Batch 3 usa `build_campaign_creatures.py` com Pillow instalado no Python do Blender. Passe os GLBs produzidos pelo TripoSR em `--volumes` e o diretório externo de fontes em `--blends`; use `--character <id>` para reconstruir um só modelo. O gerador usa medidas de volume quando a arte isola a criatura e não copia a malha reconstruída. O esqueleto genérico da montaria inclui `Socket_Rider` para encaixe posterior do cavaleiro. O palco gerado pelo menu VAT registra os modelos por ID e aplica os materiais da campanha; não muda o roteiro.

## Verificação

```sh
blender -b --factory-startup --python-exit-code 1 --python Tools/blender/validate_skeleton.py -- \
  Assets/_Project/Art/Rigging/VAT_HumanoidMasterRig.fbx \
  Assets/_Project/Art/Rigging/Presets/VAT_Rig_NPC_Standard.fbx

blender -b --factory-startup --python-exit-code 1 --python Tools/blender/render_campaign_comparison.py -- \
  --blend caminho/personagem.blend --reference caminho/referencia.png --output caminho/comparativo.png

blender -b --factory-startup --python-exit-code 1 --python Tools/blender/validate_creature_fbx.py -- \
  Assets/_Project/Art/Models/Campaign/Creatures/*.fbx

dotnet test Tests/VAT.Core.Tests/VAT.Core.Tests.csproj
```

O comparativo usa a cena posada do Blender, uma câmera ortográfica e dois painéis de 1440 px por padrão. O modelo deve olhar para `-Y`; ajuste `--azimuth` conforme a arte (zero para frente). Compare silhueta, anatomia, materiais e detalhes, além do rig. O teste .NET cobre o Core e não substitui a validação de importação, deformação e materiais no Unity.
