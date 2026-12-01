# FX

工程总路径规则：`Doc/asset-paths.md`。

Original paths from `assets/patchableassets/fx/`.

- `0_resource/` shared textures, materials, meshes, animations
- `1_effect/environment/` scene FX, grouped by original subfolder (`actionprop`, `actor`, `area_border`, `battlefield`, `dungeon`, `housing`, `prop`, `skysphere`, `town`)
- `1_effect/character/0_common/` shared hit / buff
- `1_effect/character/class/` player-class skill prefabs, original numbering:
  - `1_warrior/` `greatsword`, `knight`, `swordmaster`
  - `2_rogue/` `dualblades`, `fighter`
  - `3_archer/` `arbalist`, `longbow`
  - `4_mage/` `mage_fire`, `mage_ice`, `mage_lightning`
  - `5_healer/` `darkshaman`, `monk`, `priest`
  - `6_bard/` `battlemusician`, `dancer`
- `_import_pack/` extract output
  - `catalog.json` from `appdata/_re_work/extract_fx_environment.py`
  - `catalog_class.json` from `appdata/_re_work/extract_fx_class.py`

`catalog_class.json` covers all 6 classes / 15 talents plus `0_common` hit/buff; import writes into the matching original path.

Preview scenes in `Scene/`: `FX_TestEnvironment`, `FX_TestClassFire`, `FX_TestWater`.

Import menu:

- **MMN / FX / 1. Import Environment FX**
- **MMN / FX / 2. Import Class FX / 0 Common … 6 Bard** (one batch per class; `All (slow)` imports everything)
- **MMN / FX / 2d. Build Class Preview Scene / 0 Common … 6 Bard**: one grid scene per folder of imported prefabs (class root → `_root`, each talent, `0_common` hit / buff), LOD variants skipped, written to `Scene/FX_Preview/<class>/<folder>.unity`. `FXAutoReplay` on the scene root replays the FX every 3 s in Play mode.
