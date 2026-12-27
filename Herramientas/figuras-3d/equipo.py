"""Material de gimnasio modelado a mano: barra, discos, mancuernas y banco."""
import bpy, math
from mathutils import Vector
import render

ACERO = (0.42, 0.44, 0.47, 1.0)
GOMA = (0.035, 0.038, 0.045, 1.0)


def cilindro(nombre, radio, largo, pos, eje="X", mat=None, vertices=48):
    bpy.ops.mesh.primitive_cylinder_add(radius=radio, depth=largo, location=pos, vertices=vertices)
    o = bpy.context.object
    o.name = nombre
    if eje == "X":
        o.rotation_euler = (0, math.radians(90), 0)
    elif eje == "Y":
        o.rotation_euler = (math.radians(90), 0, 0)
    bpy.ops.object.shade_auto_smooth()
    if mat:
        o.data.materials.append(mat)
    return o


def caja(nombre, tam, pos, mat=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    o = bpy.context.object
    o.name = nombre
    o.scale = Vector(tam)
    b = o.modifiers.new("Bisel", "BEVEL")
    b.width = 0.012; b.segments = 3
    if mat:
        o.data.materials.append(mat)
    return o


def barra(discos=2, radio_disco=0.225):
    """Barra olímpica de 2,20 m con sus discos; devuelve el objeto padre."""
    acero = render.material_metal(ACERO, 0.22)
    goma = render.material_mate(GOMA, 0.5)
    vacio = bpy.data.objects.new("Barra", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [cilindro("eje", 0.0145, 2.2, (0, 0, 0), mat=acero)]
    for signo in (1, -1):
        piezas.append(cilindro("manguito", 0.025, 0.40, (signo * 0.90, 0, 0), mat=acero))
        for i in range(discos):
            x = signo * (0.72 + 0.055 * i)
            piezas.append(cilindro("disco", radio_disco - 0.02 * i, 0.05, (x, 0, 0), mat=goma))
        piezas.append(cilindro("cierre", 0.05, 0.05, (signo * 0.88, 0, 0), mat=acero))
    for p in piezas:
        p.parent = vacio
    return vacio


def mancuerna(nombre, kilos=20):
    """Mancuerna hexagonal; el eje largo va en X."""
    acero = render.material_metal((0.5, 0.52, 0.55, 1.0), 0.3)
    goma = render.material_mate(GOMA, 0.55)
    r = 0.050 + 0.0018 * kilos
    vacio = bpy.data.objects.new(nombre, None)
    bpy.context.collection.objects.link(vacio)
    piezas = [cilindro("agarre", 0.018, 0.14, (0, 0, 0), mat=acero, vertices=24)]
    for signo in (1, -1):
        piezas.append(cilindro("cabeza", r, 0.085, (signo * 0.105, 0, 0), mat=goma, vertices=12))
        piezas.append(cilindro("tope", 0.028, 0.02, (signo * 0.062, 0, 0), mat=acero, vertices=24))
    for p in piezas:
        p.parent = vacio
        p.rotation_euler = (math.radians(90), 0, math.radians(90))
        if p.name.startswith("cabeza") or p.name.startswith("tope") or p.name.startswith("agarre"):
            pass
    return vacio


def banco(largo=1.25, alto=0.45, ancho=0.30, pos=(0, 0, 0)):
    tapiz = render.material_mate((0.045, 0.05, 0.06, 1.0), 0.65)
    acero = render.material_metal((0.30, 0.32, 0.35, 1.0), 0.35)
    vacio = bpy.data.objects.new("Banco", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [caja("tapizado", (ancho, largo, 0.09), (0, 0, alto - 0.045), mat=tapiz)]
    for signo in (1, -1):
        piezas.append(caja("pata", (ancho * 0.75, 0.05, alto - 0.09),
                           (0, signo * (largo / 2 - 0.08), (alto - 0.09) / 2), mat=acero))
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def soportes(alto=1.35, separacion=0.86, pos=(0, 0, 0)):
    """Dos postes de rack, por detrás de la figura en la sentadilla."""
    acero = render.material_metal((0.28, 0.30, 0.33, 1.0), 0.4)
    vacio = bpy.data.objects.new("Soportes", None)
    bpy.context.collection.objects.link(vacio)
    piezas = []
    for signo in (1, -1):
        piezas.append(caja("poste", (0.07, 0.07, alto), (signo * separacion, 0, alto / 2), mat=acero))
        piezas.append(caja("base", (0.09, 0.55, 0.05), (signo * separacion, 0, 0.025), mat=acero))
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio
