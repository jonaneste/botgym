import bpy, render
def tres(ruta_base, centro=(0,0,0.9), dist=3.6, ancho=360, alto=460, muestras=20):
    render.ajustes(ancho, alto, muestras)
    for nombre, pos in (("frente", (0, -dist, centro[2])),
                        ("lado", (dist, 0, centro[2])),
                        ("tresc", (dist*0.7, -dist*0.75, centro[2]+0.6))):
        render.camara(pos, centro, lente=60)
        render.pintar(f"{ruta_base}-{nombre}.png")
