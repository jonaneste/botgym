import sys; sys.path.insert(0,'/home/user/trabajo2')
import bpy, render
from montaje import Figura
f = Figura()
for k,v in f.inicio.items():
    print(k, [round(x,3) for x in v])
render.estudio((0, 0, 1.0)); render.suelo()
render.camara((2.0, -3.6, 1.45), (0, 0, 0.95), lente=70)
render.ajustes(460, 560, 32)
render.pintar("/home/user/trabajo2/salida/reposo-ik.png")
