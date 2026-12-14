"""
Render a Flatland environment with its compressed graph drawn onto the track.

Flatland's own renderer draws the map and the moving trains; on top of that,
every compressed stretch of track is recoloured, using Flatland's track
recolouring (the same mechanism it uses for prediction paths):
  - each compressed stretch (the inner cells of compressed edges) gets its own
    colour, neighbouring stretches different ones
  - cells of decision points, merge stops and diamond crossings get fixed colours
The compressed graph is computed from the map's cell/2 facts alone, so the
colouring is the same for every train list.

Usage (conda env with flatland-rl 4.3 and clingo):
    python scripts/render_dpg.py ENV.pkl setting-dpg.lp [options] [-- clingo args]
    python scripts/render_dpg.py ENV.pkl --static [options]

    --out FILE       output file (default: output/<env>-dpg.gif, or .png with --static)
    --static         only the coloured map, no trains and no solving
    --merge-kp 0|1   key points before merges (default 1, as in decision-point-graph.lp)
    --duration MS    time per frame in the gif (default 300)

The instance facts are read from ENV.lp next to ENV.pkl.
"""
import argparse
import os
import pickle
import sys
from collections import defaultdict

import clingo
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from flatland.envs.rail_env_action import RailEnvActions
from flatland.utils.rendertools import RenderTool

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRANSLATION = [os.path.join(REPO, "encodings", *p) for p in
               (("aux", "aux.lp"), ("translations", "pins.lp"), ("translations", "decision-point-graph.lp"))]

ACTIONS = {"move_forward": RailEnvActions.MOVE_FORWARD, "move_left": RailEnvActions.MOVE_LEFT,
           "move_right": RailEnvActions.MOVE_RIGHT, "wait": RailEnvActions.STOP_MOVING}

# fixed colours (RGB) and a palette for the stretches, chosen to stay apart from them
DECISION = (220, 30, 30)
MERGE_STOP = (255, 150, 0)
CROSSING = (150, 150, 150)
PALETTE = [(31, 119, 180), (44, 160, 44), (148, 103, 189), (23, 190, 207), (140, 86, 75),
           (227, 119, 194), (188, 189, 34), (0, 90, 60), (90, 60, 200), (0, 150, 120)]


def load_env(path):
    with open(path, "rb") as f:
        obj = pickle.load(f)
    if isinstance(obj, dict):  # official benchmarks are persisted env dicts
        from flatland.envs.persistence import RailEnvPersister
        env, _ = RailEnvPersister.load_new(path)
        return env
    return obj


def run_clingo(files, program, args, extra_args=()):
    """Ground and solve once; return the shown symbols of the first (last found) model."""
    ctl = clingo.Control(["--models=1", *extra_args, *args])
    for f in files:
        ctl.load(f)
    ctl.add("base", [], program)
    ctl.ground([("base", [])])
    model = []
    res = ctl.solve(on_model=lambda m: model.__setitem__(slice(None), m.symbols(shown=True)))
    if not res.satisfiable:
        sys.exit(f"clingo: no solution ({res})")
    return model


def cell_of(sym):
    return sym.arguments[0].number, sym.arguments[1].number


