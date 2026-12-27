import sys; sys.path.insert(0,'/home/user/trabajo2')
import bpy, math, render, equipo
from mathutils import Vector
from montaje import Figura

f = Figura()
f.mover("pie.L", (0.21, 0.0, 0.055)); f.mover("pie.R", (-0.21, 0.0, 0.055))
f.girar_objetivo("pie.L", (0, 0, -8)); f.girar_objetivo("pie.R", (0, 0, 8))
# Prueba de signo: inclinar el tronco hacia delante.
for h, a in (("spine05", 10), ("spine04", 8), ("spine03", 6)):
    f.girar(h, (a, 0, 0))
f.cadera((0, 0.10, -0.40))
bpy.context.view_layer.update()
cuello = f.arm.matrix_world @ f.arm.pose.bones["neck01"].head
print("cuello", [round(x,3) for x in cuello])
b = equipo.barra()
b.location = (0, cuello.y + 0.09, cuello.z - 0.03)
f.mover("mano.L", (0.52, b.location.y + 0.02, b.location.z - 0.02))
f.mover("mano.R", (-0.52, b.location.y + 0.02, b.location.z - 0.02))
render.estudio((0, 0, 1.0)); render.suelo()
import vistas; vistas.tres("/home/user/trabajo2/salida/sq")
