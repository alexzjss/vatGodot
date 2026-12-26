# Arsenal da campanha

Da raiz do projeto, com Blender 4.2 LTS e Python 3 com NumPy e Pillow:

```sh
blender -b --python-exit-code 1 --python Tools/WeaponForge/forge.py -- --scene-dir "$HOME/weapon_refs/arsenal-scenes"
blender -b --python-exit-code 1 --python Tools/WeaponForge/verify.py
blender -b --python-exit-code 1 --python Tools/WeaponForge/render.py -- "$HOME/weapon_refs/arsenal-scenes" "$HOME/weapon_refs/arsenal-renders"
python3 Tools/WeaponForge/sheets.py "$HOME/weapon_refs/arsenal-renders" "$HOME/weapon_refs" "$HOME/weapon_refs/arsenal-png"
```

Passe `--only ShinkaiKatana` para regenerar uma peça e sua bainha, ou `--skip-paint` para reusar os mapas existentes. O render usa Cycles com CUDA por padrão; use `--cpu` para renderizar sem CUDA. As artes 2D fornecidas ficam fora do repositório.

O FBX está em escala métrica, com a origem no centro da empunhadura (na boca para a bainha), eixo longitudinal **+Z** e fio **+Y**. A verificação lê os vértices e a unidade diretamente do FBX. Para montar no Esqueleto Mestre, use `Socket_Weapon_R` ou `Socket_Weapon_L`, e `Socket_Sheath_Hip_L` ou `Socket_Sheath_Back` para a bainha. Não reaplique os offsets de empunhadura dos FBXs antigos.

Cada arma tem um atlas PBR de 2048×2048. O mapa MetallicRoughness guarda metalicidade em R, rugosidade em G e suavidade em A (URP). Os materiais URP são remapeados no importador do FBX. As bainhas compartilham o atlas da respectiva arma. A serpente verde não está na malha; é um efeito de jogo separado.
