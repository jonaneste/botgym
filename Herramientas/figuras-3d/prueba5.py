import sys; sys.path.insert(0,'/home/user/trabajo2')
import bpy, render
from montaje import Figura
f = Figura()
f.mover("pie.L", (0.20, 0.0, 0.097)); f.mover("pie.R", (-0.20, 0.0, 0.097))
render.estudio((0, 0, 1.0)); render.suelo()
render.ajustes(360, 460, 20)
import itertools
for caida in (0.10, 0.25, 0.40):
    f.cadera((0, 0.08 * caida / 0.4, -caida))
    render.camara((3.4, 0, 1.0), (0, 0, 0.85), lente=60)
    render.pintar(f"/home/user/trabajo2/salida/pierna-{int(caida*100)}.png")
