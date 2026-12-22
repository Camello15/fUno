# Etapa 3 (vía MCP execute_blender_code): estudio, cámara, render de la
# imagen de respaldo (car.png) y exportación de car.glb para la app.
# Blender solo produce estos archivos; la app no ejecuta Blender.
import bpy
import os
from math import radians

REPO = os.path.expanduser("~/fUno")
scene = bpy.context.scene

# Cámara en 3/4 delantero, encuadrando todo el carro.
cam_data = bpy.data.cameras.new("Cam_Estudio")
cam_data.lens = 50
cam = bpy.data.objects.new("Cam_Estudio", cam_data)
scene.collection.objects.link(cam)
cam.location = (5.6, 4.6, 2.6)
destino = bpy.data.objects.new("Destino", None)
scene.collection.objects.link(destino)
destino.location = (0, 0, 0.35)
t = cam.constraints.new("TRACK_TO")
t.target = destino
scene.camera = cam

# Tres luces de área (clave, relleno y contra) más un piso oscuro.
for nombre, loc, energia in (("Clave", (3, -3, 5), 900), ("Relleno", (-3, 4, 3), 350),
                              ("Contra", (-5, -1, 4), 600)):
    ld = bpy.data.lights.new(nombre, "AREA")
    ld.energy, ld.size = energia, 3
    lo = bpy.data.objects.new(nombre, ld)
    scene.collection.objects.link(lo)
    lo.location = loc
    c = lo.constraints.new("TRACK_TO")
    c.target = destino
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
piso = bpy.context.active_object
piso.name = "Piso"
pm = bpy.data.materials.new("Piso")
pm.use_nodes = True
pm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.03, 0.035, 0.04, 1)
pm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.35
piso.data.materials.append(pm)
scene.world.color = (0.08, 0.1, 0.11)

# Render de la imagen fija que la app muestra si el visor 3D no carga.
scene.render.engine = "BLENDER_EEVEE_NEXT"
scene.render.resolution_x, scene.render.resolution_y = 1280, 720
scene.render.filepath = os.path.join(REPO, "mobile/assets/images/car.png")
bpy.ops.render.render(write_still=True)

# Exportar solo el carro (sin piso, luces ni cámara) como GLB binario.
bpy.ops.object.select_all(action="DESELECT")
for ob in bpy.data.collections["fUno"].objects:
    ob.select_set(True)
bpy.ops.export_scene.gltf(
    filepath=os.path.join(REPO, "mobile/assets/models/car.glb"),
    export_format="GLB", use_selection=True, export_apply=True,
    export_yup=True, export_cameras=False, export_lights=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "blender/car.blend"))
print("exportado:", os.path.getsize(os.path.join(REPO, "mobile/assets/models/car.glb")), "bytes")
