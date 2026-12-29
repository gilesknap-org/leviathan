# LATER · Listening leaves and pearl shields

Build in deep with Blender 4.5, NumPy, Pillow and Godot 4.7.2. Use the original two GLBs as inputs. They contain the skeletons, animation samples, luminous textures, gland and throat geometry and original texture chart layout used by the scripts. The geometry references specific faces of that revision. Keep the authored creature JSON and the frozen rig measurements.

```sh
export CREATURE_CACHE="$HOME/.cache/lev-scratch/new_skin/C"
export XDG_DATA_HOME="$CREATURE_CACHE/data" OPENBLAS_NUM_THREADS=1
mkdir -p "$CREATURE_CACHE"
T=tools/creatures/listening
for kind in stalker warden; do
    git show "93f6239e:deep/game/models/creatures/$kind.glb" >"$CREATURE_CACHE/$kind.glb"
    tools/run.sh blender "$T/forge.py" "$kind"
    tools/run.sh python python3 "$T/inlay.py" "$kind"
    if [ "$kind" = warden ]; then tools/run.sh python python3 "$T/capiz.py"; fi
    tools/run.sh blender "$T/check.py" "$kind"
    rm "$CREATURE_CACHE/$kind.pkl"
done
tools/run.sh import
tools/run.sh test creature_rigs creature_looks creature_surface creature_wounds ground_pose listening_skin warden_aside
```

Set DRAFT=1 for half-size bakes. The lofts use metres with +Y forward before the conversion to glTF. The red fan follows the original four hinge weights interpolated across each of the four charts. It keeps the existing light texture. The extra shell and hands have no emitter. The pearl fan uses the original UV2 distance function. Both versions keep the same gland. Each look uses one of the two lower edges. The post-import script hides optional inserts for the bare grazing and camera scenes. In Blender hide the unselected parts by hand.

The checker compares all animation arrays and inverse binds, tests weights and new UV areas and samples eight poses of each clip. It finds nearest surfaces in both the bind and posed meshes, then casts in 26 directions against the original surface to separate potential silhouette changes from overlaps inside the body. This estimates visible offsets. The game tests check collision independently.

## Matched pictures and timing

Set OUT to a fresh private LATER directory. In a scratch checkout, import the original models under a separate path, removing their copied resource IDs first. On split machines, transfer the imported comparison resources and scenes from the importing checkout before rendering. The unlit pairs let the level settle for eight frames after a swap and update material detail with every quality change. The timing pass alternates two actors at 6 m between original, replacement, replacement and original after warmup. Both are resident in memory.

```sh
mkdir "$CREATURE_CACHE/listening_donor"
for kind in stalker warden; do
    git archive 93f6239e "game/models/creatures/$kind.glb*" "game/models/creatures/${kind}_*.jpg*" |
        tar -x -C "$CREATURE_CACHE/listening_donor" --strip-components=3
done
sed -i '/^uid=/d;s@res://models/creatures/@res://listening_donor/@g' "$CREATURE_CACHE/listening_donor/"*.import
ln -sT "$CREATURE_CACHE/listening_donor" game/listening_donor
tools/run.sh import
capture_listening_scene() {
    while pgrep -x StationNine.x86; do sleep 15; done
    SIZE=3840x2160 tools/run.sh render --disable-vsync --script "$PWD/$T/proof.gd" -- "$1" "$OUT/$2" "$3" "$4"
}
capture_listening_scene old t_orig all stalker
capture_listening_scene plain t_final all stalker
capture_listening_scene fifth t_fifth all stalker
capture_listening_scene old w_orig all warden
capture_listening_scene pearl w_final all warden
capture_listening_scene window w_window all warden
capture_listening_scene pearl edge_pearl edge warden
capture_listening_scene window edge_window edge warden
for scene in court garden; do
    capture_listening_scene old "old_$scene" "$scene" warden
    capture_listening_scene pearl "new_$scene" "$scene" warden
done
capture_listening_scene fifth t_quality contrast stalker
capture_listening_scene plain t_shade contrast stalker
capture_listening_scene fifth t_bench paired stalker
capture_listening_scene plain t_dust paired stalker
capture_listening_scene pearl w_bench paired warden
capture_listening_scene window w_edge paired warden
tools/run.sh python python3 "$T/sheets.py" "$OUT"
tools/run.sh python python3 "$T/six.py" "$OUT" stalker t_orig t_fifth t_final six_stalker.jpg
tools/run.sh python python3 "$T/six.py" "$OUT" warden w_orig w_final w_final six_warden.jpg
tools/run.sh python python3 "$T/interval.py" "$OUT" t_final t_fifth interval_final.jpg
tools/run.sh python python3 "$T/shade.py" "$OUT"
tools/run.sh python python3 "$T/close.py" "$OUT"
unlink game/listening_donor
```

Distances use the floor mark at the root, except the metre close-ups which allow for the protruding shell. The stair and choir cameras move around obstructions at 15 m. The proof script holds poses under the living shader in a loaded level. The player's spotlight settings match the gameplay lamp. The spot checks do not simulate a complete combat encounter.

The shield uses an emission chart just for the new plates. Its branching vessels share the donor's turquoise hue and linear root, edge and vessel light levels. Both the existing pulse pass and fixed rear light stay in place. Nacre is simulated by shallow stepped normals, shifts in reflected light across a partly polished glaze and local colour. The paired bands are in physical units on the filed lower plate. The extra six-metre sheet turns the two looks through the same four angles on the rib stair.

Window substitutes a StandardMaterial3D on warden_shell through the existing looks table. capiz.py uses the face rectangles in the finished GLB and the same Blender cache as the main bake. Rebuild it before discarding the warden cache. The normal and roughness maps and the two living and flow shaders are shared. A thinner scattering mask makes the edges pick up backlight without alpha sorting or a third draw pass. The recoloured shield light is checked against the original peak and luminance per texel before filtering. The face and gland stay on their own original material. Inspect the lamp pairs in six_window.jpg.
