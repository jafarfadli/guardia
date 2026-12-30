"""Render the day: one frame per phase, plus frames.json for the web layer.

usage: blender -b --factory-startup --python blender/render.py -- [--scale 1.0] [--only 1.53,0.0]
       [--overcast 1.0,1.4 | --overcast all] [--no-overcast] [--region x0,y0,x1,y1]

Without --only, every phase is rendered, clear and overcast. With --only, only those clear
phases (none: no clear ones), plus the overcast ones named by --overcast.
--region (0..1 of the frame, origin top-left) renders only that part and pastes it into the
frames already there: for a change to one corner of the room, in a fraction of the time. Its
edges must lie where nothing changed (compare one full test render against the old frame).
"""
import json
import math
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
from bpy_extras.object_utils import world_to_camera_view  # noqa: E402
from mathutils import Vector  # noqa: E402

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build.py')).read().split("if __name__ == '__main__':")[0])
from kamar import core, lights, props  # noqa: E402

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
def arg(name, default=None):
    return argv[argv.index('--' + name) + 1] if '--' + name in argv else default

# night → dawn → morning → midday, then the afternoon beam in fine steps, then dusk
PHASES = [0.0, 0.14, 0.24, 0.32, 0.42, 0.52, 0.62, 0.74, 0.86, 1.0]
PHASES += [round(1.02 + 0.03 * i, 3) for i in range(29)]
PHASES += [1.89, 1.94, 1.98]
# the same day under cloud, for when the weather says so (no beam, so these crossfade)
OVERCAST = [0.55, 1.0, 1.2, 1.4, 1.6, 1.78]

OUT = os.path.join(core.ROOT, 'wallpaper', 'frames')


def screen(p):
    s = bpy.context.scene
    co = world_to_camera_view(s, s.camera, Vector(p))
    return [round(co.x, 5), round(1 - co.y, 5)]  # origin top-left, 0..1


def beam_points(S):
    """The window's corners and where the sun through them lands (floor, back wall, right wall)."""
    W = core.WIN
    D = -Vector(S)
    pts = []
    for y in (W['y0'], W['y1']):
        for z in (W['z0'], W['z1']):
            p = Vector((W['glass_x'], y, z))
            pts.append(screen(p))
            best = None
            for n, k in (((0, 0, 1), 0.0), ((0, -1, 0), -core.ROOM_D), ((-1, 0, 0), -core.ROOM_W)):
                n = Vector(n)
                den = n.dot(D)
                if abs(den) < 1e-6:
                    continue
                t = (k - n.dot(p)) / den
                if t > 0 and (best is None or t < best):
                    best = t
            if best:
                pts.append(screen(p + D * best))
    return pts


REGION = [float(v) for v in arg('region').split(',')] if arg('region') else None

def render_frame(ph, weather, name):
    lk = lights.apply(ph, CAL, weather)
    png = os.path.join(OUT, name + '.png')
    bpy.context.scene.render.filepath = png
    bpy.ops.render.render(write_still=True)
    webp = os.path.join(OUT, name + '.webp')
    if REGION:
        # the part rendered again, pasted over the frame already there (ImageMagick)
        r = bpy.context.scene.render
        W, H = r.resolution_x * r.resolution_percentage // 100, r.resolution_y * r.resolution_percentage // 100
        x, y = round(REGION[0] * W), round(REGION[1] * H)
        w, h = round(REGION[2] * W) - x, round(REGION[3] * H) - y
        subprocess.run(['magick', webp, '(', png, '-crop', f'{w}x{h}+{x}+{y}', '+repage', ')', '-geometry', f'+{x}+{y}', '-composite', png], check=True)
    # sharp_yuv keeps the ink lines crisp where they cross coloured paint
    subprocess.run(['cwebp', '-quiet', '-q', '90', '-m', '6', '-sharp_yuv', png, '-o', webp], check=True)
    os.remove(png)
    print('FRAME', name, lk['name'], round(lk['sunI'], 2), flush=True)
    return {'phase': ph, 'file': name + '.webp', 'name': lk['name'], 'sunI': round(lk['sunI'], 3),
            'lamp': round(lk['lamp'], 3), 'beam': beam_points(lk['S']) if lk['sunI'] > 0.01 else []}


def main():
    scale = float(arg('scale', '1.0'))
    only = [] if arg('only') == 'none' else [float(x) for x in arg('only').split(',')] if arg('only') else PHASES
    ov = arg('overcast')
    if '--no-overcast' in argv:
        cloudy = []
    elif ov == 'all' or (ov is None and not arg('only')):
        cloudy = OVERCAST
    else:
        cloudy = [float(x) for x in ov.split(',')] if ov else []
    build(scale)
    if REGION:
        r = bpy.context.scene.render
        r.use_border, r.use_crop_to_border = True, False
        # rendered a little wider than what is pasted: the edge of a border render comes out
        # slightly different (a seam, ink lines cut short)
        m = 0.03
        r.border_min_x, r.border_max_x = max(0, REGION[0] - m), min(1, REGION[2] + m)
        r.border_min_y, r.border_max_y = max(0, 1 - REGION[3] - m), min(1, 1 - REGION[1] + m)  # Blender counts from the bottom
    os.makedirs(OUT, exist_ok=True)
    meta_path = os.path.join(OUT, 'frames.json')
    keep = os.path.exists(meta_path) and (arg('only') or ov or '--no-overcast' in argv)
    old = json.load(open(meta_path)) if os.path.exists(meta_path) else {}
    meta = old if keep else {'frames': [], 'overcast': [], 'masks': old.get('masks', {})}
    meta['overlays'] = {k: [screen(p) for p in quad] for k, quad in props.OVERLAYS.items()}
    meta['aspect'] = 2880 / 1800
    done = {f['phase']: f for f in meta['frames']}
    for ph in only:
        done[ph] = render_frame(ph, None, f'f{int(round(ph * 1000)):04d}')
        meta['frames'] = sorted(done.values(), key=lambda f: f['phase'])
        json.dump(meta, open(meta_path, 'w'), indent=1)
    grey = {f['phase']: f for f in meta.get('overcast', [])}
    for ph in cloudy:
        grey[ph] = render_frame(ph, 'overcast', f'o{int(round(ph * 1000)):04d}')
        meta['overcast'] = sorted(grey.values(), key=lambda f: f['phase'])
        json.dump(meta, open(meta_path, 'w'), indent=1)
    if '--save' in argv:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(core.ROOT, 'blender', 'kamar.blend'))


main()
