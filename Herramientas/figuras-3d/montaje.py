"""Arma la figura con su rig de IK y la deja lista para posar."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh, math
from mathutils import Vector, Euler
import malla, figura, render

BRAZO = {"L": "lowerarm02.L", "R": "lowerarm02.R"}
PIERNA = {"L": "lowerleg02.L", "R": "lowerleg02.R"}


def vacio(nombre, pos):
    e = bpy.data.objects.new(nombre, None)
    e.empty_display_size = 0.05
    e.location = pos
    bpy.context.collection.objects.link(e)
    return e


class Figura:
    def __init__(self):
        figura.limpiar_escena()
        self.cuerpo, self.escala, self.v, self.obj_datos = figura.construir_cuerpo()
        self.esq = malla.esqueleto()
        self.art = figura.posiciones_articulaciones(self.esq, self.v, self.escala)
        self.arm = figura.construir_esqueleto(self.esq, self.art, self.cuerpo)
        figura.quitar_sueltos(self.cuerpo)
        figura.suavizar(self.cuerpo)
        self._pintar_pantalon()
        self.objetivos = {}
        self.cadenas = []
        self._montar_ik()
        self.reposo = {k: v.rotation_euler.copy() for k, v in self.objetivos.items()}
        self.inicio = {k: v.location.copy() for k, v in self.objetivos.items()}

    # ----- ropa -------------------------------------------------------
    def _pintar_pantalon(self):
        """El pantalón es un material sobre las caras del propio cuerpo.

        Probamos con una malla aparte (la geometría de ayuda de MakeHuman) y
        se abría como una falda al flexionar la cadera: la tela y la piel se
        deformaban distinto. Pintado sobre el cuerpo no hay nada que se abra."""
        cadera = self.art["upperleg01.L____head"].z
        rodilla = self.art["lowerleg01.L____head"].z
        arriba = cadera + 0.12
        abajo = cadera - 0.62 * (cadera - rodilla)
        self.cuerpo.data.materials.append(render.material_piel())
        self.cuerpo.data.materials.append(render.material_tela())
        malla_cuerpo = self.cuerpo.data
        for p in malla_cuerpo.polygons:
            z = sum(malla_cuerpo.vertices[i].co.z for i in p.vertices) / len(p.vertices)
            if abajo <= z <= arriba:
                p.material_index = 1

    # ----- rig --------------------------------------------------------
    def _montar_ik(self):
        bpy.context.view_layer.objects.active = self.arm
        bpy.ops.object.mode_set(mode="POSE")
        for lado in ("L", "R"):
            self._cadena(BRAZO[lado], f"mano.{lado}", f"codo.{lado}",
                         polo=self._pos("lowerarm01.%s____head" % lado) + Vector((0, 0.45, 0)))
            self._cadena(PIERNA[lado], f"pie.{lado}", f"rodilla.{lado}",
                         polo=self._pos("lowerleg01.%s____head" % lado) + Vector((0, -0.6, 0)))
            # La mano y el pie copian la orientación de su objetivo.
            for hueso, nombre in (("wrist.%s" % lado, "mano.%s" % lado),
                                  ("foot.%s" % lado, "pie.%s" % lado)):
                pb = self.arm.pose.bones[hueso]
                # El objetivo arranca con la orientación de reposo del hueso,
                # así que no tocar nada deja la figura como estaba.
                self.objetivos[nombre].rotation_euler = \
                    self.arm.data.bones[hueso].matrix_local.to_euler()
                c = pb.constraints.new("COPY_ROTATION")
                c.target = self.objetivos[nombre]
        bpy.ops.object.mode_set(mode="OBJECT")

    def _pos(self, nombre):
        return self.art[nombre]

    def _angulo_polo(self, hueso_fin, raiz, polo):
        """Ángulo de polo que deja la rodilla o el codo mirando al objetivo.

        Blender mide el polo desde el eje X del primer hueso de la cadena, que
        cambia en cuanto la figura gira; calcularlo en cada pose es lo único
        que evita rodillas al revés."""
        m = self.arm.matrix_world
        base = self.arm.pose.bones[raiz]
        fin = self.arm.pose.bones[hueso_fin]
        cabeza = m @ base.head
        eje = (m @ base.tail) - cabeza
        normal = ((m @ fin.tail) - cabeza).cross(polo - cabeza)
        if normal.length < 1e-9 or eje.length < 1e-9:
            return 0.0
        proyectado = normal.cross(eje)
        x = m.to_3x3() @ base.x_axis
        angulo = x.angle(proyectado)
        if x.cross(proyectado).angle(eje) > 1.0:
            angulo = -angulo
        return angulo

    def ajustar_polos(self):
        """Recalcula los polos con la pose actual; hay que llamarlo tras posar."""
        bpy.context.view_layer.update()
        for hueso_fin, raiz, nombre_polo in self.cadenas:
            pb = self.arm.pose.bones[hueso_fin]
            c = [x for x in pb.constraints if x.type == "IK"][0]
            polo = self.objetivos[nombre_polo].location.copy()
            c.pole_target = None
            bpy.context.view_layer.update()
            c.pole_angle = self._angulo_polo(hueso_fin, raiz, polo)
            c.pole_target = self.objetivos[nombre_polo]
            bpy.context.view_layer.update()

    def _cadena(self, hueso, nombre_objetivo, nombre_polo, polo):
        pb = self.arm.pose.bones[hueso]
        punta = self.arm.matrix_world @ self.arm.data.bones[hueso].tail_local
        obj = vacio(nombre_objetivo, punta)
        obj_polo = vacio(nombre_polo, polo)
        self.objetivos[nombre_objetivo] = obj
        self.objetivos[nombre_polo] = obj_polo
        raiz = self.arm.pose.bones[hueso]
        for _ in range(3):
            raiz = raiz.parent
        self.cadenas.append((hueso, raiz.name, nombre_polo))
        c = pb.constraints.new("IK")
        c.target = obj
        c.pole_target = obj_polo
        c.chain_count = 4
        c.use_tail = True

    # ----- posar ------------------------------------------------------
    def mover(self, nombre, pos):
        self.objetivos[nombre].location = Vector(pos)

    def girar_objetivo(self, nombre, rot):
        """Gira el objetivo partiendo de su orientación de reposo."""
        base = self.reposo[nombre]
        self.objetivos[nombre].rotation_euler = (
            Euler([math.radians(a) for a in rot]).to_matrix() @ base.to_matrix()
        ).to_euler()

    def girar(self, hueso, rot):
        pb = self.arm.pose.bones[hueso]
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = Euler([math.radians(a) for a in rot])

    def girar_mundo(self, hueso, rot):
        """Gira el hueso alrededor de los ejes del mundo.

        Los huesos de MakeHuman llegan con un `roll` propio, así que fijar
        `rotation_euler` a pelo inclina en diagonal: hay que llevar el giro al
        espacio del hueso."""
        pb = self.arm.pose.bones[hueso]
        pb.rotation_mode = "XYZ"
        base = self.arm.data.bones[hueso].matrix_local.to_3x3()
        giro = Euler([math.radians(a) for a in rot]).to_matrix()
        pb.rotation_euler = (base.inverted() @ giro @ base).to_euler()

    def cadera(self, desplazamiento):
        """Mueve la figura entera; los objetivos de IK se quedan en el mundo,
        así que los pies y las manos siguen clavados donde se los pusiera."""
        self.arm.location = Vector(desplazamiento)

    def orientar(self, rot=(0, 0, 0), pos=(0, 0, 0)):
        """Gira y traslada el cuerpo entero arrastrando los objetivos de IK.

        Se usa para tumbar la figura en un banco: el rig trabaja en el mundo,
        así que los objetivos tienen que girar con ella o las manos y los pies
        se quedarían mirando hacia donde estaban."""
        m = Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        m.translation = Vector(pos)
        self.arm.matrix_world = m
        for nombre, obj in self.objetivos.items():
            obj.location = m @ self.inicio[nombre]
            self.reposo[nombre] = (m.to_3x3() @ self.reposo[nombre].to_matrix()).to_euler()
            obj.rotation_euler = self.reposo[nombre]
        self.inicio = {k: v.location.copy() for k, v in self.objetivos.items()}

    def agarre(self, lado, cierre=1.0, pulgar=1.0):
        """Cierra la mano. Los dedos de MakeHuman doblan sobre su eje Z local."""
        for hueso in self.arm.pose.bones.keys():
            if not hueso.endswith("." + lado) or "finger" not in hueso:
                continue
            es_pulgar = hueso.startswith("finger1")
            grados = -62 * (pulgar if es_pulgar else cierre)
            if es_pulgar:
                self.girar(hueso, (0, 0, grados * 0.55))
            else:
                self.girar(hueso, (0, 0, grados))

    def pos_hueso(self, hueso, punta=False):
        b = self.arm.data.bones[hueso]
        return Vector(b.tail_local if punta else b.head_local)
