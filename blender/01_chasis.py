# Etapa 1 (vía MCP execute_blender_code): limpia la escena, crea materiales
# y el chasis del monoplaza fUno (diseño propio y ficticio).
# Ejes: el carro mira hacia +X, Z hacia arriba. Unidades en metros.
import bpy
import bmesh
from math import radians

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)
for m in list(bpy.data.materials):
    bpy.data.materials.remove(m)

col = bpy.data.collections.get("fUno") or bpy.data.collections.new("fUno")
if col.name not in bpy.context.scene.collection.children:
    bpy.context.scene.collection.children.link(col)


def mat(name, rgb, metal=0.0, rough=0.5, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    p.inputs["Coat Weight"].default_value = coat
    return m


M = {
    "pintura": mat("Pintura_Turquesa", (0.0, 0.45, 0.42), 0.6, 0.25, 1.0),
    "acento": mat("Acento_Naranja", (1.0, 0.32, 0.02), 0.3, 0.3, 0.8),
    "carbono": mat("Fibra_Carbono", (0.02, 0.02, 0.025), 0.2, 0.35),
    "goma": mat("Neumatico", (0.015, 0.015, 0.015), 0.0, 0.85),
    "llanta": mat("Llanta_Metal", (0.55, 0.56, 0.58), 1.0, 0.25),
    "casco": mat("Casco_Blanco", (0.9, 0.9, 0.88), 0.1, 0.2, 1.0),
    "visor": mat("Visor", (0.05, 0.08, 0.12), 0.9, 0.05),
}


def caja(nombre, loc, dim, material, bevel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=[radians(a) for a in rot])
    ob = bpy.context.active_object
    ob.name = nombre
    ob.scale = dim
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        b = ob.modifiers.new("Bevel", "BEVEL")
        b.width, b.segments = bevel, 3
    ob.data.materials.append(M[material])
    for c in ob.users_collection:
        c.objects.unlink(ob)
    col.objects.link(ob)
    return ob


def ahusar(ob, eje_x_min, factor_y, factor_z):
    """Estrecha la malla hacia el extremo -X/+X para dar forma aerodinámica."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    xs = [v.co.x for v in bm.verts]
    x0, x1 = min(xs), max(xs)
    for v in bm.verts:
        t = (v.co.x - x0) / (x1 - x0) if eje_x_min else (x1 - v.co.x) / (x1 - x0)
        v.co.y *= 1 - (1 - factor_y) * t
        v.co.z = v.co.z * (1 - (1 - factor_z) * t)
    bm.to_mesh(ob.data)
    bm.free()


# Monocasco: cuerpo central, más alto atrás y fino adelante.
mono = caja("Monocasco", (0.2, 0, 0.42), (2.6, 0.62, 0.42), "pintura", 0.06)
ahusar(mono, True, 0.55, 0.7)
# Morro largo que baja hacia el alerón delantero.
morro = caja("Morro", (1.95, 0, 0.30), (1.1, 0.34, 0.2), "pintura", 0.05)
ahusar(morro, True, 0.35, 0.5)
# Cubierta del motor con aleta de tiburón.
motor = caja("Cubierta_Motor", (-1.15, 0, 0.55), (1.5, 0.5, 0.42), "pintura", 0.08)
ahusar(motor, False, 0.35, 0.45)
caja("Aleta_Tiburon", (-1.35, 0, 0.82), (1.1, 0.02, 0.22), "acento")
# Toma de aire sobre la cabeza del piloto.
caja("Toma_Aire", (-0.45, 0, 0.82), (0.35, 0.22, 0.25), "pintura", 0.05)
caja("Boca_Toma", (-0.27, 0, 0.84), (0.02, 0.16, 0.16), "carbono")
# Pontones laterales con franja de acento.
for lado in (1, -1):
    p = caja(f"Ponton_{'I' if lado > 0 else 'D'}", (-0.25, lado * 0.55, 0.36), (1.5, 0.42, 0.32), "pintura", 0.07)
    ahusar(p, False, 0.75, 0.55)
    caja(f"Franja_{'I' if lado > 0 else 'D'}", (-0.1, lado * 0.765, 0.40), (1.0, 0.01, 0.05), "acento")
# Fondo plano de carbono.
caja("Fondo_Plano", (-0.1, 0, 0.16), (3.6, 1.4, 0.03), "carbono", 0.01)
print("chasis listo:", len(col.objects), "objetos")
