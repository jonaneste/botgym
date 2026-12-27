"""Materiales, luces, cámara y render de la figura."""
import bpy, math
from mathutils import Vector

AZUL = (0.08, 0.42, 1.0, 1.0)          # azul eléctrico del acento de Forja
GRAFITO = (0.055, 0.06, 0.07, 1.0)


def material_piel():
    mat = bpy.data.materials.new("Piel")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.62, 0.42, 0.33, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.52
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.22
        bsdf.inputs["Subsurface Radius"].default_value = (0.09, 0.035, 0.02)
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.35
    return mat


def material_tela():
    """Tela técnica de pantalón corto: oscura y apagada."""
    mat = bpy.data.materials.new("Tela")
    mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.022, 0.026, 0.034, 1.0)
    b.inputs["Roughness"].default_value = 0.82
    if "Sheen Weight" in b.inputs:
        b.inputs["Sheen Weight"].default_value = 0.25
    return mat


def material_metal(color=(0.32, 0.33, 0.35, 1.0), rug=0.28):
    mat = bpy.data.materials.new("Metal")
    mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = color
    b.inputs["Metallic"].default_value = 1.0
    b.inputs["Roughness"].default_value = rug
    return mat


def material_mate(color, rug=0.6):
    mat = bpy.data.materials.new("Mate")
    mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = color
    b.inputs["Roughness"].default_value = rug
    return mat


def area(nombre, pos, mira, energia, tam, color=(1, 1, 1)):
    datos = bpy.data.lights.new(nombre, "AREA")
    datos.energy = energia
    datos.size = tam
    datos.color = color
    obj = bpy.data.objects.new(nombre, datos)
    bpy.context.collection.objects.link(obj)
    obj.location = pos
    direccion = Vector(mira) - Vector(pos)
    obj.rotation_euler = direccion.to_track_quat("-Z", "Y").to_euler()
    return obj


def estudio(centro=(0, 0, 1.0)):
    """Tres puntos de luz más un contra azul, sobre fondo grafito."""
    mundo = bpy.data.worlds.new("Mundo")
    bpy.context.scene.world = mundo
    mundo.use_nodes = True
    mundo.node_tree.nodes["Background"].inputs[0].default_value = (0.012, 0.014, 0.018, 1)
    mundo.node_tree.nodes["Background"].inputs[1].default_value = 1.0

    area("Principal", (2.2, -2.6, 2.6), centro, 70, 2.4)
    area("Relleno", (-2.8, -1.4, 1.4), centro, 22, 2.6)
    area("Contra", (-1.4, 2.8, 2.4), centro, 80, 2.0, color=(0.35, 0.6, 1.0))
    area("Cenital", (0, 0.4, 3.4), centro, 28, 2.0)


def suelo(y=0.0):
    bpy.ops.mesh.primitive_plane_add(size=14, location=(0, 0, y))
    plano = bpy.context.object
    plano.name = "Suelo"
    mat = material_mate((0.045, 0.05, 0.06, 1.0), rug=0.45)
    plano.data.materials.append(mat)
    return plano


def camara(pos, mira, lente=70):
    datos = bpy.data.cameras.new("Camara")
    datos.lens = lente
    obj = bpy.data.objects.new("Camara", datos)
    bpy.context.collection.objects.link(obj)
    obj.location = pos
    obj.rotation_euler = (Vector(mira) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = obj
    return obj


def ajustes(ancho=600, alto=600, muestras=64):
    esc = bpy.context.scene
    esc.render.engine = "CYCLES"
    esc.cycles.device = "CPU"
    esc.cycles.samples = muestras
    esc.cycles.use_denoising = True
    esc.cycles.use_adaptive_sampling = True
    esc.render.resolution_x = ancho
    esc.render.resolution_y = alto
    esc.render.film_transparent = False
    esc.view_settings.view_transform = "AgX"
    esc.view_settings.look = "AgX - Base Contrast"


def pintar(ruta):
    bpy.context.scene.render.filepath = ruta
    bpy.ops.render.render(write_still=True)
