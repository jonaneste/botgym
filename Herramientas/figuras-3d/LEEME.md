# Figuras 3D de los ejercicios

Genera, sin abrir Blender a mano, el vídeo en bucle y el icono de cada
ejercicio: una figura humana con el peso correspondiente haciendo el
movimiento, sobre fondo oscuro y con el contra azul del acento de la app.

Los ficheros resultantes van a `Entrenos/Recursos/Figuras3D` y el catálogo de
qué ejercicio usa cuál está en `Entrenos/Nucleo/Media/CatalogoFiguras.swift`.

## Qué hace falta

```sh
pip install bpy          # Blender como módulo de Python (~1 GB, Python 3.13)
./obtener-datos.sh       # malla humana de MakeHuman, CC0
```

`ffmpeg` para montar el vídeo.

## Generar un ejercicio

```sh
python3 generar.py sentadilla
```

Saca `salida/sentadilla.mp4` (60 fotogramas a 20 fps, ida y vuelta) y
`salida/sentadilla-icono.png` con fondo transparente. Unos siete minutos por
ejercicio en cuatro núcleos; no hay GPU que valga, Cycles va por CPU.

## Cómo está montado

- `malla.py` lee la malla base de MakeHuman y le suma los morphs.
- `figura.py` la mete en Blender, le monta el esqueleto con sus pesos y la
  escala a 1,80 m.
- `montaje.py` añade el rig de IK: manos y pies son objetivos en el mundo, así
  que posar es decir dónde está cada mano, no girar quince huesos.
- `equipo.py` modela barra, discos, mancuernas, banco y soportes.
- `ejercicios.py` es lo único que hay que tocar para añadir un ejercicio:
  dónde está la cámara, qué material sale y dónde van manos, pies y cadera en
  cada instante del movimiento.
- `generar.py` renderiza y llama a ffmpeg.

## Trampas que ya costaron un rato

**Los polos de IK se recalculan en cada pose.** El ángulo de polo de Blender
se mide desde el eje X del primer hueso de la cadena, que cambia en cuanto la
figura gira o se tumba. Con un ángulo fijo, las rodillas se doblan hacia atrás
en cuanto la figura deja de estar de pie. `Figura.ajustar_polos()` hay que
llamarlo después de posar y antes de renderizar.

**Los huesos de MakeHuman traen `roll` propio.** Fijar `rotation_euler` a pelo
inclina en diagonal: para girar sobre los ejes del mundo está
`Figura.girar_mundo`.

**El pantalón es un material, no una prenda.** Se probó con la geometría de
ayuda `helper-tights` como malla aparte y se abría como una falda al flexionar
la cadera, porque tela y piel se deformaban distinto. Pintado sobre las caras
del propio cuerpo no hay nada que se abra.

**El orden de los modificadores.** El del esqueleto va el primero: si va
detrás del suavizado, el suavizado trabaja sobre la malla sin deformar.

## Licencias

La malla, los morphs y el esqueleto son de MakeHuman, liberados como CC0 en
2020. No se redistribuyen en este repositorio: `obtener-datos.sh` los baja.
Los vídeos y los iconos que salen de aquí son obra derivada de material CC0.
