# Animações Humanoid das habilidades

O gerador usa a exportação JSON do catálogo C# (56 entradas, com propriedades em
`camelCase` e enums em texto). Para reproduzir a partir da prévia HTML
sincronizada, extraia o bloco JSON embutido, sem copiar o JavaScript do player:

```sh
python3 -c 'from pathlib import Path; import re; print(re.search(r"""<script[^>]+type="application/json"[^>]*>(.*?)</script>""", Path("vat_skills_animations_preview.html").read_text(encoding="utf-8"), re.S).group(1))' > "$HOME/vat-skills-catalog.json"
```

Na raiz do projeto:

```sh
catalog="$HOME/vat-skills-catalog.json"
clips="Assets/_Project/Art/Animations/Skills"
blender -b --factory-startup --python-exit-code 1 \
  --python Tools/Blender/generate_skill_animations.py -- "$catalog" "$clips"
blender -b --factory-startup --python-exit-code 1 \
  --python Tools/Blender/validate_skill_fbxs.py -- "$catalog" "$clips"
xvfb-run -a blender -b --factory-startup --python-exit-code 1 \
  --python Tools/Blender/render_skill_previews.py -- \
  "$catalog" "$clips" Tools/Preview "$HOME/vat-skill-preview-frames"
```

A etapa de render usa o Workbench e o Python 3 do sistema com Pillow e a fonte
DejaVu Sans. A folha de contato e o WebP usam os FBXs reimportados, com volumes
de visualização sobre os ossos; não usam os modelos, materiais ou efeitos do jogo.
