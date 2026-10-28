# Texture credits

Terrain and creature textures are generated in code at load time (`src/game/surfacegen.ts`,
`src/game/proctex.ts`); there are no image files for them.

The prop textures below are still from [Poly Haven](https://polyhaven.com) under **CC0** (public domain), until they
are replaced the same way.

Props (`props/`, downscaled to 512): rock_boulder_dry, bark_brown_02, metal_plate, factory_wall, rusty_metal_02,
fabric_leather_02, painted_metal_shutter, weathered_brown_planks, roof_planks, metal_plate_02.

Each set is `<slug>_diff.jpg` (albedo), `<slug>_nor.jpg` (OpenGL normal) and `<slug>_arm.jpg`
(R ambient occlusion, G roughness, B metalness), from https://polyhaven.com/a/<slug>.