def compressed_graph(lp_path, merge_kp):
    """Cells by role, from the map's cell/2 facts only."""
    with open(lp_path) as f:
        cells = "".join(line for line in f if line.lstrip().startswith("cell("))
    show = """
        #show.
        #show dpcell(C)    : dp((C,_)).
        #show kpcell(C)    : kp((C,_)).
        #show npins(C,N)   : pin((C,_)), N = #count{ D : pin((C,D)) }.
        #show inner(Id,C,K): ecell(Id,C,K).
        #show endcell(Id,C): cedge(Id,(C,_),_,_).
        #show endcell(Id,C): cedge(Id,_,(C,_),_).
    """
    model = run_clingo(TRANSLATION, cells + show, [], ["-c", f"merge_kp={merge_kp}"])
    dp, kp, npins, inner, ends = set(), set(), {}, defaultdict(dict), defaultdict(set)
    for s in model:
        if s.name == "dpcell":
            dp.add(cell_of(s.arguments[0]))
        elif s.name == "kpcell":
            kp.add(cell_of(s.arguments[0]))
        elif s.name == "npins":
            npins[cell_of(s.arguments[0])] = s.arguments[1].number
        elif s.name == "inner":
            inner[str(s.arguments[0])][s.arguments[2].number] = cell_of(s.arguments[1])
        elif s.name == "endcell":
            ends[str(s.arguments[0])].add(cell_of(s.arguments[1]))
    # inner cells with more than two entry pins (and no key point) are diamond crossings
    crossings = {c for e in inner.values() for c in e.values() if npins.get(c, 0) > 2 and c not in kp}
    return dp, kp - dp, crossings, inner, ends


def colour_stretches(inner, ends, special):
    """Union consecutive inner cells into stretches; colour neighbouring stretches differently."""
    parent = {}

    def find(c):
        parent.setdefault(c, c)
        while parent[c] != c:
            parent[c] = parent[parent[c]]
            c = parent[c]
        return c

    for path in inner.values():
        cells = [path[k] for k in sorted(path) if path[k] not in special]
        for c in cells:
            find(c)
        for k in sorted(path):
            a, b = path.get(k), path.get(k + 1)
            if a and b and a not in special and b not in special:
                parent[find(a)] = find(b)

    # stretches touching the same key point / crossing cell are neighbours
    touching = defaultdict(set)
    for eid, path in inner.items():
        comps = {find(c) for c in path.values() if c not in special}
        for c in ends[eid] | {c for c in path.values() if c in special}:
            touching[c] |= comps
    neighbours = defaultdict(set)
    for comps in touching.values():
        for a in comps:
            neighbours[a] |= comps - {a}

    colour = {}
    comps = {find(c) for c in parent}
    for comp in sorted(comps, key=lambda x: -len(neighbours[x])):
        used = {colour[n] for n in neighbours[comp] if n in colour}
        colour[comp] = next((i for i in range(len(PALETTE)) if i not in used), len(colour) % len(PALETTE))
    return {c: PALETTE[colour[find(c)]] for c in parent}, len(comps)


class GraphPainter:
    """Draws recoloured track tiles on the renderer's prediction-path layer.

    Same recolouring as Flatland's set_predicion_path_at (rail grey 61,61,61 ->
    colour), but with the tiles cached, since render_env clears that layer and
    the graph has to be painted again for every frame.
    """

    def __init__(self, renderer, env, cell_colours):
        self.gl, self.cache = renderer.gl, {}
        self.cells = [(r, c, env.rail.grid[r, c], rgb) for (r, c), rgb in cell_colours.items()]

    @staticmethod
    def recolour(tile, rgb):
        """Rails (dark grey, incl. anti-aliased edges) in the colour, sleepers in a light tint of it."""
        a = np.array(tile.convert("RGBA"))
        rgb_px = a[:, :, :3].astype(int)
        opaque = a[:, :, 3] > 0
        rails = opaque & (rgb_px.max(axis=2) < 125) & (rgb_px.max(axis=2) - rgb_px.min(axis=2) < 30)
        sleepers = opaque & ~rails
        out = np.zeros_like(a)
        out[rails, :3] = rgb
        out[sleepers, :3] = [int(0.45 * v + 0.55 * 255) for v in rgb]
        out[rails | sleepers, 3] = 255
        return Image.fromarray(out)

    def paint(self):
        gl = self.gl
        for r, c, trans, rgb in self.cells:
            key = (trans, rgb)
            if key not in self.cache:
                self.cache[key] = self.recolour(gl.pil_rail_org[trans], rgb)
            gl.draw_image_row_col(self.cache[key], (r, c), layer=gl.PREDICTION_PATH_LAYER)


