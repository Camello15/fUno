# Etapa 2 (vía MCP execute_blender_code): ruedas, suspensión, alerones,
# halo y piloto. Reutiliza la colección y los materiales de la etapa 1.
import bpy
from math import radians

col = bpy.data.collections["fUno"]
MAT = {
    "pintura": bpy.data.materials["Pintura_Turquesa"],
    "acento": bpy.data.materials["Acento_Naranja"],
    "carbono": bpy.data.materials["Fibra_Carbono"],
    "goma": bpy.data.materials["Neumatico"],
    "llanta": bpy.data.materials["Llanta_Metal"],
    "casco": bpy.data.materials["Casco_Blanco"],
    "visor": bpy.data.materials["Visor"],
}


def mover(ob, material, nombre):
    ob.name = nombre
    ob.data.materials.append(MAT[material])
    for c in ob.users_collection:
        c.objects.unlink(ob)
    col.objects.link(ob)
    return ob


def caja(nombre, loc, dim, material, bevel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=[radians(a) for a in rot])
    ob = bpy.context.active_object
    ob.scale = dim
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    if bevel:
        b = ob.modifiers.new("Bevel", "BEVEL")
        b.width, b.segments = bevel, 2
    return mover(ob, material, nombre)


def cilindro(nombre, loc, r, h, material, rot=(90, 0, 0), v=40):
    bpy.ops.mesh.primitive_cylinder_add(vertices=v, radius=r, depth=h, location=loc,
                                        rotation=[radians(a) for a in rot])
    ob = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    return mover(ob, material, nombre)


def barra(nombre, a, b, r, material):
    """Brazo de suspensión entre dos puntos."""
    import mathutils
    a, b = mathutils.Vector(a), mathutils.Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=r, depth=d.length, location=(a + b) / 2)
    ob = bpy.context.active_object
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = d.to_track_quat("Z", "Y")
    return mover(ob, material, nombre)


# Ruedas: neumático (toroide grueso) + llanta + tapacubos de acento.
ruedas = {"DI": (1.55, 0.78, 0.34, 0.34), "DD": (1.55, -0.78, 0.34, 0.34),
          "TI": (-1.75, 0.80, 0.36, 0.42), "TD": (-1.75, -0.80, 0.36, 0.42)}
for k, (x, y, r, ancho) in ruedas.items():
    neu = cilindro(f"Neumatico_{k}", (x, y, r), r, ancho, "goma", v=48)
    b = neu.modifiers.new("Bevel", "BEVEL")
    b.width, b.segments = 0.06, 4
    lado = 1 if y > 0 else -1
    cilindro(f"Llanta_{k}", (x, y + lado * 0.01, r), r * 0.62, ancho + 0.01, "llanta", v=32)
    cilindro(f"Tapa_{k}", (x, y + lado * (ancho / 2 + 0.01), r), r * 0.18, 0.02, "acento", v=16)
    # Dos brazos de suspensión desde el chasis hasta el buje.
    xc = x - 0.1 if x > 0 else x + 0.25
    barra(f"Brazo_Sup_{k}", (xc, lado * 0.25, 0.5), (x, y - lado * ancho / 2, r + 0.08), 0.018, "carbono")
    barra(f"Brazo_Inf_{k}", (xc, lado * 0.25, 0.25), (x, y - lado * ancho / 2, r - 0.08), 0.018, "carbono")

# Alerón delantero: plano principal, dos flaps y placas laterales.
caja("Aleron_Del_Plano", (2.45, 0, 0.10), (0.45, 1.8, 0.03), "carbono", 0.01)
caja("Aleron_Del_Flap1", (2.33, 0, 0.16), (0.22, 1.7, 0.02), "acento", 0.005, rot=(0, -12, 0))
caja("Aleron_Del_Flap2", (2.22, 0, 0.22), (0.18, 1.6, 0.02), "pintura", 0.005, rot=(0, -22, 0))
for lado in (1, -1):
    caja(f"Placa_Del_{lado}", (2.40, lado * 0.91, 0.17), (0.55, 0.02, 0.22), "carbono", 0.01)
caja("Soporte_Morro", (2.35, 0, 0.18), (0.2, 0.12, 0.14), "pintura", 0.02)

# Alerón trasero: dos planos, placas laterales y pilar central.
caja("Aleron_Tras_Plano", (-2.3, 0, 0.95), (0.42, 1.1, 0.03), "carbono", 0.01, rot=(0, 8, 0))
caja("Aleron_Tras_DRS", (-2.42, 0, 1.06), (0.28, 1.06, 0.025), "acento", 0.01, rot=(0, 20, 0))
for lado in (1, -1):
    caja(f"Placa_Tras_{lado}", (-2.32, lado * 0.56, 0.82), (0.6, 0.02, 0.55), "pintura", 0.01)
caja("Pilar_Aleron", (-2.15, 0, 0.7), (0.12, 0.04, 0.45), "carbono")
caja("Difusor", (-2.05, 0, 0.2), (0.4, 1.0, 0.12), "carbono", 0.01, rot=(0, -15, 0))
cilindro("Luz_Lluvia", (-2.28, 0, 0.32), 0.04, 0.03, "acento", rot=(0, 90, 0), v=12)

# Halo: arco de protección del piloto.
bpy.ops.mesh.primitive_torus_add(major_radius=0.3, minor_radius=0.025, location=(0.0, 0, 0.78),
                                 major_segments=40, minor_segments=10)
halo = mover(bpy.context.active_object, "carbono", "Halo")
halo.scale = (1.25, 1.0, 1.0)
bpy.ops.object.shade_smooth()
barra("Halo_Pilar", (0.38, 0, 0.78), (0.55, 0, 0.6), 0.025, "carbono")

# Piloto: casco con visor dentro de la cabina.
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.14, location=(-0.05, 0, 0.75), segments=24, ring_count=16)
bpy.ops.object.shade_smooth()
mover(bpy.context.active_object, "casco", "Casco")
caja("Visor", (0.07, 0, 0.77), (0.06, 0.2, 0.06), "visor", 0.02)
caja("Cabina", (0.0, 0, 0.62), (0.6, 0.42, 0.08), "carbono", 0.02)
caja("Numero_Lateral", (-1.0, 0.255, 0.6), (0.3, 0.005, 0.18), "acento")
caja("Numero_Lateral_D", (-1.0, -0.255, 0.6), (0.3, 0.005, 0.18), "acento")

bpy.context.scene.frame_set(1)
print("aero y ruedas listas:", len(col.objects), "objetos")
