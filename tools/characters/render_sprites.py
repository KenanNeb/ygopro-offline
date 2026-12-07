"""Render one animated GLB into transparent PNG frames. Runs inside Blender:

  blender -b --factory-startup -P render_sprites.py -- <model.glb> <out dir> [--info] [--yaw DEG] [--from F] [--count N] [--limit N] [--every N] [--framing cx,cy,cz,scale]

Camera: orthographic, 3/4 front view (turned by --yaw, default 30 degrees), slightly from above,
framing the character over the whole animation. Writes <out dir>/frame_0000.png ... and prints
"FRAMES <n>". With --info only prints the animation length.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

FPS = 24
WIDTH, HEIGHT = 320, 400

argv = sys.argv[sys.argv.index("--") + 1:]
glb, out_dir = argv[0], argv[1]
info_only = "--info" in argv
yaw = float(argv[argv.index("--yaw") + 1]) if "--yaw" in argv else 30.0
limit = int(argv[argv.index("--limit") + 1]) if "--limit" in argv else 0  # render only the first N frames (preview)
every = int(argv[argv.index("--every") + 1]) if "--every" in argv else 1  # render every Nth frame (preview)
first = int(argv[argv.index("--from") + 1]) if "--from" in argv else 0    # skip the first frames of the clip
count = int(argv[argv.index("--count") + 1]) if "--count" in argv else 0  # number of frames to keep (0 = to the end)
# "--framing cx,cy,cz,scale": reuse the camera of another clip of the same character
framing = [float(v) for v in argv[argv.index("--framing") + 1].split(",")] if "--framing" in argv else None

scene = bpy.context.scene
for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
scene.render.fps = FPS
bpy.ops.import_scene.gltf(filepath=glb)

actions = [a for a in bpy.data.actions]
start, end = 1, 1
for a in actions:
    s, e = a.frame_range
    start, end = int(math.floor(s)), max(end, int(math.ceil(e)))
scene.frame_start, scene.frame_end = start, end
print(f"FRAMES {end - start + 1}")
if info_only:
    sys.exit(0)

clip_start = start + first
clip_end = end if not count else min(end, clip_start + count - 1)

# only the character: skinned meshes (parented to the armature); helper meshes in the GLB are hidden
meshes = [o for o in scene.objects if o.type == "MESH" and o.parent and o.parent.type == "ARMATURE"]
for o in scene.objects:
    if o.type == "MESH" and o not in meshes:
        o.hide_render = True
if not meshes:
    raise SystemExit("no skinned mesh in " + glb)

# normalise every clip the same way, so all clips of all characters share one camera:
# scale to TARGET_HEIGHT (measured on the first kept frame), feet on z=0, Hips kept at x=y=0 (in place)
TARGET_HEIGHT = 1.7
arm = next((o for o in scene.objects if o.type == "ARMATURE"), None)
if arm is None:
    raise SystemExit("no armature in " + glb)
hips = arm.pose.bones.get("Hips") or arm.pose.bones[0]


def mesh_points():
    depsgraph = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in meshes:
        ev = o.evaluated_get(depsgraph)
        m = ev.to_mesh()
        pts += [ev.matrix_world @ v.co for v in m.vertices]
        ev.to_mesh_clear()
    return pts


scene.frame_set(clip_start)
pts = mesh_points()
height = max(p.z for p in pts) - min(p.z for p in pts)
arm.scale = arm.scale * (TARGET_HEIGHT / height)
bpy.context.view_layer.update()
scene.frame_set(clip_start)
ground = min(p.z for p in mesh_points())
base_location = arm.location.copy()
base_location.z -= ground


def place(frame):
    """Go to frame and move the armature so the Hips stay above the origin."""
    scene.frame_set(frame)
    arm.location = base_location
    bpy.context.view_layer.update()
    h = arm.matrix_world @ hips.head
    arm.location = base_location - Vector((h.x, h.y, 0))
    bpy.context.view_layer.update()


center = Vector((0, 0, TARGET_HEIGHT * 0.5))
# visible height: the character takes ~82% of the frame, room for arms and hair
ortho_scale = TARGET_HEIGHT / 0.82
if framing:
    center, ortho_scale = Vector(framing[:3]), framing[3]
print(f"FRAMING {center.x:.4f},{center.y:.4f},{center.z:.4f},{ortho_scale:.4f}")

# camera: in front of the character (glTF characters face -Y in Blender), turned by yaw, 10 degrees down
cam_data = bpy.data.cameras.new("cam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = ortho_scale
cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
dist = 10.0
a, pitch = math.radians(yaw), math.radians(10)
offset = Vector((math.sin(a) * math.cos(pitch), -math.cos(a) * math.cos(pitch), math.sin(pitch))) * dist
cam.location = center + offset
cam.rotation_euler = (-offset).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam

# three-point light
def light(name, kind, energy, rot, color=(1, 1, 1)):
    d = bpy.data.lights.new(name, kind)
    d.energy = energy
    d.color = color
    o = bpy.data.objects.new(name, d)
    o.rotation_euler = [math.radians(v) for v in rot]
    scene.collection.objects.link(o)

light("key", "SUN", 3.5, (50, 0, 35 + yaw))
light("fill", "SUN", 1.2, (60, 0, -70 + yaw), (0.85, 0.9, 1.0))
light("rim", "SUN", 2.5, (120, 0, 180 + yaw), (1.0, 0.95, 0.9))
scene.world = scene.world or bpy.data.worlds.new("world")
scene.world.color = (0.25, 0.25, 0.28)

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 48
scene.cycles.use_denoising = False  # the Ubuntu Blender build has no OpenImageDenoise
scene.render.film_transparent = True
scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
os.makedirs(out_dir, exist_ok=True)
n = 0
last = clip_end if not limit else min(clip_end, clip_start + limit - 1)
for f in range(clip_start, last + 1, every):
    place(f)
    scene.render.filepath = os.path.join(out_dir, f"frame_{n:04d}.png")
    bpy.ops.render.render(write_still=True)
    n += 1
print(f"FRAMES {n}")
