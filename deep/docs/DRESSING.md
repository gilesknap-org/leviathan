# No bare places

Giles, 2026-12-24: "Some of the images I saw did look a little bit bare." This applies to every level and is checked before a level counts as done.

**The test.** Stand anywhere on a route at eye height and look in each of four directions. In every view there should be:
1. **Three depths:** something near enough to touch, something in the middle distance, something beyond.
2. **A reason:** one group of objects that says what happened here or who used it. Not scattered singles: a chair belongs to a table, a mug, a coat, a lamp, a half-finished job.
3. **A broken outline:** no wall, floor or ceiling running more than about 5 m without a change of form, material, height or light: pipes, cables, shelves, ledges, roots, props, drips, growths, stains, hanging things.
4. **Ground that belongs:** worn paths, puddles, rubble gathered at the edges, plants, grit, papers, tyre marks. Never one even gravel or crackle texture from wall to wall.
5. **Something moving or alive:** a swinging lamp, drips, steam, insects, cloth, threads, water light, dust in a beam.
6. **One thing worth walking up to.**

**How to get there cheaply.**
- **Shrink first.** Most bare rooms are too large. Bring the walls and ceiling in, add a pillar, a mezzanine, an alcove, a fallen slab; then dress.
- **Dress in clusters** of three sizes (large, medium, many small), dense at walls, corners and landmarks, thinner towards the walking line. Leave rest for the eye: dense is not even.
- **Build sets,** not props: write a function such as `tea_break(x, z, yaw)` or `survey_camp(...)` in your level with 8 to 15 pieces and small random differences, and reuse it.
- Use the whole library (docs/KIT.md; new cave, story, organic and rig pieces keep arriving through art_sync), scatter for small things, decals for stains and marks, and light to pick out groups.
- Ask the kit artist for a missing piece rather than leaving a gap.

**Limits.** Fights need clear floor, readable enemies and cover; routes must stay clear and obvious; the frame budget stands (many small things through scatter and multimesh, not single nodes). Emptiness on purpose is allowed once per level, where it means something, as at the lake before the Eye.
