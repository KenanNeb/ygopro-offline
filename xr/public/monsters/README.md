# 3D monsters

The models that stand on monster cards in VR and AR (`src/monsters.js` says which card type gets which).
None of them copies a monster shown on a card.

| File | Made by | Licence | Source |
|---|---|---|---|
| `knight.glb` | Kay Lousberg (KayKit) | CC0 1.0 | "Knight" in https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 |
| `barbarian.glb` | Kay Lousberg (KayKit) | CC0 1.0 | "Barbarian" in the same pack |
| `mage.glb` | Kay Lousberg (KayKit) | CC0 1.0 | "Mage" in the same pack |
| `skeleton.glb` | Kay Lousberg (KayKit) | CC0 1.0 | "Skeleton_Warrior", "Skeleton_Blade" and "Skeleton_Shield_Small_A" in https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0 |
| `dragon.glb` | made for this game | CC0 1.0 | `tools/monsters/dragon.py` |
| `robot.glb` | made for this game | CC0 1.0 | `tools/monsters/robot.py` |
| `fiend.glb` | made for this game | CC0 1.0 | `tools/monsters/fiend.py` |
| `fairy.glb` | made for this game | CC0 1.0 | `tools/monsters/fairy.py` |
| `beast.glb` | made for this game | CC0 1.0 | `tools/monsters/beast.py` |
| `bird.glb` | made for this game | CC0 1.0 | `tools/monsters/bird.py` |
| `cyber.glb` | made for this game | CC0 1.0 | `tools/monsters/cyber.py` |
| `toad.glb` | made for this game | CC0 1.0 | `tools/monsters/toad.py` |
| `beetle.glb` | made for this game | CC0 1.0 | `tools/monsters/beetle.py` |
| `golem.glb` | made for this game | CC0 1.0 | `tools/monsters/golem.py` |
| `plant.glb` | made for this game | CC0 1.0 | `tools/monsters/plant.py` |
| `lizard.glb` | made for this game | CC0 1.0 | `tools/monsters/lizard.py` |
| `psychic.glb` | made for this game | CC0 1.0 | `tools/monsters/psychic.py` |
| `flame.glb` | made for this game | CC0 1.0 | `tools/monsters/flame.py` |
| `dino.glb` | made for this game | CC0 1.0 | `tools/monsters/dino.py` |
| `fish.glb` | made for this game | CC0 1.0 | `tools/monsters/fish.py` |
| `thunder.glb` | made for this game | CC0 1.0 | `tools/monsters/thunder.py` |
| `serpent.glb` | made for this game | CC0 1.0 | `tools/monsters/serpent.py` |
| `phantom.glb` | made for this game | CC0 1.0 | `tools/monsters/phantom.py` |
| `titan.glb` | made for this game | CC0 1.0 | `tools/monsters/titan.py` |
| `gear.glb` | made for this game | CC0 1.0 | `tools/monsters/gear.py` |

`gear.glb` holds the weapons, armour and other things that equip cards give a monster (`src/gear.js`): one shared piece for
each kind, not a copy of a card's picture.

CC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/ (the licence is stated in each pack's `LICENSE.txt`).

The KayKit files were made smaller with `tools/monsters/kaykit.py`: one weapon set, six moves, one mesh, a smaller
colour picture. Our own models are built by code with Blender's Python module: `tools/monsters/body.py` and one file
for each monster.
