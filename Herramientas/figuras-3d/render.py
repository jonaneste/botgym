"""Materiales, luces, cámara y render de la figura."""
import bpy, math
from mathutils import Vector

AZUL = (0.08, 0.42, 1.0, 1.0)          # azul eléctrico del acento de Forja
GRAFITO = (0.055, 0.06, 0.07, 1.0)


def material_piel():
    """Piel con grano y variación de color.

    Una piel de un solo color plano es lo que hace que una figura parezca un
    maniquí: lo que la salva no es el detalle de la malla, es que el brillo y
    el tono no sean iguales en todas partes."""
    mat = bpy.data.materials.new("Piel")
    mat.use_nodes = True
    nodos = mat.node_tree.nodes
    enlaces = mat.node_tree.links
    bsdf = nodos["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.58, 0.38, 0.30, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.46
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.30
        bsdf.inputs["Subsurface Radius"].default_value = (0.11, 0.045, 0.025)
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.34
    # Pelusa: a contraluz la piel no corta como el plástico.
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.16
        bsdf.inputs["Sheen Roughness"].default_value = 0.30
        bsdf.inputs["Sheen Tint"].default_value = (0.95, 0.80, 0.72, 1.0)

    # Manchas grandes de tono: unas zonas más rojas que otras.
    coords = nodos.new("ShaderNodeTexCoord")
    manchas = nodos.new("ShaderNodeTexNoise")
    manchas.inputs["Scale"].default_value = 3.2
    manchas.inputs["Detail"].default_value = 4.0
    rampa = nodos.new("ShaderNodeValToRGB")
    rampa.color_ramp.elements[0].position = 0.38
    rampa.color_ramp.elements[0].color = (0.55, 0.345, 0.27, 1.0)
    rampa.color_ramp.elements[1].position = 0.66
    rampa.color_ramp.elements[1].color = (0.63, 0.43, 0.345, 1.0)
    enlaces.new(coords.outputs["Object"], manchas.inputs["Vector"])
    enlaces.new(manchas.outputs["Fac"], rampa.inputs["Fac"])

    # Oclusión: axilas, cuello y el hueco entre los pectorales se oscurecen
    # solos. Sin esto el cuerpo se lee como una pieza inflada de un color.
    ao = nodos.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.055
    ao.samples = 4
    sombra = nodos.new("ShaderNodeMapRange")
    sombra.inputs["To Min"].default_value = 0.62
    sombra.inputs["To Max"].default_value = 1.0
    mezcla = nodos.new("ShaderNodeMix")
    mezcla.data_type = "RGBA"
    mezcla.blend_type = "MULTIPLY"
    mezcla.inputs["Factor"].default_value = 1.0
    enlaces.new(ao.outputs["AO"], sombra.inputs["Value"])
    enlaces.new(rampa.outputs["Color"], mezcla.inputs[6])
    enlaces.new(sombra.outputs["Result"], mezcla.inputs[7])
    enlaces.new(mezcla.outputs[2], bsdf.inputs["Base Color"])

    # Brillo irregular: la piel no es mate por igual.
    brillo = nodos.new("ShaderNodeTexNoise")
    brillo.inputs["Scale"].default_value = 14.0
    brillo.inputs["Detail"].default_value = 6.0
    mapa = nodos.new("ShaderNodeMapRange")
    mapa.inputs["To Min"].default_value = 0.36
    mapa.inputs["To Max"].default_value = 0.58
    enlaces.new(coords.outputs["Object"], brillo.inputs["Vector"])
    enlaces.new(brillo.outputs["Fac"], mapa.inputs["Value"])
    enlaces.new(mapa.outputs["Result"], bsdf.inputs["Roughness"])

    # Poro: un relieve muy fino, lo justo para que la luz no resbale.
    poro = nodos.new("ShaderNodeTexNoise")
    poro.inputs["Scale"].default_value = 180.0
    poro.inputs["Detail"].default_value = 2.0
    relieve = nodos.new("ShaderNodeBump")
    relieve.inputs["Strength"].default_value = 0.12
    relieve.inputs["Distance"].default_value = 0.0012
    enlaces.new(coords.outputs["Object"], poro.inputs["Vector"])
    enlaces.new(poro.outputs["Fac"], relieve.inputs["Height"])
    enlaces.new(relieve.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def material_ojo():
    """Ojo: esclerótica clara con el iris y la pupila pintados por delante.

    La cara sin ojos es lo que más delata a un maniquí, y la cuenca de la
    malla base está vacía."""
    mat = bpy.data.materials.new("Ojo")
    mat.use_nodes = True
    nodos = mat.node_tree.nodes
    enlaces = mat.node_tree.links
    b = nodos["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.08
    if "Specular IOR Level" in b.inputs:
        b.inputs["Specular IOR Level"].default_value = 0.7

    geo = nodos.new("ShaderNodeNewGeometry")
    sep = nodos.new("ShaderNodeSeparateXYZ")
    enlaces.new(geo.outputs["Normal"], sep.inputs["Vector"])
    # La normal mira hacia -Y en la cara: ahí va el iris, y dentro la pupila.
    rampa = nodos.new("ShaderNodeValToRGB")
    rampa.color_ramp.interpolation = "CONSTANT"
    rampa.color_ramp.elements[0].position = 0.0
    rampa.color_ramp.elements[0].color = (0.012, 0.008, 0.006, 1.0)   # pupila
    iris = rampa.color_ramp.elements.new(0.12)
    iris.color = (0.10, 0.06, 0.035, 1.0)
    blanco = rampa.color_ramp.elements.new(0.26)
    blanco.color = (0.80, 0.78, 0.76, 1.0)
    mapa = nodos.new("ShaderNodeMapRange")
    mapa.inputs["From Min"].default_value = -1.0
    mapa.inputs["From Max"].default_value = 0.0
    enlaces.new(sep.outputs["Y"], mapa.inputs["Value"])
    enlaces.new(mapa.outputs["Result"], rampa.inputs["Fac"])
    enlaces.new(rampa.outputs["Color"], b.inputs["Base Color"])
    return mat


def material_pelo():
    mat = bpy.data.materials.new("Pelo")
    mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.028, 0.022, 0.019, 1.0)
    b.inputs["Roughness"].default_value = 0.78
    # Sin bajar el especular, el pelo oscuro sale gris claro con esta luz.
    if "Specular IOR Level" in b.inputs:
        b.inputs["Specular IOR Level"].default_value = 0.12
    return mat


def material_banda():
    """Cinturilla y franja del pantalón, en el azul de la app."""
    mat = bpy.data.materials.new("Banda")
    mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.018, 0.058, 0.26, 1.0)
    b.inputs["Roughness"].default_value = 0.76
    if "Sheen Weight" in b.inputs:
        b.inputs["Sheen Weight"].default_value = 0.2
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
    """Cuatro puntos de luz sobre fondo grafito, con el contra en azul."""
    mundo = bpy.data.worlds.new("Mundo")
    bpy.context.scene.world = mundo
    mundo.use_nodes = True
    mundo.node_tree.nodes["Background"].inputs[0].default_value = (0.012, 0.014, 0.018, 1)
    mundo.node_tree.nodes["Background"].inputs[1].default_value = 1.0

    area("Principal", (2.2, -2.6, 2.6), centro, 75, 1.8)
    area("Relleno", (-2.8, -1.4, 1.4), centro, 20, 3.0)
    area("Contra", (-1.5, 2.6, 2.3), centro, 95, 1.6, color=(0.30, 0.55, 1.0))
    area("ContraDerecha", (2.6, 2.2, 1.9), centro, 45, 1.4, color=(0.75, 0.82, 1.0))
    area("Cenital", (0, 0.4, 3.4), centro, 26, 2.4)


def suelo(y=0.0):
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, y))
    plano = bpy.context.object
    plano.name = "Suelo"
    plano.data.materials.append(material_suelo_goma())
    return plano


