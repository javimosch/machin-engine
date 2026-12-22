humanoid.skin: the rigged, animated humanoid of machin-carto-bauges (game/models/jumper.skin, MIT, javimosch): forma model -> ossature rig -> elan moves -> tools/glb2skin.py.
SKN1: 22 bones, 13,020 vertices (triangle soup, 4 joint weights), 12 clips at 30 fps: arch track dive turnl turnr glide brake back front wave walk sit.
The engine uses: `back` (get-up from lying; its last frame is the standing pose, played backwards it is the fall), `front` (same, face down), `walk` (loop), plus a
procedural arm override (aim). Team palettes recolour the model's seven material classes (suit, vest, boots, skin, helmet, visor, gear).
