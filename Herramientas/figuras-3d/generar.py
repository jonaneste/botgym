"""Renderiza el vídeo en bucle y el icono de un ejercicio."""
import os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, render, ejercicios
from montaje import Figura

SALIDA = os.environ.get("SALIDA_FIGURAS",
                        os.path.join(os.path.dirname(os.path.abspath(__file__)), "salida"))
FPS = 20
FOTOGRAMAS = 48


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


def video(E, f, clave, ancho, alto, muestras):
    import math
    from mathutils import Vector
    pos, mira, lente = E.camara
    camara = render.camara(pos, mira, lente)
    os.makedirs(f"{SALIDA}/{clave}", exist_ok=True)
    render.ajustes(ancho, alto, muestras)
    origen, centro = Vector(pos), Vector(mira)
    # La pose se recalcula entera en cada fotograma, así que se parte siempre
    # de la misma matriz: el balanceo de `vida` se sumaría sobre sí mismo.
    pristina = f.arm.matrix_world.copy()
    for i in range(FOTOGRAMAS):
        # Acercamiento lento que vuelve a su sitio al cerrar el bucle: sin él
        # el vídeo parece una foto que se mueve por dentro.
        acerca = 1 - 0.035 * (1 - math.cos(2 * math.pi * i / FOTOGRAMAS)) / 2
        camara.location = centro + (origen - centro) * acerca
        f.arm.matrix_world = pristina.copy()
        E.pose(f, recorrido(i))
        f.vida(i / FOTOGRAMAS)
        f.ajustar_polos()
        render.pintar(f"{SALIDA}/{clave}/f{i:03d}.png")
    subprocess.run([
        "ffmpeg", "-y", "-framerate", str(FPS), "-i", f"{SALIDA}/{clave}/f%03d.png",
        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "23",
        "-vf", "scale=trunc(iw/2)*2:trunc(ih/2)*2", "-movflags", "+faststart",
        f"{SALIDA}/{clave}.mp4"], check=True, capture_output=True)


def icono(E, f, clave, suelo, lado=512, muestras=48):
    """Fotograma suelto, sin suelo y con fondo transparente, para las listas.

    La cámara se acerca a la figura: el encuadre del vídeo dejaría al muñeco
    de treinta puntos de alto en una fila de la biblioteca."""
    E.pose(f, 0.72)
    f.ajustar_polos()
    suelo.hide_render = True
    pos, mira, lente = E.camara
    cerca = tuple(m + (p - m) * 0.72 for p, m in zip(pos, mira))
    render.camara(cerca, E.centro_icono, lente)
    render.ajustes(lado, lado, muestras)
    bpy.context.scene.render.film_transparent = True
    render.pintar(f"{SALIDA}/{clave}-icono.png")
    suelo.hide_render = False
    bpy.context.scene.render.film_transparent = False


def main(clave, ancho=660, alto=740, muestras=32):
    E = ejercicios.TODOS[clave]()
    f = Figura()
    E.montar(f)
    render.estudio(E.centro_luz)
    plano = render.suelo()
    if os.environ.get("SOLO_ICONO") != "1":
        video(E, f, clave, ancho, alto, muestras)
    icono(E, f, clave, plano)


if __name__ == "__main__":
    main(sys.argv[-1])
