"""Renderiza el vídeo en bucle y el icono de un ejercicio."""
import os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, render, ejercicios
from montaje import Figura

SALIDA = os.environ.get("SALIDA_FIGURAS",
                        os.path.join(os.path.dirname(os.path.abspath(__file__)), "salida"))
FPS = 20
FOTOGRAMAS = 60


def recorrido(i):
    """Baja, aguanta un instante abajo, sube y descansa arriba."""
    u = i / FOTOGRAMAS
    if u < 0.42:
        t = u / 0.42
    elif u < 0.52:
        t = 1.0
    elif u < 0.88:
        t = 1 - (u - 0.52) / 0.36
    else:
        t = 0.0
    return min(max(t, 0.0), 1.0)


def main(clave, ancho=640, alto=720, muestras=28, icono_px=512):
    E = ejercicios.TODOS[clave]()
    f = Figura()
    E.montar(f)
    render.estudio(E.centro_luz)
    render.suelo()
    pos, mira, lente = E.camara
    render.camara(pos, mira, lente)
    os.makedirs(f"{SALIDA}/{clave}", exist_ok=True)

    render.ajustes(ancho, alto, muestras)
    for i in range(FOTOGRAMAS):
        E.pose(f, recorrido(i))
        f.ajustar_polos()
        render.pintar(f"{SALIDA}/{clave}/f{i:03d}.png")

    subprocess.run([
        "ffmpeg", "-y", "-framerate", str(FPS), "-i", f"{SALIDA}/{clave}/f%03d.png",
        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "23",
        "-vf", "scale=trunc(iw/2)*2:trunc(ih/2)*2", "-movflags", "+faststart",
        f"{SALIDA}/{clave}.mp4"], check=True, capture_output=True)

    # El icono sale de la misma escena, con fondo transparente y encuadre corto.
    E.pose(f, 0.65)
    f.ajustar_polos()
    bpy.context.scene.render.film_transparent = True
    render.ajustes(icono_px, icono_px, muestras + 12)
    bpy.context.scene.render.film_transparent = True
    render.pintar(f"{SALIDA}/{clave}-icono.png")


if __name__ == "__main__":
    main(sys.argv[-1])
