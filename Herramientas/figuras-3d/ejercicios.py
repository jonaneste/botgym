"""Cada ejercicio monta su escena y sabe posar la figura en cada instante.

`pose(f, t)` recibe t en [0, 1]: 0 es el inicio del movimiento y 1 el final
del recorrido. El vídeo va y vuelve, así que no hace falta describir la vuelta.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, math
from mathutils import Vector
import render, equipo


def suave(t):
    return t * t * (3 - 2 * t)


# --------------------------------------------------------------- sentadilla
class Sentadilla:
    clave = "sentadilla"
    nombre = "Sentadilla"
    camara = ((2.15, -2.35, 1.35), (0, 0.06, 0.98), 55)
    centro_luz = (0, 0, 1.05)
    centro_icono = (0, 0.06, 1.02)

    def montar(self, f):
        self.barra = equipo.barra()
        f.agarre("L", 0.9); f.agarre("R", 0.9)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.22, 0.0, 0.097)); f.mover("pie.R", (-0.22, 0.0, 0.097))
        f.girar_objetivo("pie.L", (0, 0, -11)); f.girar_objetivo("pie.R", (0, 0, 11))
        f.mover("rodilla.L", (0.40, -1.3, 0.45)); f.mover("rodilla.R", (-0.40, -1.3, 0.45))
        f.mover("codo.L", (0.85, 1.4, 0.25)); f.mover("codo.R", (-0.85, 1.4, 0.25))
        for h, g in (("spine05", 13), ("spine04", 9), ("spine03", 6)):
            f.girar_mundo(h, (g * s, 0, 0))
        f.girar_mundo("neck02", (-10 * s, 0, 0))
        f.cadera((0, 0.02 + 0.21 * s, -0.36 * s))
        bpy.context.view_layer.update()
        cuello = f.arm.matrix_world @ f.arm.pose.bones["neck01"].head
        self.barra.location = (0, cuello.y + 0.085, cuello.z - 0.055)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"mano.{lado}", (signo * 0.38, self.barra.location.y,
                                     self.barra.location.z - 0.015))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -70, 0))
        return [self.barra]


# -------------------------------------------------------------- press banca
class PressBanca:
    clave = "press-banca"
    nombre = "Press banca con barra"
    camara = ((2.05, -1.35, 1.45), (0, 0.85, 0.78), 52)
    centro_luz = (0, 0.9, 0.85)
    centro_icono = (0, 0.95, 0.78)

    def montar(self, f):
        self.alto_banco = 0.46
        equipo.banco(largo=1.45, alto=self.alto_banco, pos=(0, 1.00, 0))
        equipo.soportes(alto=1.22, separacion=0.50, pos=(0, 1.62, 0))
        self.barra = equipo.barra()
        # Tumbado boca arriba, cabeza hacia +Y, sobre el banco.
        f.orientar(rot=(-90, 0, 0), pos=(0, -0.18, self.alto_banco + 0.10))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        # Pies en el suelo, por delante del banco.
        f.mover("pie.L", (0.32, 0.42, 0.10)); f.mover("pie.R", (-0.32, 0.42, 0.10))
        f.girar_objetivo("pie.L", (82, 0, 0)); f.girar_objetivo("pie.R", (82, 0, 0))
        f.mover("rodilla.L", (0.5, 0.55, 1.7)); f.mover("rodilla.R", (-0.5, 0.55, 1.7))
        f.mover("codo.L", (1.35, 0.95, -0.1)); f.mover("codo.R", (-1.35, 0.95, -0.1))
        altura = 1.24 - 0.48 * s          # barra arriba -> al pecho
        self.barra.location = (0, 1.06, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"mano.{lado}", (signo * 0.42, 1.06, altura - 0.02))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
        return [self.barra]


# ----------------------------------------------- press militar con mancuernas
class PressMilitar:
    clave = "press-militar-mancuernas"
    nombre = "Press militar con mancuernas"
    camara = ((2.1, -2.8, 1.65), (0, 0.05, 1.18), 52)
    centro_luz = (0, 0, 1.25)
    centro_icono = (0, 0.05, 1.30)

    def montar(self, f):
        self.pesas = {lado: equipo.mancuerna(f"Mancuerna{lado}", kilos=16) for lado in "LR"}
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.17, 0.0, 0.097)); f.mover("pie.R", (-0.17, 0.0, 0.097))
        f.girar_objetivo("pie.L", (0, 0, -7)); f.girar_objetivo("pie.R", (0, 0, 7))
        f.mover("rodilla.L", (0.3, -1.2, 0.45)); f.mover("rodilla.R", (-0.3, -1.2, 0.45))
        f.cadera((0, 0, -0.01))
        f.girar_mundo("spine05", (-3, 0, 0))
        ancho = 0.40 - 0.16 * s
        altura = 1.44 + 0.50 * s
        adelante = -0.14 + 0.12 * s
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 1.3, 0.5 - 0.3 * s, 0.6 + 0.6 * s))
            f.mover(f"mano.{lado}", (signo * ancho, adelante, altura))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -72, 0))
        for lado in "LR":
            self.pesas[lado].location = f.palma(lado)
        return list(self.pesas.values())


# ------------------------------------------------------------ remo con barra
class RemoConBarra:
    clave = "remo-con-barra"
    nombre = "Remo con barra"
    camara = ((2.35, -2.3, 1.25), (0, 0.05, 0.85), 55)
    centro_luz = (0, 0, 0.95)
    centro_icono = (0, 0.05, 0.88)

    def montar(self, f):
        self.barra = equipo.barra(radio_disco=0.21)
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.19, 0.0, 0.097)); f.mover("pie.R", (-0.19, 0.0, 0.097))
        f.mover("rodilla.L", (0.3, -1.2, 0.4)); f.mover("rodilla.R", (-0.3, -1.2, 0.4))
        # La cadera atrás y el tronco casi horizontal: el remo se hace así, no
        # de pie, y es lo que distingue el dibujo de un curl.
        for h, g in (("spine05", 23), ("spine04", 18), ("spine03", 13), ("spine02", 8)):
            f.girar_mundo(h, (g, 0, 0))
        f.girar_mundo("neck02", (-32, 0, 0))
        f.cadera((0, 0.17, -0.10))
        bpy.context.view_layer.update()
        hombro = f.arm.matrix_world @ f.arm.pose.bones["spine01"].head
        altura = hombro.z - 0.60 + 0.40 * s
        self.barra.location = (0, hombro.y - 0.18 + 0.10 * s, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            # El codo sube hacia atrás conforme la barra llega al abdomen.
            f.mover(f"codo.{lado}", (signo * 0.95, 0.5 + 0.5 * s, 0.6 + 0.5 * s))
            f.mover(f"mano.{lado}", (signo * 0.34, self.barra.location.y, altura))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
        return [self.barra]


# ------------------------------------------------------- peso muerto rumano
class PesoMuertoRumano:
    clave = "peso-muerto-rumano"
    nombre = "Peso muerto rumano"
    camara = ((2.3, -2.5, 1.35), (0, 0.05, 0.95), 55)
    centro_luz = (0, 0, 1.0)
    centro_icono = (0, 0.05, 0.95)

    def montar(self, f):
        self.barra = equipo.barra()
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.17, 0.0, 0.097)); f.mover("pie.R", (-0.17, 0.0, 0.097))
        f.mover("rodilla.L", (0.3, -1.3, 0.4)); f.mover("rodilla.R", (-0.3, -1.3, 0.4))
        for h, g in (("spine05", 22 * s), ("spine04", 17 * s), ("spine03", 12 * s)):
            f.girar_mundo(h, (g, 0, 0))
        f.girar_mundo("neck02", (-26 * s, 0, 0))
        # La cadera va atrás, no abajo: lo que baja es la barra, por la bisagra.
        f.cadera((0, 0.20 * s, -0.05 * s))
        bpy.context.view_layer.update()
        hombro = f.arm.matrix_world @ f.arm.pose.bones["spine01"].head
        altura = 0.90 - 0.60 * s
        # La barra va pegada a la pierna, no colgando por delante.
        self.barra.location = (0, -0.13 - 0.03 * s, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 0.9, 1.3, 0.5))
            f.mover(f"mano.{lado}", (signo * 0.30, self.barra.location.y, altura))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
        return [self.barra]


# ----------------------------------------------------- elevaciones laterales
class ElevacionesLaterales:
    clave = "elevaciones-laterales"
    nombre = "Elevaciones laterales"
    camara = ((1.7, -3.0, 1.55), (0, 0.05, 1.12), 55)
    centro_luz = (0, 0, 1.2)
    centro_icono = (0, 0.05, 1.18)

    def montar(self, f):
        self.pesas = {lado: equipo.mancuerna(f"Mancuerna{lado}", kilos=8) for lado in "LR"}
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.16, 0.0, 0.097)); f.mover("pie.R", (-0.16, 0.0, 0.097))
        f.mover("rodilla.L", (0.3, -1.2, 0.45)); f.mover("rodilla.R", (-0.3, -1.2, 0.45))
        f.girar_mundo("spine04", (4, 0, 0))
        f.cadera((0, 0, -0.01))
        ancho = 0.26 + 0.52 * s
        altura = 0.80 + 0.60 * s
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 1.1, 0.9, 0.5 + 0.7 * s))
            f.mover(f"mano.{lado}", (signo * ancho, -0.10 - 0.02 * s, altura))
            f.girar_objetivo(f"mano.{lado}", (0, signo * (-80 + 70 * s), 0))
            self.pesas[lado].rotation_euler = (0, 0, math.radians(90))
        for lado in "LR":
            self.pesas[lado].location = f.palma(lado)
        return list(self.pesas.values())


# ------------------------------------------------------------------ plancha
class Plancha:
    clave = "plancha"
    nombre = "Plancha"
    camara = ((2.7, -1.6, 1.05), (0, 0.0, 0.34), 45)
    centro_luz = (0, 0, 0.5)
    centro_icono = (0, 0.0, 0.34)

    def montar(self, f):
        self.esterilla = equipo.caja("Esterilla", (0.70, 2.0, 0.025), (0, 0.2, 0.012),
                                     mat=render.material_mate((0.05, 0.055, 0.07, 1.0), 0.8))
        # Boca abajo, con la cabeza hacia -Y y el cuerpo a la altura del codo.
        f.orientar(rot=(86, 0, 0), pos=(0, 0.80, 0.30))
        f.agarre("L", 0.5); f.agarre("R", 0.5)

    def pose(self, f, t):
        # Una plancha no tiene recorrido: lo que se mueve es la respiración.
        s = math.sin(t * math.pi)
        f.mover("pie.L", (0.15, 0.97, 0.09)); f.mover("pie.R", (-0.15, 0.97, 0.09))
        f.girar_objetivo("pie.L", (-28, 0, 0)); f.girar_objetivo("pie.R", (-28, 0, 0))
        f.mover("rodilla.L", (0.3, 0.6, -1.2)); f.mover("rodilla.R", (-0.3, 0.6, -1.2))
        f.mover("mano.L", (0.22, -0.52, 0.06)); f.mover("mano.R", (-0.22, -0.52, 0.06))
        f.girar_objetivo("mano.L", (-90, 0, 0)); f.girar_objetivo("mano.R", (-90, 0, 0))
        f.mover("codo.L", (0.6, -0.2, 1.4)); f.mover("codo.R", (-0.6, -0.2, 1.4))
        f.girar_mundo("neck02", (-6, 0, 0))
        f.cadera((0, 0.80, 0.30 + 0.012 * s))
        return []


# ------------------------------------------------------------ jalón al pecho
class JalonAlPecho:
    clave = "jalon-al-pecho"
    nombre = "Jalón al pecho"
    camara = ((2.3, -2.6, 1.70), (0, -0.15, 1.15), 52)
    centro_luz = (0, -0.1, 1.2)
    centro_icono = (0, -0.15, 1.25)

    ALTO_TORRE = 2.3
    ALTO_ASIENTO = 0.55

    def montar(self, f):
        equipo.torre_poleas(alto=self.ALTO_TORRE, pos=(0, 0.55, 0))
        equipo.asiento_jalon(alto=self.ALTO_ASIENTO, pos=(0, 0.0, 0))
        self.barra = equipo.barra_jalon()
        self.cable = equipo.cable()
        self.polea = Vector((0, 0.29, self.ALTO_TORRE - 0.08))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        # Sentado: los pies delante y la cadera a la altura del asiento.
        f.mover("pie.L", (0.19, -0.50, 0.097)); f.mover("pie.R", (-0.19, -0.50, 0.097))
        f.mover("rodilla.L", (0.4, -1.4, 0.6)); f.mover("rodilla.R", (-0.4, -1.4, 0.6))
        # La cadera baja hasta apoyarse en el asiento.
        f.cadera((0, 0.02, -(0.99 - self.ALTO_ASIENTO - 0.06)))
        f.girar_mundo("spine05", (-8 - 4 * s, 0, 0))
        f.girar_mundo("neck02", (-6 * s, 0, 0))
        altura = 1.92 - 0.57 * s
        self.barra.location = (0, 0.12, altura)
        equipo.tensar(self.cable, self.polea, (0, 0.12, altura))
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 1.15, 0.9, 1.1 - 0.5 * s))
            f.mover(f"mano.{lado}", (signo * 0.49, 0.12, altura - 0.01))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
        return [self.barra]


# ----------------------------------------------------------------- face pull
class FacePull:
    clave = "face-pull"
    nombre = "Face pull"
    camara = ((2.5, -1.2, 1.75), (0, -0.25, 1.25), 50)
    centro_luz = (0, -0.2, 1.3)
    centro_icono = (0, -0.25, 1.35)

    ALTO_TORRE = 2.3

    def montar(self, f):
        equipo.torre_poleas(alto=self.ALTO_TORRE, pos=(0, -1.45, 0))
        self.cuerda = equipo.cuerda()
        self.cable = equipo.cable()
        self.polea = Vector((0, -1.19, self.ALTO_TORRE - 0.08))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.18, 0.0, 0.097)); f.mover("pie.R", (-0.18, -0.12, 0.097))
        f.mover("rodilla.L", (0.3, -1.2, 0.45)); f.mover("rodilla.R", (-0.3, -1.2, 0.45))
        f.girar_mundo("spine05", (-4, 0, 0))
        f.cadera((0, 0, -0.02))
        # La cuerda llega a la cara y los codos quedan altos y abiertos.
        avance = -0.72 + 0.48 * s
        altura = 1.46 + 0.06 * s
        self.cuerda.location = (0, avance, altura)
        equipo.tensar(self.cable, self.polea, (0, avance, altura + 0.03))
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * (0.9 + 0.7 * s), 0.2 + 0.9 * s, 1.25 + 0.2 * s))
            f.mover(f"mano.{lado}", (signo * (0.13 + 0.17 * s), avance + 0.02, altura - 0.03))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
        return [self.cuerda]


# -------------------------------------------------------------- pallof press
class PallofPress:
    clave = "pallof-press"
    nombre = "Pallof press"
    camara = ((2.4, -2.3, 1.55), (0.05, 0.0, 1.05), 52)
    centro_luz = (0, 0, 1.1)
    centro_icono = (0.05, 0.0, 1.15)

    ALTO_TORRE = 2.3

    def montar(self, f):
        # La torre queda al costado: lo que se resiste es el giro.
        equipo.torre_poleas(alto=self.ALTO_TORRE, pos=(-1.35, 0.1, 0))
        self.asa = equipo.caja("Asa", (0.10, 0.05, 0.05), (0, 0, 0),
                               mat=render.material_metal((0.4, 0.42, 0.45, 1.0), 0.3))
        self.cable = equipo.cable()
        self.polea = Vector((-1.35, -0.16, 1.22))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.24, 0.0, 0.097)); f.mover("pie.R", (-0.24, 0.0, 0.097))
        f.mover("rodilla.L", (0.4, -1.2, 0.4)); f.mover("rodilla.R", (-0.4, -1.2, 0.4))
        f.cadera((0, 0, -0.06))
        f.girar_mundo("spine04", (2, 0, 0))
        # Las manos salen juntas del pecho hacia delante.
        avance = -0.12 - 0.46 * s
        altura = 1.22
        self.asa.location = (0, avance, altura)
        equipo.tensar(self.cable, self.polea, (-0.06, avance, altura))
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 1.0, 0.7 - 0.4 * s, 0.75))
            f.mover(f"mano.{lado}", (signo * 0.055, avance, altura))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -88, 0))
        return [self.asa]


# ------------------------------------------- press inclinado con mancuernas
class PressInclinado:
    clave = "press-inclinado-mancuernas"
    nombre = "Press inclinado con mancuernas"
    camara = ((2.3, -2.2, 1.70), (0, -0.05, 1.05), 52)
    centro_luz = (0, 0, 1.1)
    centro_icono = (0, -0.05, 1.10)

    GRADOS = 55

    def montar(self, f):
        equipo.banco_inclinado(alto=0.48, grados=self.GRADOS, pos=(0, -0.10, 0))
        self.pesas = {lado: equipo.mancuerna(f"Mancuerna{lado}", kilos=18) for lado in "LR"}
        # Tumbado hacia atrás sobre el respaldo, la cabeza hacia +Y.
        f.orientar(rot=(-(90 - self.GRADOS), 0, 0), cadera_en=(0, -0.10, 0.54))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.30, -0.70, 0.10)); f.mover("pie.R", (-0.30, -0.70, 0.10))
        f.girar_objetivo("pie.L", (70, 0, 0)); f.girar_objetivo("pie.R", (70, 0, 0))
        f.mover("rodilla.L", (0.5, -1.1, 1.0)); f.mover("rodilla.R", (-0.5, -1.1, 1.0))
        ancho = 0.44 - 0.13 * s
        altura = 1.18 + 0.36 * s
        avance = -0.24 - 0.06 * s
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 1.4, 0.55, 0.45 + 0.5 * s))
            f.mover(f"mano.{lado}", (signo * ancho, avance, altura))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
        for lado in "LR":
            self.pesas[lado].location = f.palma(lado)
        return list(self.pesas.values())


# ----------------------------------------------------------- curl con barra
class CurlConBarra:
    clave = "curl-con-barra"
    nombre = "Curl con barra"
    camara = ((1.9, -2.7, 1.45), (0, 0.0, 1.05), 55)
    centro_luz = (0, 0, 1.1)
    centro_icono = (0, 0, 1.10)

    def montar(self, f):
        self.barra = equipo.barra(discos=1, radio_disco=0.16)
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.17, 0.0, 0.097)); f.mover("pie.R", (-0.17, 0.0, 0.097))
        f.mover("rodilla.L", (0.3, -1.2, 0.45)); f.mover("rodilla.R", (-0.3, -1.2, 0.45))
        f.cadera((0, 0, -0.01))
        # Los codos se quedan clavados al costado y solo sube la barra.
        altura = 0.78 + 0.52 * s
        avance = -0.24 - 0.08 * s
        self.barra.location = (0, avance, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 0.62, 0.55, 0.75))
            f.mover(f"mano.{lado}", (signo * 0.23, avance, altura))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
        return [self.barra]


# -------------------------------------------------------------- curl martillo
class CurlMartillo:
    clave = "curl-martillo"
    nombre = "Curl martillo"
    camara = ((1.9, -2.7, 1.45), (0, 0.0, 1.05), 55)
    centro_luz = (0, 0, 1.1)
    centro_icono = (0, 0, 1.10)

    def montar(self, f):
        self.pesas = {lado: equipo.mancuerna(f"Mancuerna{lado}", kilos=14) for lado in "LR"}
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.17, 0.0, 0.097)); f.mover("pie.R", (-0.17, 0.0, 0.097))
        f.mover("rodilla.L", (0.3, -1.2, 0.45)); f.mover("rodilla.R", (-0.3, -1.2, 0.45))
        f.cadera((0, 0, -0.01))
        # Alterna: sube una mano y la otra espera, que es como se hace.
        for lado, signo, desfase in (("L", 1, 0.0), ("R", -1, 0.45)):
            u = min(max((t - desfase) / 0.55, 0.0), 1.0)
            sl = suave(u)
            altura = 0.76 + 0.50 * sl
            f.mover(f"codo.{lado}", (signo * 0.6, 0.5, 0.72))
            f.mover(f"mano.{lado}", (signo * (0.22 - 0.04 * sl), -0.20 - 0.08 * sl, altura))
            # El agarre neutro es lo que distingue el martillo del curl normal.
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            self.pesas[lado].rotation_euler = (0, 0, math.radians(90))
        for lado in "LR":
            self.pesas[lado].location = f.palma(lado)
        return list(self.pesas.values())


# ------------------------------------------------------------------ pájaros
class Pajaros:
    clave = "pajaros"
    nombre = "Pájaros"
    camara = ((2.3, -2.4, 1.35), (0, 0.05, 0.9), 55)
    centro_luz = (0, 0, 1.0)
    centro_icono = (0, 0.05, 0.95)

    def montar(self, f):
        self.pesas = {lado: equipo.mancuerna(f"Mancuerna{lado}", kilos=8) for lado in "LR"}
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.18, 0.0, 0.097)); f.mover("pie.R", (-0.18, 0.0, 0.097))
        f.mover("rodilla.L", (0.3, -1.2, 0.4)); f.mover("rodilla.R", (-0.3, -1.2, 0.4))
        for h, g in (("spine05", 24), ("spine04", 18), ("spine03", 12)):
            f.girar_mundo(h, (g, 0, 0))
        f.girar_mundo("neck02", (-30, 0, 0))
        f.cadera((0, 0.18, -0.10))
        bpy.context.view_layer.update()
        hombro = f.arm.matrix_world @ f.arm.pose.bones["spine01"].head
        ancho = 0.22 + 0.52 * s
        altura = hombro.z - 0.52 + 0.42 * s
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 1.2, 0.8, 1.2 + 0.3 * s))
            f.mover(f"mano.{lado}", (signo * ancho, hombro.y - 0.18 + 0.1 * s, altura))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            self.pesas[lado].rotation_euler = (0, 0, math.radians(90))
        for lado in "LR":
            self.pesas[lado].location = f.palma(lado)
        return list(self.pesas.values())


# --------------------------------------------------------------- peso muerto
class PesoMuerto:
    clave = "peso-muerto"
    nombre = "Peso muerto"
    camara = ((2.4, -2.5, 1.35), (0, 0.0, 0.85), 55)
    centro_luz = (0, 0, 0.95)
    centro_icono = (0, 0.0, 0.90)

    def montar(self, f):
        self.barra = equipo.barra()
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        """t = 0 abajo, con la barra en el suelo; t = 1 de pie."""
        s = suave(t)
        f.mover("pie.L", (0.19, 0.0, 0.097)); f.mover("pie.R", (-0.19, 0.0, 0.097))
        f.mover("rodilla.L", (0.34, -1.3, 0.45)); f.mover("rodilla.R", (-0.34, -1.3, 0.45))
        for h, g in (("spine05", 24), ("spine04", 17), ("spine03", 11)):
            f.girar_mundo(h, (g * (1 - s), 0, 0))
        f.girar_mundo("neck02", (-24 * (1 - s), 0, 0))
        f.cadera((0, 0.16 * (1 - s), -0.26 * (1 - s)))
        altura = 0.245 + 0.69 * s          # del suelo (disco de 45) a la cadera
        self.barra.location = (0, -0.14, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 0.95, 1.2, 0.5))
            f.mover(f"mano.{lado}", (signo * 0.30, -0.14, altura))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
        return [self.barra]


# ---------------------------------------------------------------- dominadas
class Dominadas:
    clave = "dominadas-neutro"
    nombre = "Dominadas agarre neutro"
    camara = ((2.3, -2.7, 1.95), (0, 0.0, 1.45), 50)
    centro_luz = (0, 0, 1.6)
    centro_icono = (0, 0.0, 1.55)

    ALTO = 2.30

    def montar(self, f):
        equipo.jaula_dominadas(alto=self.ALTO, pos=(0, 0.1, 0))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        """t = 0 colgado, t = 1 con la barbilla arriba."""
        s = suave(t)
        # Las manos se quedan en la barra y lo que sube es el cuerpo entero.
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"mano.{lado}", (signo * 0.14, 0.10, self.ALTO - 0.05))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.mover(f"codo.{lado}", (signo * 1.0, -0.9, 1.0))
        f.cadera((0, -0.02, 0.50 + 0.37 * s))
        f.mover("pie.L", (0.16, 0.42, 0.62 + 0.37 * s))
        f.mover("pie.R", (-0.16, 0.42, 0.62 + 0.37 * s))
        f.girar_objetivo("pie.L", (-35, 0, 0)); f.girar_objetivo("pie.R", (-35, 0, 0))
        f.mover("rodilla.L", (0.4, -1.0, 0.9)); f.mover("rodilla.R", (-0.4, -1.0, 0.9))
        f.girar_mundo("spine05", (-6 * s, 0, 0))
        return []


# ------------------------------------------------------- remo en polea sentado
class RemoEnPolea:
    clave = "remo-en-polea-sentado"
    nombre = "Remo en polea sentado"
    camara = ((2.5, -1.9, 1.35), (0, -0.1, 0.72), 50)
    centro_luz = (0, 0, 0.8)
    centro_icono = (0, -0.1, 0.78)

    ALTO_BANCO = 0.42

    def montar(self, f):
        equipo.banco_remo(alto=self.ALTO_BANCO, pos=(0, 0.25, 0))
        equipo.torre_poleas(alto=1.0, pos=(0, -1.35, 0))
        self.asa = equipo.asa_triangulo()
        self.cable = equipo.cable()
        self.polea = Vector((0, -1.14, 0.42))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.17, -0.80, 0.30)); f.mover("pie.R", (-0.17, -0.80, 0.30))
        f.girar_objetivo("pie.L", (-16, 0, 0)); f.girar_objetivo("pie.R", (-16, 0, 0))
        f.mover("rodilla.L", (0.45, -1.3, 1.1)); f.mover("rodilla.R", (-0.45, -1.3, 1.1))
        f.cadera((0, 0.16, -(0.99 - self.ALTO_BANCO - 0.05)))
        # El tronco va casi vertical y se echa un poco atrás al tirar.
        for h, g in (("spine05", 12 - 16 * s), ("spine04", 6 - 8 * s)):
            f.girar_mundo(h, (g, 0, 0))
        bpy.context.view_layer.update()
        hombro = f.arm.matrix_world @ f.arm.pose.bones["spine01"].head
        avance = -0.62 + 0.42 * s
        altura = 0.78
        self.asa.location = (0, avance, altura + 0.08)
        equipo.tensar(self.cable, self.polea, (0, avance - 0.06, altura + 0.02))
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * (0.75 - 0.35 * s), 0.1 + 0.9 * s, 0.6))
            f.mover(f"mano.{lado}", (signo * 0.06, avance, altura))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
        return [self.asa]


# ------------------------------------------------------------ gemelo de pie
class GemeloDePie:
    clave = "gemelo-de-pie"
    nombre = "Gemelo de pie"
    camara = ((2.2, -2.6, 1.55), (0, 0.05, 1.05), 52)
    centro_luz = (0, 0, 1.15)
    centro_icono = (0, 0.05, 1.10)

    ALTO = 0.16

    def montar(self, f):
        equipo.plataforma_gemelo(alto=self.ALTO, pos=(0, 0.02, 0))
        f.agarre("L", 0.4); f.agarre("R", 0.4)

    def pose(self, f, t):
        """El talón baja por fuera del escalón y luego sube de puntillas."""
        s = suave(t)
        altura = self.ALTO + 0.02 + 0.11 * s
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"pie.{lado}", (signo * 0.17, -0.10, altura))
            # El pie se va poniendo de puntillas conforme sube.
            f.girar_objetivo(f"pie.{lado}", (26 * s, 0, 0))
            f.mover(f"rodilla.{lado}", (signo * 0.3, -1.2, 0.5))
            f.mover(f"codo.{lado}", (signo * 0.9, 0.8, 0.8))
            f.mover(f"mano.{lado}", (signo * 0.28, 0.12, 1.30 + 0.09 * s))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
        f.cadera((0, 0, altura - self.ALTO - 0.02 + 0.03))
        return []


TODOS = {c.clave: c for c in (
    Sentadilla, PressBanca, PressMilitar,
    RemoConBarra, PesoMuertoRumano, ElevacionesLaterales, Plancha,
    JalonAlPecho, FacePull, PallofPress, PressInclinado,
    CurlConBarra, CurlMartillo, Pajaros, PesoMuerto,
    Dominadas, RemoEnPolea, GemeloDePie,
)}
