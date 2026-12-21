# Style library index

31 art-style families for `/art-direction-kickoff` to shortlist from. A game picks one base family and may add a finish (e.g. 27 Tilt-shift or 31 Cozy pastel are treatments/moods that sit on top of a base).
Reference games are for ideas only; never copy their assets, names or logos.

| # | Family | Look | Key params (Godot Mobile) | Refs (ideas only) |
|---|---|---|---|---|
| 01 | Flat-shaded low-poly | one flat colour per face, soft light | props 100-1.5k tris, 256-512 palette tex, no outline, depth fog | Sneaky Sasquatch |
| 02 | Voxel / blocky | everything from cubes | merged voxels, vertex colour, baked AO, MultiMesh, props <1k | Crossy Road |
| 03 | Chunky toy / vinyl | boxy-round, oversized props, simple colours + gradients | big bevels, roughness 0.6-0.9, rim not outline, heroes 3-8k, 512 tex | Clash Royale, Brawl Stars |
| 04 | Cel-shaded toon | 2-3 flat light bands + outlines | diffuse Toon, inverted-hull next_pass, chars 5-15k | Genshin, Hi-Fi Rush |
| 05 | Nintendo-polish bright | saturated, caricatured places, beautiful light | LightmapGI + ReflectionProbe + glow, AgX | Mario Kart Tour, Captain Toad |
| 06 | Geometric minimal / iso | pure shapes, strict palette, empty space | ortho camera, unshaded per-face colour, <30k tris | Monument Valley |
| 07 | Miniature toybox / diorama | levels as toys on a base, overhead camera | LightmapGI contact shadows, level <60k, show base edge | Hitman GO, Captain Toad |
| 08 | Isometric diorama room | cut-away room, fixed 3/4 view | ortho/long lens, LightmapGI, bulb glow, room <50k | Tiny Room Stories |
| 09 | Stylized PBR | cartoon shapes, physically based light | full PBR, packed ORM 1k, bake AO, chars 8-20k | Fortnite, Stumble Guys |
| 10 | Hand-painted texture | lighting and wear painted into albedo | unshaded/soft lit, 512-1k diffuse only | WoW, Torchlight |
| 11 | Painterly 3D (film look) | soft gradients, painted skies, atmosphere | toon ramp, gradient sky shader, fog cards, glow | Sky, Ni no Kuni |
| 12 | Claymation | lumpy sculpted forms, stop-motion timing | wrap/matcap shading, fingerprint normal, 12 fps stepped | The Neverhood |
| 13 | Felt / yarn | stitched fabric, soft and tactile | fabric albedo+normal, fresnel fuzz, stitch seams | Kirby's Epic Yarn, Unravel |
| 14 | Papercraft | folded/cut paper, visible edges | thin-edged planes, paper grain, two-sided, <500 tris/prop | Tearaway, Paper Mario |
| 15 | Candy / glass / ceramic | glossy, juicy highlights (great for rewards) | 256 matcap shader or low roughness + probe, fresnel rim | Royal Match |
| 16 | Pixel art | strict low-res grid, limited palette | Nearest filter, integer scaling, pixel snap, TileMapLayer | Stardew Valley, Celeste |
| 17 | Vector flat 2D | clean shapes, flat fills | Polygon2D/Line2D, SVG, 2D MSAA | Mini Metro |
| 18 | Cutout / puppet 2D | painted parts on layered planes | Skeleton2D, Parallax2D, CanvasModulate | Old Man's Journey |
| 19 | Rubber-hose 1930s | bendy limbs, ink lines, film grain | 24 fps sprites, grain/vignette shader | Cuphead |
| 20 | Silhouette | black foreground vs glowing fog | black unshaded + fog/DOF + glow | Limbo, Badland |
| 21 | Gradient / atmospheric | flat layers under big gradients, weather | Parallax2D + gradient shader, dithering | Alto's Odyssey |
| 22 | Dark gothic ink | heavy blacks, woodcut lines, muted | 2D sprites, torch lights, vignette | Darkest Dungeon |
| 23 | HD-2D | pixel sprites in a lit 3D diorama | Sprite3D Nearest, near/far DOF, glow | Octopath Traveler |
| 24 | Ligne claire 3D | flat-lit 3D, clean stable outlines, fog | unshaded + inverted hull, depth fog, <100k | Sable |
| 25 | Ink & watercolour | brush ink on paper | noisy-width hull + paper overlay, posterized light | Okami, GRIS |
| 26 | Painterly NPR | every frame a painting | painted albedo, light-independent shading, 2D FX | Arcane |
| 27 | Tilt-shift (treatment) | blur makes scenes look tiny | CameraAttributes DOF near/far, saturation boost | Islanders |
| 28 | Retro low-fi 3D | PS1 crunch, low-res render | SubViewport 320-480 px, vertex snap, 64-256 tex | Crow Country |
| 29 | Neon / synthwave | dark bg, glowing lines, pink-cyan | glow threshold ~1.0, emissive 2-6, dark bg | Sayonara Wild Hearts |
| 30 | Comic / halftone | toon + print dots, speed lines | halftone in light() or screen shader, thick outlines | Hi-Fi Rush |
| 31 | Cozy pastel (palette/mood) | soft pastels, warm light, gentle motion | AgX, soft glow, warm ambient, coloured outlines | Unpacking, A Little to the Left |

Full per-family bible starters (31 files) exist from Game Art Direction 101 and will be added later as `NN-slug.md`; until then, expand the chosen family from this row.