def material_suelo_goma():
    """Suelo de goma de gimnasio: oscuro, moteado y con un reflejo apagado.

    Un plano liso y brillante parecía un estudio de fotos; el moteado es lo
    que lo convierte en un gimnasio sin montar un decorado."""
    mat = bpy.data.materials.new("SueloGoma")
    mat.use_nodes = True
    nodos = mat.node_tree.nodes
    enlaces = mat.node_tree.links
    b = nodos["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.42

    coords = nodos.new("ShaderNodeTexCoord")
    motas = nodos.new("ShaderNodeTexNoise")
    motas.inputs["Scale"].default_value = 420.0
    motas.inputs["Detail"].default_value = 2.0
    rampa = nodos.new("ShaderNodeValToRGB")
    rampa.color_ramp.elements[0].position = 0.46
    rampa.color_ramp.elements[0].color = (0.022, 0.025, 0.030, 1.0)
    rampa.color_ramp.elements[1].position = 0.60
    rampa.color_ramp.elements[1].color = (0.075, 0.080, 0.090, 1.0)
    enlaces.new(coords.outputs["Object"], motas.inputs["Vector"])
    enlaces.new(motas.outputs["Fac"], rampa.inputs["Fac"])
    enlaces.new(rampa.outputs["Color"], b.inputs["Base Color"])

    grano = nodos.new("ShaderNodeTexNoise")
    grano.inputs["Scale"].default_value = 260.0
    relieve = nodos.new("ShaderNodeBump")
    relieve.inputs["Strength"].default_value = 0.18
    relieve.inputs["Distance"].default_value = 0.004
    enlaces.new(coords.outputs["Object"], grano.inputs["Vector"])
    enlaces.new(grano.outputs["Fac"], relieve.inputs["Height"])
    enlaces.new(relieve.outputs["Normal"], b.inputs["Normal"])
    return mat


def camara(pos, mira, lente=70, enfoque=4.0):
    datos = bpy.data.cameras.new("Camara")
    datos.lens = lente
    # Un poco de profundidad de campo: el fondo se va de foco como en una foto
    # y la figura deja de parecer pegada encima.
    datos.dof.use_dof = True
    datos.dof.focus_distance = (Vector(mira) - Vector(pos)).length
    datos.dof.aperture_fstop = enfoque
    obj = bpy.data.objects.new("Camara", datos)
    bpy.context.collection.objects.link(obj)
    obj.location = pos
    obj.rotation_euler = (Vector(mira) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = obj
    return obj


def ajustes(ancho=660, alto=740, muestras=24):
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
