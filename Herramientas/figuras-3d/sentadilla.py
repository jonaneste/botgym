import sys; sys.path.insert(0,'/home/user/trabajo2')
import bpy, math, render, equipo, vistas
from mathutils import Vector
from montaje import Figura

def pose(f, t):
    """t = 0 arriba, 1 abajo."""
    s = t * t * (3 - 2 * t)
    f.mover("pie.L", (0.21, 0.0, 0.097)); f.mover("pie.R", (-0.21, 0.0, 0.097))
    f.girar_objetivo("pie.L", (0, 0, -10)); f.girar_objetivo("pie.R", (0, 0, 10))
    f.mover("rodilla.L", (0.34, -1.1, 0.5)); f.mover("rodilla.R", (-0.34, -1.1, 0.5))
    f.mover("codo.L", (0.75, 0.9, 0.55)); f.mover("codo.R", (-0.75, 0.9, 0.55))
    for h, g in (("spine05", 10), ("spine04", 7), ("spine03", 5)):
        f.girar_mundo(h, (g * s, 0, 0))
    f.girar_mundo("neck02", (-6 * s, 0, 0))
    f.cadera((0, 0.03 + 0.11 * s, -0.46 * s))
    bpy.context.view_layer.update()
    cuello = f.arm.matrix_world @ f.arm.pose.bones["neck01"].head
    return cuello

f = Figura()
render.estudio((0, 0, 1.0)); render.suelo()
b = equipo.barra()
for t in (0.0, 0.5, 1.0):
    cuello = pose(f, t)
    b.location = (0, cuello.y + 0.10, cuello.z - 0.04)
    for lado, signo in (("L", 1), ("R", -1)):
        f.mover(f"mano.{lado}", (signo * 0.46, b.location.y + 0.01, b.location.z - 0.01))
        f.girar_objetivo(f"mano.{lado}", (0, 0, 0))
    bpy.context.view_layer.update()
    render.ajustes(360, 460, 20)
    for nombre, pos in (("lado", (3.4, 0.2, 1.0)), ("tresc", (2.4, -2.6, 1.4))):
        render.camara(pos, (0, 0, 0.9), lente=60)
        render.pintar(f"/home/user/trabajo2/salida/sq{int(t*10)}-{nombre}.png")
