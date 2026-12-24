# Astra art sources

Editable sources and generators for the files the game loads from `godot/art/astra/`.
The game never reads this folder. After regenerating a file, copy it to `godot/art/astra/` and let Godot reimport it.

| Generator | Makes | Run with |
|---|---|---|
| `tools/arms.py` | `arms.glb` (first-person arms) | Blender |
| `tools/forts.py` | `forts.glb` (12 wall modules) | Blender |
| `tools/blocks.py` | `blocks.png` (wall and door textures) | Python with numpy and Pillow |
| `tools/understrip.py` | `understrip.png` (tunnel textures) | Python with numpy and Pillow |
| `tools/terrain.py` | `yard_detail_16.png`, `yard_detail_24.png` | Python with numpy and Pillow |
| `tools/yard_timber.py` | `yard_timber_A*.glb` | Blender, `--lib` |
| `tools/yard_forest.py` | `yard_pine_A.glb`, `yard_snag_A.glb`, `yard_fern_clump_A.glb` | Blender, `--lib` |
| `tools/yard_ground.py` | `T_Soil_A_*.png`, `T_Yard_A_1K_MASK.png` | Blender, `--lib` |

- Made with Blender 5.2: `blender -b --factory-startup -P tools/<name>.py`. The first five write next to the script.
- The `yard_*` scripts take `-- --lib <folder>` and write to `source/`, `textures/`, `staging/` and `verification/`
  inside it. Pass this folder. `yard_ground.py` also reads the timber model from `staging/astra/B01`, which is not
  in the repository, so run `yard_timber.py` first.
- Test scripts, captures and older previews are not in the repository.
