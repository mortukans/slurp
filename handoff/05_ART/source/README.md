# How the art was made

| Script | Makes | Needs |
|---|---|---|
| `kit3d.py` | Shared Blender helpers: light, materials, shapes, faces. Every sprite uses the same light, so they match | `pip install bpy` |
| `udo.py`, `props.py` | Plain renders of Udo, toppings, props, hats, icons into `raw/` | kit3d |
| `finish.py` | `raw/` to `../sprites/`: colour, trim, `sprites.json`, and the small pictures inside the prototype | Pillow. Run udo.py and props.py first |
| `store_art.py` | Logo letters, three icons, Udo with chopsticks, three flying noodles into `raw_store/` | kit3d, fonttools |
| `compose_logo.py` | Finished wordmark with edge and ribbon | Pillow, numpy, scipy |
| `export_code_art.py` | Rooms, tables, bowls, paintings, noodles, faces, buttons, drawn by the prototype's own code | Playwright and Chrome |
| `store/` | `capture.py` then `screenshots.py`: the six store pictures. `promo.py`, `icon.py`, `cut.py`: promo picture, icons, cut-outs | Playwright, Pillow |
| `shot.py`, `sheet.py` | Screenshots and contact sheets for checking | Playwright, Pillow |

Examples:
```
python3 udo.py idle happy            # two poses of Udo
python3 props.py egg frog            # two props
python3 store_art.py preview icon_hero   # small, quick. Without "preview": 1024 pixels
python3 compose_logo.py raw_store/logo.png ../fonts/dynapuff-700.ttf ../../07_APP_STORE/logo
python3 export_code_art.py ../../03_PLAYABLE_PROTOTYPE/index.html ..
```
A 1024 pixel render takes 3 to 10 minutes on a slow computer without a graphics card.

If you change a sprite: keep its name and size, save it in `../sprites/`, then replace the three sizes in `../Assets.xcassets/Sprites/<name>.imageset/`.
