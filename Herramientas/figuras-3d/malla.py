"""Carga la malla base de MakeHuman, le aplica los morphs y devuelve
vertices, caras por grupo y el esqueleto con sus pesos."""
import json, os

DATOS = os.environ.get("DATOS_MAKEHUMAN",
                       os.path.expanduser("~/.cache/forja-makehuman"))
BASE = os.path.join(DATOS, "base.obj")
MH = os.path.join(DATOS, "makehuman-master/makehuman/data")


def leer_obj(ruta):
    vertices, uvs, caras, caras_uv, grupos = [], [], [], [], []
    grupo = ""
    with open(ruta) as f:
        for linea in f:
            if linea.startswith("v "):
                vertices.append(tuple(float(x) for x in linea.split()[1:4]))
            elif linea.startswith("vt "):
                uvs.append(tuple(float(x) for x in linea.split()[1:3]))
            elif linea.startswith("g "):
                grupo = linea.split(None, 1)[1].strip()
            elif linea.startswith("f "):
                idx, idx_uv = [], []
                for trozo in linea.split()[1:]:
                    partes = trozo.split("/")
                    idx.append(int(partes[0]) - 1)
                    idx_uv.append(int(partes[1]) - 1 if len(partes) > 1 and partes[1] else -1)
                caras.append(tuple(idx)); caras_uv.append(tuple(idx_uv)); grupos.append(grupo)
    return vertices, uvs, caras, caras_uv, grupos


def leer_target(ruta):
    deltas = []
    with open(ruta) as f:
        for linea in f:
            if linea.startswith("#") or not linea.strip():
                continue
            p = linea.split()
            deltas.append((int(p[0]), float(p[1]), float(p[2]), float(p[3])))
    return deltas


def aplicar(vertices, mezcla):
    """`mezcla`: lista de (ruta relativa a targets, peso)."""
    v = [list(x) for x in vertices]
    for rel, peso in mezcla:
        for i, dx, dy, dz in leer_target(os.path.join(MH, "targets", rel)):
            v[i][0] += dx * peso; v[i][1] += dy * peso; v[i][2] += dz * peso
    return v


def esqueleto():
    with open(os.path.join(MH, "rigs/default.mhskel")) as f:
        esq = json.load(f)
    with open(os.path.join(MH, "rigs/default_weights.mhw")) as f:
        esq["weights"] = json.load(f)["weights"]
    return esq
