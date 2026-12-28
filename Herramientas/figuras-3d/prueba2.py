import sys; sys.path.insert(0,'/home/user/trabajo2')
import bpy, render
bpy.ops.wm.open_mainfile(filepath="/home/user/trabajo2/figura.blend")
cuerpo = bpy.data.objects["Cuerpo"]
cuerpo.data.materials.append(render.material_piel())
render.estudio((0, 0, 1.0))
render.suelo()
render.camara((0.9, -4.2, 1.25), (0, 0, 1.0), lente=85)
render.ajustes(560, 760, 48)
render.pintar("/home/user/trabajo2/salida/reposo.png")
