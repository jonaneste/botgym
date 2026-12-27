"""Construye en Blender la figura humana: malla morfeada, esqueleto y materiales."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector
import malla

# Mezcla de morphs: varón joven, caucásico, musculado y con algo de peso.
MEZCLA = [
    ("macrodetails/caucasian-male-young.target", 1.0),
    ("macrodetails/universal-male-young-maxmuscle-averageweight.target", 1.0),
    ("macrodetails/height/male-young-maxmuscle-averageweight-maxheight.target", 0.30),
    # Musculatura por zonas: el macro de MakeHuman se queda corto para un
    # cuerpo de gimnasio, y estos morphs son los que marcan pecho y espalda.
    ("torso/torso-muscle-pectoral-incr.target", 0.85),
    ("torso/torso-muscle-dorsi-incr.target", 0.9),
    ("torso/torso-vshape-incr.target", 0.6),
    ("stomach/stomach-tone-incr.target", 0.8),
    ("armslegs/l-upperarm-muscle-incr.target", 0.85),
    ("armslegs/r-upperarm-muscle-incr.target", 0.85),
    ("armslegs/l-lowerarm-muscle-incr.target", 0.6),
    ("armslegs/r-lowerarm-muscle-incr.target", 0.6),
    ("armslegs/l-upperarm-shoulder-muscle-incr.target", 0.9),
    ("armslegs/r-upperarm-shoulder-muscle-incr.target", 0.9),
    ("armslegs/l-upperleg-muscle-incr.target", 0.8),
    ("armslegs/r-upperleg-muscle-incr.target", 0.8),
    ("armslegs/l-lowerleg-muscle-incr.target", 0.7),
    ("armslegs/r-lowerleg-muscle-incr.target", 0.7),
]

ALTURA_M = 1.80  # la figura se escala a esta altura en metros


def limpiar_escena():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def construir_cuerpo():
    """Devuelve (objeto_cuerpo, escala, posiciones_morfeadas)."""
    vertices, uvs, caras, caras_uv, grupos = malla.leer_obj(malla.BASE)
    v = malla.aplicar(vertices, MEZCLA)

    # El cuerpo se escala y se gira a Z arriba, que es lo que espera Blender.
    ys = [p[1] for p in v]
    escala = ALTURA_M / (max(ys) - min(ys))
    suelo = min(ys)

    def convertir(p):
        return (p[0] * escala, -p[2] * escala, (p[1] - suelo) * escala)

    malla_bl = bpy.data.meshes.new("cuerpo")
    caras_cuerpo = [c for c, g in zip(caras, grupos) if g == "body"]
    malla_bl.from_pydata([convertir(p) for p in v], [], caras_cuerpo)
    malla_bl.validate()
    obj = bpy.data.objects.new("Cuerpo", malla_bl)
    bpy.context.collection.objects.link(obj)
    return obj, escala, v, (caras, caras_uv, grupos)


def posiciones_articulaciones(esq, v, escala):
    """Centroide de cada cubo de articulación, ya en coordenadas de Blender."""
    ys = [p[1] for p in v]
    suelo = min(ys)
    pos = {}
    for nombre, indices in esq["joints"].items():
        sx = sy = sz = 0.0
        for i in indices:
            sx += v[i][0]; sy += v[i][1]; sz += v[i][2]
        n = len(indices)
        px, py, pz = sx / n, sy / n, sz / n
        pos[nombre] = Vector((px * escala, -pz * escala, (py - suelo) * escala))
    return pos


def construir_esqueleto(esq, pos, cuerpo):
    arm = bpy.data.armatures.new("esqueleto")
    obj = bpy.data.objects.new("Esqueleto", arm)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")

    huesos = esq["bones"]
    creados = {}

    def crear(nombre):
        if nombre in creados:
            return creados[nombre]
        datos = huesos[nombre]
        padre = datos.get("parent")
        if padre:
            crear(padre)
        h = arm.edit_bones.new(nombre)
        h.head = pos[datos["head"]]
        h.tail = pos[datos["tail"]]
        if (h.tail - h.head).length < 1e-4:
            h.tail = h.head + Vector((0, 0, 1e-3))
        plano = datos.get("rotation_plane")
        if plano and plano in esq["planes"]:
            p1, p2, p3 = (pos[n] for n in esq["planes"][plano])
            normal = (p2 - p1).cross(p3 - p1)
            if normal.length > 1e-9:
                h.align_roll(normal.normalized())
        if padre:
            h.parent = creados[padre]
            h.use_connect = (h.head - creados[padre].tail).length < 1e-4
        creados[nombre] = h
        return h

    for nombre in huesos:
        crear(nombre)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Pesos: los índices del .mhw son los de la malla base completa.
    for hueso, pares in esq["weights"].items():
        if hueso not in arm.bones:
            continue
        grupo = cuerpo.vertex_groups.new(name=hueso)
        for indice, peso in pares:
            if indice < len(cuerpo.data.vertices):
                grupo.add([indice], peso, "REPLACE")
    mod = cuerpo.modifiers.new("Esqueleto", "ARMATURE")
    mod.object = obj
    cuerpo.parent = obj
    return obj


def quitar_sueltos(cuerpo):
    """La malla base trae los vértices de los ayudantes; sin caras no pintan nada."""
    bm = bmesh.new()
    bm.from_mesh(cuerpo.data)
    sueltos = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=sueltos, context="VERTS")
    bm.to_mesh(cuerpo.data)
    bm.free()


def suavizar(cuerpo):
    for p in cuerpo.data.polygons:
        p.use_smooth = True
    mod = cuerpo.modifiers.new("Subdividir", "SUBSURF")
    mod.levels = 1
    mod.render_levels = 2
