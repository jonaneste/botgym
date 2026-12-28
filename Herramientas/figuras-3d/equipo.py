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
    goma = render.material_mate(GOMA, 0.8)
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


def cable(nombre="Cable", radio=0.007):
    """Cable de polea: un cilindro que se estira entre dos puntos."""
    acero = render.material_mate((0.08, 0.085, 0.1, 1.0), 0.35)
    bpy.ops.mesh.primitive_cylinder_add(radius=radio, depth=1.0, vertices=12)
    o = bpy.context.object
    o.name = nombre
    o.data.materials.append(acero)
    return o


def tensar(obj, desde, hasta):
    d = Vector(hasta) - Vector(desde)
    obj.location = (Vector(desde) + Vector(hasta)) / 2
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    obj.scale = (1, 1, max(d.length, 0.001))


def torre_poleas(alto=2.25, pos=(0, 0, 0), ancho=0.12):
    """Columna de poleas con su polea arriba y su base."""
    acero = render.material_metal((0.26, 0.28, 0.32, 1.0), 0.4)
    negro = render.material_mate((0.04, 0.045, 0.055, 1.0), 0.5)
    vacio = bpy.data.objects.new("Torre", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [
        caja("columna", (ancho, ancho, alto), (0, 0, alto / 2), mat=acero),
        caja("base", (0.5, 0.7, 0.06), (0, -0.2, 0.03), mat=acero),
        caja("brazo", (ancho * 0.8, 0.26, 0.1), (0, -0.16, alto - 0.05), mat=acero),
        cilindro("polea", 0.055, 0.03, (0, -0.26, alto - 0.08), eje="X", mat=negro, vertices=24),
    ]
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def barra_jalon(ancho=1.15):
    """Barra de jalón: recta en el centro y doblada en las puntas."""
    acero = render.material_metal((0.45, 0.47, 0.5, 1.0), 0.25)
    goma = render.material_mate(GOMA, 0.6)
    vacio = bpy.data.objects.new("BarraJalon", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [cilindro("recta", 0.016, ancho, (0, 0, 0), mat=acero, vertices=20)]
    for signo in (1, -1):
        piezas.append(cilindro("puno", 0.019, 0.17, (signo * (ancho / 2 - 0.09), 0, 0),
                               mat=goma, vertices=16))
        codo = cilindro("codo", 0.016, 0.16, (signo * ancho / 2, 0, -0.06), mat=acero, vertices=16)
        codo.rotation_euler = (0, math.radians(55 * signo), 0)
        piezas.append(codo)
    for p in piezas:
        p.parent = vacio
    return vacio


def asiento_jalon(alto=0.55, pos=(0, 0, 0)):
    """Asiento con rodillera del jalón al pecho."""
    tapiz = render.material_mate((0.045, 0.05, 0.06, 1.0), 0.65)
    acero = render.material_metal((0.28, 0.3, 0.34, 1.0), 0.4)
    vacio = bpy.data.objects.new("AsientoJalon", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [
        caja("asiento", (0.42, 0.40, 0.09), (0, 0, alto - 0.045), mat=tapiz),
        caja("soporte", (0.09, 0.09, alto - 0.09), (0, 0.1, (alto - 0.09) / 2), mat=acero),
        caja("barra-rodillas", (0.08, 0.08, 0.30), (0, -0.26, alto + 0.15), mat=acero),
        cilindro("rodillera", 0.058, 0.42, (0, -0.30, alto + 0.07), eje="X", mat=tapiz, vertices=20),
    ]
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def cuerda(largo=0.42):
    """Cuerda de polea con sus dos ramales y el tope de goma."""
    tela = render.material_mate((0.10, 0.11, 0.13, 1.0), 0.85)
    negro = render.material_mate(GOMA, 0.6)
    vacio = bpy.data.objects.new("Cuerda", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [caja("tope", (0.05, 0.05, 0.06), (0, 0, 0.03), mat=negro)]
    for signo in (1, -1):
        ramal = cilindro("ramal", 0.016, largo, (signo * 0.05, 0, -largo / 2), eje="Z",
                         mat=tela, vertices=12)
        ramal.rotation_euler = (0, math.radians(14 * signo), 0)
        piezas.append(ramal)
        piezas.append(caja("nudo", (0.045, 0.045, 0.05),
                           (signo * 0.10, 0, -largo + 0.02), mat=negro))
    for p in piezas:
        p.parent = vacio
    return vacio


def banco_inclinado(alto=0.48, grados=40, pos=(0, 0, 0)):
    """Banco inclinado: asiento más respaldo girado."""
    tapiz = render.material_mate((0.045, 0.05, 0.06, 1.0), 0.65)
    acero = render.material_metal((0.30, 0.32, 0.35, 1.0), 0.35)
    vacio = bpy.data.objects.new("BancoInclinado", None)
    bpy.context.collection.objects.link(vacio)
    # `grados` se mide desde la horizontal, como lo dicen los bancos.
    largo = 0.95
    g = math.radians(grados)
    piezas = [caja("asiento", (0.34, 0.44, 0.09), (0, -0.14, alto - 0.045), mat=tapiz)]
    respaldo = caja("respaldo", (0.34, largo, 0.09), (0, 0, 0), mat=tapiz)
    respaldo.rotation_euler = (g, 0, 0)
    respaldo.location = (0, 0.10 + largo / 2 * math.cos(g),
                         alto - 0.03 + largo / 2 * math.sin(g))
    piezas.append(respaldo)
    for signo in (1, -1):
        piezas.append(caja("pata", (0.26, 0.05, alto - 0.09),
                           (0, signo * 0.22, (alto - 0.09) / 2), mat=acero))
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def jaula_dominadas(alto=2.35, ancho=1.0, pos=(0, 0, 0)):
    """Dos postes con la barra de dominadas arriba y agarres neutros."""
    acero = render.material_metal((0.26, 0.28, 0.32, 1.0), 0.4)
    goma = render.material_mate(GOMA, 0.7)
    vacio = bpy.data.objects.new("Jaula", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [cilindro("barra", 0.021, ancho + 0.2, (0, 0, alto), mat=acero, vertices=24)]
    for signo in (1, -1):
        piezas.append(caja("poste", (0.08, 0.08, alto),
                           (signo * (ancho / 2 + 0.1), 0, alto / 2), mat=acero))
        piezas.append(caja("pie", (0.1, 0.7, 0.06),
                           (signo * (ancho / 2 + 0.1), 0, 0.03), mat=acero))
        # Los agarres neutros van perpendiculares a la barra.
        piezas.append(cilindro("neutro", 0.019, 0.26, (signo * 0.14, 0, alto - 0.015),
                               eje="Y", mat=goma, vertices=16))
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def banco_remo(alto=0.42, pos=(0, 0, 0)):
    """Banco bajo con reposapiés del remo en polea sentado."""
    tapiz = render.material_mate((0.045, 0.05, 0.06, 1.0), 0.65)
    acero = render.material_metal((0.28, 0.3, 0.34, 1.0), 0.4)
    vacio = bpy.data.objects.new("BancoRemo", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [
        caja("tabla", (0.34, 1.1, 0.08), (0, 0, alto - 0.04), mat=tapiz),
        caja("larguero", (0.12, 1.5, 0.1), (0, 0.1, 0.07), mat=acero),
    ]
    reposa = caja("reposapies", (0.46, 0.1, 0.34), (0, -0.78, 0.26), mat=acero)
    reposa.rotation_euler = (math.radians(-18), 0, 0)
    piezas.append(reposa)
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def asa_triangulo():
    """Asa en V del remo sentado."""
    acero = render.material_metal((0.4, 0.42, 0.46, 1.0), 0.3)
    goma = render.material_mate(GOMA, 0.6)
    vacio = bpy.data.objects.new("AsaV", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [cilindro("puno", 0.02, 0.30, (0, 0, -0.1), mat=goma, vertices=16)]
    for signo in (1, -1):
        brazo = cilindro("brazo", 0.015, 0.22, (signo * 0.07, 0, -0.02), eje="Z",
                         mat=acero, vertices=12)
        brazo.rotation_euler = (0, math.radians(38 * signo), 0)
        piezas.append(brazo)
    for p in piezas:
        p.parent = vacio
    return vacio


def plataforma_gemelo(alto=0.16, pos=(0, 0, 0)):
    """Escalón y almohadillas de hombro de la máquina de gemelo."""
    acero = render.material_metal((0.28, 0.3, 0.34, 1.0), 0.4)
    tapiz = render.material_mate((0.045, 0.05, 0.06, 1.0), 0.65)
    vacio = bpy.data.objects.new("Gemelo", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [
        caja("escalon", (0.7, 0.34, alto), (0, 0, alto / 2), mat=acero),
        caja("columna", (0.12, 0.12, 2.0), (0, 0.46, 1.0), mat=acero),
    ]
    for signo in (1, -1):
        piezas.append(cilindro("almohadilla", 0.075, 0.28,
                               (signo * 0.20, 0.10, 1.45), eje="Y", mat=tapiz, vertices=20))
        piezas.append(caja("brazo", (0.07, 0.34, 0.07), (signo * 0.20, 0.32, 1.45), mat=acero))
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def prensa(pos=(0, 0, 0)):
    """Prensa de 45 grados: respaldo tumbado, raíles y carro con discos.

    La versión sentada no se reconocía. Lo que dice «prensa» de un vistazo es
    el carro subiendo en diagonal con los discos puestos."""
    tapiz = render.material_mate((0.045, 0.05, 0.06, 1.0), 0.65)
    acero = render.material_metal((0.28, 0.3, 0.34, 1.0), 0.4)
    goma = render.material_mate(GOMA, 0.8)
    g = math.radians(45)
    vacio = bpy.data.objects.new("Prensa", None)
    bpy.context.collection.objects.link(vacio)

    asiento = caja("asiento", (0.46, 0.44, 0.10), (0, 0.30, 0.36), mat=tapiz)
    respaldo = caja("respaldo", (0.46, 0.92, 0.10), (0, 0.66, 0.66), mat=tapiz)
    respaldo.rotation_euler = (math.radians(42), 0, 0)
    piezas = [asiento, respaldo,
              caja("cuna", (0.5, 0.5, 0.34), (0, 0.5, 0.17), mat=acero)]
    # Solo el raíl del lado opuesto a la cámara: el de delante se cruzaba
    # por encima de la figura y no se entendía nada.
    for signo in (-1,):
        rail = caja("rail", (0.07, 1.95, 0.07), (0, -0.25, 0.78), mat=acero)
        rail.rotation_euler = (-g, 0, 0)
        rail.location = (signo * 0.47, -0.25, 0.78)
        piezas.append(rail)
        piezas.append(caja("pata", (0.12, 0.5, 0.10), (signo * 0.47, -1.3, 0.05), mat=acero))
    for p in piezas:
        p.parent = vacio

    # El carro va aparte: sube y baja por el raíl siguiendo a los pies.
    carro = bpy.data.objects.new("Carro", None)
    bpy.context.collection.objects.link(carro)
    partes = [caja("plataforma", (0.62, 0.09, 0.52), (0, 0, 0), mat=acero)]
    for signo in (1, -1):
        partes.append(cilindro("eje", 0.03, 0.34, (signo * 0.38, 0.16, 0),
                               eje="Y", mat=acero, vertices=12))
        for k in range(2):
            partes.append(cilindro("disco", 0.215 - 0.015 * k, 0.05,
                                   (signo * 0.38, 0.16 + 0.07 + 0.06 * k, 0),
                                   eje="Y", mat=goma, vertices=28))
    for p in partes:
        p.parent = carro
    carro.rotation_euler = (-g, 0, 0)
    carro.parent = vacio
    vacio.location = pos
    return vacio, carro


def banco_femoral(alto=0.58, pos=(0, 0, 0)):
    """Banco del curl femoral tumbado, con el rodillo de los tobillos."""
    tapiz = render.material_mate((0.045, 0.05, 0.06, 1.0), 0.65)
    acero = render.material_metal((0.28, 0.3, 0.34, 1.0), 0.4)
    vacio = bpy.data.objects.new("BancoFemoral", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [
        caja("camilla", (0.40, 1.25, 0.11), (0, 0.15, alto - 0.055), mat=tapiz),
        caja("pata", (0.3, 0.1, alto - 0.11), (0, 0.5, (alto - 0.11) / 2), mat=acero),
        caja("pata2", (0.3, 0.1, alto - 0.11), (0, -0.3, (alto - 0.11) / 2), mat=acero),
        caja("brazo", (0.07, 0.07, 0.42), (0, -0.52, alto - 0.18), mat=acero),
    ]
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def rodillo(nombre="Rodillo", largo=0.34, radio=0.065):
    tapiz = render.material_mate((0.05, 0.055, 0.07, 1.0), 0.7)
    acero = render.material_metal((0.3, 0.32, 0.36, 1.0), 0.4)
    vacio = bpy.data.objects.new(nombre, None)
    bpy.context.collection.objects.link(vacio)
    piezas = [cilindro("eje", 0.018, largo + 0.12, (0, 0, 0), mat=acero, vertices=16)]
    for signo in (1, -1):
        piezas.append(cilindro("almohadilla", radio, largo / 2 - 0.02,
                               (signo * (largo / 4 + 0.03), 0, 0), mat=tapiz, vertices=20))
    for p in piezas:
        p.parent = vacio
    return vacio


def maquina_pecho(alto_asiento=0.50, pos=(0, 0, 0)):
    """Máquina de pecho: asiento, respaldo y dos brazos con agarres."""
    tapiz = render.material_mate((0.045, 0.05, 0.06, 1.0), 0.65)
    acero = render.material_metal((0.28, 0.3, 0.34, 1.0), 0.4)
    vacio = bpy.data.objects.new("MaquinaPecho", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [
        caja("asiento", (0.42, 0.46, 0.10), (0, 0.0, alto_asiento - 0.05), mat=tapiz),
        caja("respaldo", (0.42, 0.12, 0.72), (0, 0.26, alto_asiento + 0.36), mat=tapiz),
        caja("columna", (0.16, 0.16, 1.5), (0, 0.42, 0.75), mat=acero),
        caja("base", (0.5, 1.4, 0.08), (0, 0.1, 0.04), mat=acero),
    ]
    for p in piezas:
        p.parent = vacio
    vacio.location = pos
    return vacio


def agarre_maquina(nombre):
    """Agarre vertical de máquina, con su brazo."""
    goma = render.material_mate(GOMA, 0.65)
    acero = render.material_metal((0.3, 0.32, 0.36, 1.0), 0.4)
    vacio = bpy.data.objects.new(nombre, None)
    bpy.context.collection.objects.link(vacio)
    piezas = [
        cilindro("puno", 0.021, 0.22, (0, 0, 0), eje="Z", mat=goma, vertices=16),
        caja("brazo", (0.05, 0.22, 0.05), (0, 0.13, -0.02), mat=acero),
    ]
    for p in piezas:
        p.parent = vacio
    return vacio


def rueda_abdominal():
    goma = render.material_mate(GOMA, 0.7)
    acero = render.material_metal((0.4, 0.42, 0.46, 1.0), 0.3)
    vacio = bpy.data.objects.new("Rueda", None)
    bpy.context.collection.objects.link(vacio)
    piezas = [
        cilindro("rueda", 0.095, 0.07, (0, 0, 0), eje="X", mat=goma, vertices=32),
        cilindro("eje", 0.016, 0.44, (0, 0, 0), mat=acero, vertices=16),
    ]
    for p in piezas:
        p.parent = vacio
    return vacio
