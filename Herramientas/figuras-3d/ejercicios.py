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
            self.pesas[lado].location = (signo * ancho, adelante, altura + 0.02)
        return list(self.pesas.values())


TODOS = {c.clave: c for c in (Sentadilla, PressBanca, PressMilitar)}
