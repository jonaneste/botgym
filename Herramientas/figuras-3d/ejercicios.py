"""Cada ejercicio monta su escena y sabe posar la figura en cada instante.

`pose(f, t)` recibe t en [0, 1]: 0 es el inicio del movimiento y 1 el final
del recorrido. El vídeo va y vuelve, así que no hace falta describir la vuelta.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, math
from mathutils import Vector, Euler
import render, equipo


def suave(t):
    return t * t * (3 - 2 * t)


# --------------------------------------------------------------- sentadilla
class Sentadilla:
    clave = "sentadilla"
    nombre = "Sentadilla"
    camara = ((2.5, -2.75, 1.45), (0, 0.06, 0.92), 46)
    centro_luz = (0, 0, 1.05)
    centro_icono = (0, 0.06, 0.98)

    def montar(self, f):
        self.barra = equipo.barra()
        f.agarre("L", 0.9); f.agarre("R", 0.9)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.22, 0.0, 0.097)); f.mover("pie.R", (-0.22, 0.0, 0.097))
        f.girar_objetivo("pie.L", (0, 0, -11)); f.girar_objetivo("pie.R", (0, 0, 11))
        f.mover("rodilla.L", (0.40, -1.3, 0.45)); f.mover("rodilla.R", (-0.40, -1.3, 0.45))
        f.mover("codo.L", (0.85, 1.4, 0.25)); f.mover("codo.R", (-0.85, 1.4, 0.25))
        for h, g in (("spine05", 17), ("spine04", 12), ("spine03", 8)):
            f.girar_mundo(h, (g * s, 0, 0))
        f.girar_mundo("neck02", (-14 * s, 0, 0))
        # Hasta el paralelo: medio metro de bajada. Con menos parecía que la
        # figura solo doblaba un poco las rodillas.
        f.cadera((0, 0.03 + 0.26 * s, -0.50 * s))
        bpy.context.view_layer.update()
        cuello = f.arm.matrix_world @ f.arm.pose.bones["neck01"].head
        # La barra va sobre el trapecio, así que el hueco donde se apoya gira
        # con el tronco. Sumado en el mundo se le iba al pecho al inclinarse.
        inclinacion = math.radians(37 * s)
        detras = Euler((inclinacion, 0, 0)).to_matrix() @ Vector((0, 0.085, -0.055))
        self.barra.location = cuello + detras
        for lado, signo in (("L", 1), ("R", -1)):
            f.girar_objetivo(f"mano.{lado}", (0, signo * -70, 0))
            f.agarrar(lado, (signo * 0.38, self.barra.location.y,
                             self.barra.location.z - 0.01))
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
        self.barra = equipo.barra(discos=2, radio_disco=0.20)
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
        altura = 1.14 - 0.44 * s          # brazos estirados -> barra al pecho
        self.barra.location = (0, 1.06, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
            f.agarrar(lado, (signo * 0.42, 1.06, altura - 0.02))
        # La barra se cuelga de los puños ya resueltos: pedirle una altura
        # fija la deja flotando en cuanto el brazo no llega hasta ahí.
        izq, der = f.puno("L"), f.puno("R")
        self.barra.location = (izq + der) / 2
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
            f.girar_objetivo(f"mano.{lado}", (0, signo * -72, 0))
            f.agarrar(lado, (signo * ancho, adelante, altura))
        for lado in "LR":
            self.pesas[lado].location = f.puno(lado)
        return list(self.pesas.values())


# ------------------------------------------------------------ remo con barra
class RemoConBarra:
    clave = "remo-con-barra"
    nombre = "Remo con barra"
    camara = ((2.35, -2.3, 1.25), (0, 0.05, 0.85), 55)
    centro_luz = (0, 0, 0.95)
    centro_icono = (0, 0.05, 0.88)

    def montar(self, f):
        self.barra = equipo.barra(discos=1, radio_disco=0.18)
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
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
            f.agarrar(lado, (signo * 0.34, self.barra.location.y, altura))
        # La barra se cuelga de los puños ya resueltos: pedirle una altura
        # fija la deja flotando en cuanto el brazo no llega hasta ahí.
        izq, der = f.puno("L"), f.puno("R")
        self.barra.location = (izq + der) / 2
        return [self.barra]


# ------------------------------------------------------- peso muerto rumano
class PesoMuertoRumano:
    clave = "peso-muerto-rumano"
    nombre = "Peso muerto rumano"
    camara = ((2.3, -2.5, 1.35), (0, 0.05, 0.95), 55)
    centro_luz = (0, 0, 1.0)
    centro_icono = (0, 0.05, 0.95)

    def montar(self, f):
        self.barra = equipo.barra(discos=2, radio_disco=0.20)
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
        # La barra cuelga de los hombros: si se le pone una altura fija, al
        # bajar el tronco los brazos ya no llegan y se queda suelta.
        altura = hombro.z - 0.70
        # La barra va pegada a la pierna, no colgando por delante.
        self.barra.location = (0, -0.13 - 0.03 * s, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 0.9, 1.3, 0.5))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
            f.agarrar(lado, (signo * 0.30, self.barra.location.y, altura))
        # La barra se cuelga de los puños ya resueltos: pedirle una altura
        # fija la deja flotando en cuanto el brazo no llega hasta ahí.
        izq, der = f.puno("L"), f.puno("R")
        self.barra.location = (izq + der) / 2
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
            f.girar_objetivo(f"mano.{lado}", (0, signo * (-80 + 70 * s), 0))
            f.agarrar(lado, (signo * ancho, -0.10 - 0.02 * s, altura))
            self.pesas[lado].rotation_euler = (0, 0, math.radians(90))
        for lado in "LR":
            self.pesas[lado].location = f.puno(lado)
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
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 1.15, 0.9, 1.1 - 0.5 * s))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
            f.agarrar(lado, (signo * 0.49, 0.12, altura - 0.01))
        # La barra cuelga del cable, así que va donde hayan quedado los puños.
        izq, der = f.puno("L"), f.puno("R")
        self.barra.location = (izq + der) / 2
        equipo.tensar(self.cable, self.polea, self.barra.location)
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
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
            f.agarrar(lado, (signo * (0.13 + 0.17 * s), avance + 0.02, altura - 0.03))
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
            f.girar_objetivo(f"mano.{lado}", (0, signo * -88, 0))
            f.agarrar(lado, (signo * 0.055, avance, altura))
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
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
            f.agarrar(lado, (signo * ancho, avance, altura))
        for lado in "LR":
            self.pesas[lado].location = f.puno(lado)
        return list(self.pesas.values())


# ----------------------------------------------------------- curl con barra
class CurlConBarra:
    clave = "curl-con-barra"
    nombre = "Curl con barra"
    camara = ((1.9, -2.7, 1.45), (0, 0.0, 1.05), 55)
    centro_luz = (0, 0, 1.1)
    centro_icono = (0, 0, 1.10)

    def montar(self, f):
        self.barra = equipo.barra(discos=1, radio_disco=0.115)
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
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
            f.agarrar(lado, (signo * 0.23, avance, altura))
        # La barra se cuelga de los puños ya resueltos: pedirle una altura
        # fija la deja flotando en cuanto el brazo no llega hasta ahí.
        izq, der = f.puno("L"), f.puno("R")
        self.barra.location = (izq + der) / 2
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
            f.agarrar(lado, (signo * (0.22 - 0.04 * sl), -0.20 - 0.08 * sl, altura))
            # El agarre neutro es lo que distingue el martillo del curl normal.
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            self.pesas[lado].rotation_euler = (0, 0, math.radians(90))
        for lado in "LR":
            self.pesas[lado].location = f.puno(lado)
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
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.agarrar(lado, (signo * ancho, hombro.y - 0.18 + 0.1 * s, altura))
            self.pesas[lado].rotation_euler = (0, 0, math.radians(90))
        for lado in "LR":
            self.pesas[lado].location = f.puno(lado)
        return list(self.pesas.values())


# --------------------------------------------------------------- peso muerto
class PesoMuerto:
    clave = "peso-muerto"
    nombre = "Peso muerto"
    camara = ((2.6, -2.8, 1.40), (0, 0.0, 0.80), 46)
    centro_luz = (0, 0, 0.95)
    centro_icono = (0, 0.0, 0.85)

    def montar(self, f):
        self.barra = equipo.barra()
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        """t = 0 abajo, con la barra en el suelo; t = 1 de pie."""
        s = suave(t)
        f.mover("pie.L", (0.19, 0.0, 0.097)); f.mover("pie.R", (-0.19, 0.0, 0.097))
        f.mover("rodilla.L", (0.34, -1.3, 0.45)); f.mover("rodilla.R", (-0.34, -1.3, 0.45))
        # Los hombros tienen que bajar hasta encima de la barra: con medio
        # giro de tronco los brazos no llegaban y una mano quedaba en el aire.
        for h, g in (("spine05", 30), ("spine04", 24), ("spine03", 16)):
            f.girar_mundo(h, (g * (1 - s), 0, 0))
        f.girar_mundo("neck02", (-32 * (1 - s), 0, 0))
        f.cadera((0, 0.24 * (1 - s), -0.38 * (1 - s)))
        altura = 0.235 + 0.60 * s          # del suelo (disco de 25) a la cadera
        self.barra.location = (0, -0.14, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 0.95, 1.2, 0.5))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
            f.agarrar(lado, (signo * 0.30, -0.14, altura))
        return [self.barra]


# ---------------------------------------------------------------- dominadas
class Dominadas:
    clave = "dominadas-neutro"
    nombre = "Dominadas agarre neutro"
    camara = ((2.5, -3.0, 2.00), (0, 0.0, 1.55), 40)
    centro_luz = (0, 0, 1.6)
    centro_icono = (0, 0.0, 1.60)

    ALTO = 2.30

    def montar(self, f):
        equipo.jaula_dominadas(alto=self.ALTO, pos=(0, 0.1, 0))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        """t = 0 colgado, t = 1 con la barbilla arriba."""
        s = suave(t)
        # Las manos se quedan en la barra y lo que sube es el cuerpo entero.
        for lado, signo in (("L", 1), ("R", -1)):
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.agarrar(lado, (signo * 0.14, 0.10, self.ALTO - 0.05))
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
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.agarrar(lado, (signo * 0.06, avance, altura))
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


# ------------------------------------------------------------------- prensa
class Prensa:
    clave = "prensa"
    nombre = "Prensa"
    camara = ((3.4, -0.9, 1.35), (0, -0.10, 0.78), 46)
    centro_luz = (0, -0.1, 0.9)
    centro_icono = (0, -0.10, 0.80)

    # Dirección del raíl: 45 grados hacia delante y hacia arriba.
    RAIL = Vector((0, -math.sqrt(0.5), math.sqrt(0.5)))
    CADERA = Vector((0, 0.34, 0.47))

    def montar(self, f):
        _, self.carro = equipo.prensa()
        f.orientar(rot=(-46, 0, 0), cadera_en=tuple(self.CADERA))
        f.agarre("L", 0.8); f.agarre("R", 0.8)

    def pose(self, f, t):
        """t = 0 con las rodillas dobladas, t = 1 con las piernas estiradas."""
        s = suave(t)
        recorrido = 0.60 + 0.33 * s
        pies = self.CADERA + self.RAIL * recorrido
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"pie.{lado}", (signo * 0.17, pies.y, pies.z))
            f.girar_objetivo(f"pie.{lado}", (-50, 0, 0))
            f.mover(f"rodilla.{lado}", (signo * 1.0, -0.6, 1.9))
            # Las manos van a los asideros del asiento.
            f.mover(f"mano.{lado}", (signo * 0.33, 0.42, 0.44))
            f.girar_objetivo(f"mano.{lado}", (0, signo * -80, 0))
            f.mover(f"codo.{lado}", (signo * 1.1, 0.9, 0.5))
        # El carro acompaña a los pies: la plataforma es la que se mueve.
        self.carro.location = pies + self.RAIL * 0.06
        return []


# ------------------------------------------------------------- curl femoral
class CurlFemoral:
    clave = "curl-femoral"
    nombre = "Curl femoral"
    camara = ((2.5, -1.6, 1.35), (0, 0.30, 0.70), 48)
    centro_luz = (0, 0.3, 0.8)
    centro_icono = (0, 0.30, 0.72)

    ALTO = 0.60

    def montar(self, f):
        equipo.banco_femoral(alto=self.ALTO, pos=(0, 0.15, 0))
        self.rodillo = equipo.rodillo()
        f.orientar(rot=(88, 0, 0), cadera_en=(0, 0.44, self.ALTO + 0.10))
        f.agarre("L", 0.9); f.agarre("R", 0.9)

    def pose(self, f, t):
        """Tumbado boca abajo: los talones suben hacia el culo."""
        s = suave(t)
        # La cabeza queda hacia -Y, así que las piernas salen hacia +Y: el
        # tobillo sube describiendo un arco alrededor de la rodilla.
        angulo = math.radians(6 + 82 * s)
        rodilla_y, rodilla_z = 0.86, self.ALTO + 0.08
        largo = 0.44
        pie_y = rodilla_y + largo * math.cos(angulo)
        pie_z = rodilla_z + largo * math.sin(angulo)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"pie.{lado}", (signo * 0.13, pie_y, pie_z))
            f.girar_objetivo(f"pie.{lado}", (-20 - 40 * s, 0, 0))
            f.mover(f"rodilla.{lado}", (signo * 0.3, 1.4, rodilla_z - 0.9))
            # Las manos agarran los asideros de delante de la camilla.
            f.mover(f"mano.{lado}", (signo * 0.26, -0.62, self.ALTO - 0.06))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.mover(f"codo.{lado}", (signo * 0.9, -0.5, self.ALTO + 0.6))
        self.rodillo.location = (0, pie_y + 0.05, pie_z - 0.02)
        return [self.rodillo]


# -------------------------------------------------- extensión de cuádriceps
class ExtensionCuadriceps:
    clave = "extension-cuadriceps"
    nombre = "Extensión de cuádriceps"
    camara = ((2.4, -2.1, 1.40), (0, -0.15, 0.75), 50)
    centro_luz = (0, -0.1, 0.9)
    centro_icono = (0, -0.15, 0.80)

    ALTO = 0.52

    def montar(self, f):
        equipo.maquina_pecho(alto_asiento=self.ALTO, pos=(0, 0.12, 0))
        self.rodillo = equipo.rodillo()
        f.agarre("L", 0.8); f.agarre("R", 0.8)

    def pose(self, f, t):
        """Sentado: la pierna pasa de colgar a quedarse recta."""
        s = suave(t)
        f.cadera((0, 0.08, -(0.99 - self.ALTO - 0.06)))
        f.girar_mundo("spine05", (-6, 0, 0))
        # La espinilla pasa de colgar (0°) a quedarse horizontal (90°).
        angulo = math.radians(88 * s)
        rodilla_y, rodilla_z = -0.26, self.ALTO + 0.02
        largo = 0.45
        pie_y = rodilla_y - largo * math.sin(angulo)
        pie_z = rodilla_z - largo * math.cos(angulo)
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"pie.{lado}", (signo * 0.14, pie_y, pie_z))
            f.girar_objetivo(f"pie.{lado}", (20 - 50 * s, 0, 0))
            f.mover(f"rodilla.{lado}", (signo * 0.4, -1.6, 0.9))
            f.mover(f"mano.{lado}", (signo * 0.28, 0.14, self.ALTO + 0.08))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.mover(f"codo.{lado}", (signo * 1.0, 0.9, 0.6))
        self.rodillo.location = (0, pie_y - 0.03, pie_z + 0.04)
        return [self.rodillo]


# --------------------------------------------------------- máquina de pecho
class MaquinaPecho:
    clave = "maquina-de-pecho"
    nombre = "Máquina de pecho"
    camara = ((2.4, -2.2, 1.55), (0, 0.0, 1.0), 50)
    centro_luz = (0, 0, 1.1)
    centro_icono = (0, 0.0, 1.05)

    ALTO = 0.50

    def montar(self, f):
        equipo.maquina_pecho(alto_asiento=self.ALTO, pos=(0, 0.12, 0))
        self.agarres = {lado: equipo.agarre_maquina(f"Agarre{lado}") for lado in "LR"}
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.22, -0.46, 0.097)); f.mover("pie.R", (-0.22, -0.46, 0.097))
        f.mover("rodilla.L", (0.45, -1.4, 0.6)); f.mover("rodilla.R", (-0.45, -1.4, 0.6))
        f.cadera((0, 0.06, -(0.99 - self.ALTO - 0.06)))
        f.girar_mundo("spine05", (-4, 0, 0))
        avance = -0.12 - 0.42 * s
        ancho = 0.42 - 0.12 * s
        altura = 1.06
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 1.3, 0.5 + 0.4 * s, 0.75))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.agarrar(lado, (signo * ancho, avance, altura))
            self.agarres[lado].location = (signo * ancho, avance, altura)
        return list(self.agarres.values())


# ----------------------------------------------------------------- hip thrust
class HipThrust:
    clave = "hip-thrust"
    nombre = "Hip thrust"
    camara = ((2.5, -2.0, 1.25), (0, -0.1, 0.55), 50)
    centro_luz = (0, 0, 0.7)
    centro_icono = (0, -0.1, 0.58)

    # Medido con la pose puesta: los hombros quedan a ~0.65, así que el banco
    # va más alto que uno normal para que la espalda apoye de verdad.
    ALTO_BANCO = 0.56

    def montar(self, f):
        equipo.banco(largo=1.15, alto=self.ALTO_BANCO, ancho=0.34, pos=(0, 0.63, 0))
        self.barra = equipo.barra()
        f.agarre("L", 0.9); f.agarre("R", 0.9)

    def pose(self, f, t):
        """De cadera en el suelo a cadera arriba, con la espalda en el banco."""
        s = suave(t)
        # El tronco gira sobre el banco mientras la cadera sube.
        f.orientar(rot=(-44 - 36 * s, 0, 0),
                   cadera_en=(0, -0.26, 0.26 + 0.22 * s))
        f.mover("pie.L", (0.22, -0.72, 0.097)); f.mover("pie.R", (-0.22, -0.72, 0.097))
        f.girar_objetivo("pie.L", (0, 0, 0)); f.girar_objetivo("pie.R", (0, 0, 0))
        f.mover("rodilla.L", (0.5, -1.5, 1.2)); f.mover("rodilla.R", (-0.5, -1.5, 1.2))
        altura = 0.34 + 0.24 * s
        self.barra.location = (0, -0.30, altura)
        for lado, signo in (("L", 1), ("R", -1)):
            f.girar_objetivo(f"mano.{lado}", (0, signo * -85, 0))
            f.agarrar(lado, (signo * 0.30, -0.30, altura + 0.02))
            f.mover(f"codo.{lado}", (signo * 0.9, 0.2, 1.2))
        # La barra se cuelga de los puños ya resueltos: pedirle una altura
        # fija la deja flotando en cuanto el brazo no llega hasta ahí.
        izq, der = f.puno("L"), f.puno("R")
        self.barra.location = (izq + der) / 2
        return [self.barra]


# ------------------------------------------------------------ rueda abdominal
class RuedaAbdominal:
    clave = "rueda-abdominal"
    nombre = "Rueda abdominal"
    camara = ((2.5, -1.9, 1.10), (0, -0.1, 0.45), 50)
    centro_luz = (0, 0, 0.6)
    centro_icono = (0, -0.1, 0.48)

    def montar(self, f):
        self.rueda = equipo.rueda_abdominal()
        equipo.caja("Esterilla", (0.75, 1.9, 0.025), (0, -0.25, 0.012),
                    mat=render.material_mate((0.05, 0.055, 0.07, 1.0), 0.8))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        """De rodillas: la rueda se va hacia delante y el cuerpo se estira."""
        s = suave(t)
        # De rodillas, el cuerpo se inclina cada vez más al rodar hacia fuera.
        f.orientar(rot=(68 + 18 * s, 0, 0), cadera_en=(0, 0.30, 0.50 - 0.05 * s))
        f.mover("pie.L", (0.14, 0.62, 0.08)); f.mover("pie.R", (-0.14, 0.62, 0.08))
        f.girar_objetivo("pie.L", (-55, 0, 0)); f.girar_objetivo("pie.R", (-55, 0, 0))
        f.mover("rodilla.L", (0.3, 0.1, -1.2)); f.mover("rodilla.R", (-0.3, 0.1, -1.2))
        avance = -0.20 - 0.42 * s
        altura = 0.13
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"mano.{lado}", (signo * 0.19, avance, altura))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.mover(f"codo.{lado}", (signo * 0.9, 0.2, 1.3))
        # La rueda se coloca donde quedan las palmas resueltas por la IK: si
        # pidiera la posición teórica, se iría sola cuando el brazo no llega.
        izq, der = f.puno("L"), f.puno("R")
        self.rueda.location = ((izq.x + der.x) / 2, (izq.y + der.y) / 2, 0.095)
        return [self.rueda]


# --------------------------------------------- extensión de tríceps en polea
class ExtensionTriceps:
    clave = "extension-triceps-polea"
    nombre = "Extensión de tríceps en polea"
    camara = ((2.3, -3.0, 1.60), (0, -0.15, 1.10), 46)
    centro_luz = (0, 0, 1.15)
    centro_icono = (0, 0.0, 1.10)

    ALTO_TORRE = 2.3

    def montar(self, f):
        equipo.torre_poleas(alto=self.ALTO_TORRE, pos=(0, -0.82, 0))
        self.cuerda = equipo.cuerda(largo=0.38)
        self.cable = equipo.cable()
        self.polea = Vector((0, -0.56, self.ALTO_TORRE - 0.08))
        f.agarre("L", 1.0); f.agarre("R", 1.0)

    def pose(self, f, t):
        s = suave(t)
        f.mover("pie.L", (0.17, 0.0, 0.097)); f.mover("pie.R", (-0.17, -0.10, 0.097))
        f.mover("rodilla.L", (0.3, -1.2, 0.45)); f.mover("rodilla.R", (-0.3, -1.2, 0.45))
        f.girar_mundo("spine05", (7, 0, 0))
        f.cadera((0, 0.02, -0.02))
        # Los codos no se mueven del costado; solo bajan las manos.
        altura = 1.16 - 0.36 * s
        avance = -0.26 - 0.04 * s
        self.cuerda.location = (0, avance, altura + 0.20)
        equipo.tensar(self.cable, self.polea, (0, avance, altura + 0.20))
        for lado, signo in (("L", 1), ("R", -1)):
            f.mover(f"codo.{lado}", (signo * 0.62, 0.7, 0.85))
            f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
            f.agarrar(lado, (signo * (0.11 + 0.04 * s), avance, altura))
        return [self.cuerda]


TODOS = {c.clave: c for c in (
    Sentadilla, PressBanca, PressMilitar,
    RemoConBarra, PesoMuertoRumano, ElevacionesLaterales, Plancha,
    JalonAlPecho, FacePull, PallofPress, PressInclinado,
    CurlConBarra, CurlMartillo, Pajaros, PesoMuerto,
    Dominadas, RemoEnPolea, GemeloDePie,
    Prensa, CurlFemoral, ExtensionCuadriceps, MaquinaPecho,
    HipThrust, RuedaAbdominal, ExtensionTriceps,
)}
