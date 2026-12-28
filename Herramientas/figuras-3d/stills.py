import sys; sys.path.insert(0,'/home/user/trabajo2')
import bpy, render, ejercicios
from montaje import Figura
from PIL import Image
clave = sys.argv[-1]
E = ejercicios.TODOS[clave]()
f = Figura()
E.montar(f)
render.estudio(E.centro_luz); render.suelo()
pos, mira, lente = E.camara
render.camara(pos, mira, lente)
render.ajustes(420, 480, 24)
rutas=[]
for t in (0.0, 0.5, 1.0):
    E.pose(f, t)
    f.ajustar_polos()
    r=f"/home/user/trabajo2/salida/{clave}-{int(t*10)}.png"
    render.pintar(r); rutas.append(r)
ims=[Image.open(r).convert('RGB') for r in rutas]
out=Image.new('RGB',(ims[0].width*3, ims[0].height))
for i,im in enumerate(ims): out.paste(im,(i*ims[0].width,0))
out.save(f"/home/user/trabajo2/salida/{clave}-tira.png")