def add_legend(img, n_stretches, step=None):
    """Legend strip under the map, and the time step in the corner."""
    w, h = img.size
    size = max(12, w // 60)
    try:
        font = ImageFont.truetype("DejaVuSans.ttf", size)
    except OSError:
        font = ImageFont.load_default()
    out = Image.new("RGB", (w, h + 2 * size + 10), "white")
    out.paste(img.convert("RGB"), (0, 0))
    d = ImageDraw.Draw(out)
    x, y = 8, h + size // 2 + 4
    items = [(DECISION, "decision point"), (MERGE_STOP, "merge stop"), (CROSSING, "crossing"),
             (PALETTE[0], f"compressed stretches ({n_stretches}, one colour each)")]
    for rgb, label in items:
        d.rectangle([x, y, x + size, y + size], fill=rgb)
        d.text((x + size + 4, y - 2), label, fill="black", font=font)
        x += size + 12 + int(d.textlength(label, font=font))
    if step is not None:
        d.text((w - 6 * size, 4), f"t={step}", fill=(213, 0, 0), font=font, stroke_width=2, stroke_fill="black")
    return out


def main():
    argv = sys.argv[1:]
    clingo_args = argv[argv.index("--") + 1:] if "--" in argv else []
    argv = argv[:argv.index("--")] if "--" in argv else argv
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("env")
    p.add_argument("encodings", nargs="*")
    p.add_argument("--out")
    p.add_argument("--static", action="store_true")
    p.add_argument("--merge-kp", type=int, default=1, choices=(0, 1))
    p.add_argument("--duration", type=int, default=300)
    a = p.parse_args(argv)
    if not a.static and not a.encodings:
        p.error("give a setting (e.g. setting-dpg.lp) or --static")

    lp = a.env[:-4] + ".lp"
    name = os.path.splitext(os.path.basename(a.env))[0]
    out = a.out or os.path.join(REPO, "output", f"{name}-dpg.{'png' if a.static else 'gif'}")
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)

    dp, merge_stops, crossings, inner, ends = compressed_graph(lp, a.merge_kp)
    special = dp | merge_stops | crossings
    cell_colours, n_stretches = colour_stretches(inner, ends, special)
    cell_colours.update({c: CROSSING for c in crossings})
    cell_colours.update({c: MERGE_STOP for c in merge_stops})
    cell_colours.update({c: DECISION for c in dp})

    env = load_env(a.env)
    px = max(8, min(32, 1600 // max(env.width, env.height)))   # pixels per cell
    renderer = RenderTool(env, gl="PILSVG", show_debug=False,
                          screen_width=env.width * px, screen_height=env.height * px)
    painter = GraphPainter(renderer, env, cell_colours)

    def frame(step=None):
        renderer.render_env(show=False, show_observations=False, show_predictions=False)
        painter.paint()   # render_env clears the layer, so paint for every frame
        return add_legend(Image.fromarray(renderer.gl.get_image()), n_stretches, step)

    if a.static:
        frame().save(out)
        print(f"saved {out}")
        return

    model = run_clingo(a.encodings + [lp], "#show action/3.", clingo_args)
    actions = defaultdict(dict)
    for s in model:
        if s.name == "action":
            actions[s.arguments[2].number][s.arguments[0].arguments[0].number] = ACTIONS[s.arguments[1].name]
    frames = [frame(0)]
    for t in range(max(actions) + 1 if actions else 0):
        if env.dones["__all__"]:
            break
        env.step(actions.get(t, {}))
        frames.append(frame(t + 1))
    # one shared 256-colour palette for all frames (GIF limit), from the first frame. Fast octree
    # keeps the stretch colours; median cut (PIL's default for RGB) merges some of them into grey.
    palette = frames[0].quantize(colors=256, method=Image.Quantize.FASTOCTREE)
    gif = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    gif[0].save(out, save_all=True, append_images=gif[1:], duration=a.duration, loop=0, optimize=True)
    print(f"saved {out} ({len(frames)} frames)")


if __name__ == "__main__":
    main()
