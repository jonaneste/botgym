"""Arma la figura con su rig de IK y la deja lista para posar."""
import sys; sys.path.insert(0, "/home/user/trabajo2")
import bpy, bmesh, math
from mathutils import Vector, Euler, Matrix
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
        self.pantalon = self._pantalon_malla()
        self.pelo = self._pelo()
        self.ojos = self._ojos()
        self._pintar_cejas()
        self.zapatillas = self._zapatillas()
        self.objetivos = {}
        self.cadenas = []
        self._montar_ik()
        self.reposo = {k: v.rotation_euler.copy() for k, v in self.objetivos.items()}
        self.inicio = {k: v.location.copy() for k, v in self.objetivos.items()}
        # Copia intacta de la postura de reposo: `orientar` parte siempre de
        # aquí, así se puede llamar en cada fotograma sin que se acumule.
        self.reposo_base = dict(self.reposo)
        self.inicio_base = dict(self.inicio)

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
        self.cuerpo.data.materials.append(render.material_banda())
        malla_cuerpo = self.cuerpo.data
        ancho_cadera = max(abs(v.co.x) for v in malla_cuerpo.vertices
                           if abajo <= v.co.z <= arriba)
        for p in malla_cuerpo.polygons:
            centro = sum((malla_cuerpo.vertices[i].co for i in p.vertices),
                         Vector()) / len(p.vertices)
            # Las manos cuelgan justo a la altura del pantalón: sin mirar
            # también la distancia al eje, salían pintadas de tela.
            if not (abajo <= centro.z <= arriba) or abs(centro.x) > 0.22:
                continue
            p.material_index = 1
            es_cinturilla = False
            es_franja = abs(centro.x) > ancho_cadera - 0.022 and centro.z < arriba - 0.05
            if es_cinturilla or es_franja:
                p.material_index = 2

    def _pantalon_malla(self):
        """Pantalón con grosor de verdad, encima de la piel ya pintada.

        Pintado solo como material, la tela se leía como piel de otro color:
        no había dobladillo ni sombra donde acaba. Esta malla sale de las
        caras del propio cuerpo, así que lleva los mismos pesos y se deforma
        igual; la piel pintada sigue debajo para que no asome nada."""
        cadera = self.art["upperleg01.L____head"].z
        rodilla = self.art["lowerleg01.L____head"].z
        arriba = cadera + 0.085
        abajo = cadera - 0.62 * (cadera - rodilla)

        def dentro(c):
            return abajo <= c.z <= arriba and abs(c.x) <= 0.22

        tela = self._malla_de_grupos(
            "Pantalon", {"body"}, filtro=dentro,
            material=render.material_tela(), grosor=0.011)

        def cinturilla(c):
            return arriba - 0.032 <= c.z <= arriba and abs(c.x) <= 0.22

        banda = self._malla_de_grupos(
            "Cinturilla", {"body"}, filtro=cinturilla,
            material=render.material_banda(), grosor=0.013)
        return [x for x in (tela, banda) if x]

    def _malla_de_grupos(self, nombre, grupos, filtro=None, material=None,
                         grosor=0.006, subdividir=True):
        """Crea un objeto nuevo con caras de la malla base, ya enganchado al
        esqueleto con los mismos pesos que el cuerpo."""
        caras, _, grupos_cara = self.obj_datos
        ys = [p[1] for p in self.v]
        suelo = min(ys)

        def conv(p):
            return Vector((p[0] * self.escala, -p[2] * self.escala,
                           (p[1] - suelo) * self.escala))

        puntos = [conv(p) for p in self.v]
        sel = []
        for cara, g in zip(caras, grupos_cara):
            if g not in grupos:
                continue
            centro = sum((puntos[i] for i in cara), Vector()) / len(cara)
            if filtro is None or filtro(centro):
                sel.append(cara)
        if not sel:
            return None

        datos = bpy.data.meshes.new(nombre)
        datos.from_pydata([tuple(p) for p in puntos], [], sel)
        datos.validate()
        obj = bpy.data.objects.new(nombre, datos)
        bpy.context.collection.objects.link(obj)

        # Los pesos van ANTES de limpiar: al borrar los vértices sueltos se
        # renumera todo, y con los índices viejos la malla se deforma sola.
        for hueso, pares in self.esq["weights"].items():
            if hueso not in self.arm.data.bones:
                continue
            grupo = obj.vertex_groups.new(name=hueso)
            for indice, peso in pares:
                if indice < len(datos.vertices):
                    grupo.add([indice], peso, "REPLACE")

        bm = bmesh.new(); bm.from_mesh(datos)
        bmesh.ops.delete(bm, geom=[x for x in bm.verts if not x.link_faces], context="VERTS")
        bm.to_mesh(datos); bm.free()
        for p in datos.polygons:
            p.use_smooth = True
        mod = obj.modifiers.new("Esqueleto", "ARMATURE")
        mod.object = self.arm
        obj.parent = self.arm
        if grosor:
            sol = obj.modifiers.new("Grosor", "SOLIDIFY")
            sol.thickness = grosor
            sol.offset = 1.0
        if subdividir:
            sub = obj.modifiers.new("Subdividir", "SUBSURF")
            sub.levels = 1
            sub.render_levels = 2
        if material:
            obj.data.materials.append(material)
        return obj

    def _pelo(self):
        """Pelo corto pegado al cráneo.

        La capa de ayuda de MakeHuman es para melenas: recortada queda como un
        peluquín. Engordar las caras del propio cráneo da un rapado corto, que
        además no se despega nunca de la cabeza."""
        coronilla = self.art["head____tail"].z
        frente = self.art["head____head"].y

        def craneo(c):
            if c.y < frente - 0.045:          # por delante, solo de la frente arriba
                return c.z > coronilla - 0.062
            return c.z > coronilla - 0.105

        pelo = self._malla_de_grupos(
            "Pelo", {"body"}, filtro=craneo,
            material=render.material_pelo(), grosor=0.008)
        if pelo:
            # El borde recto del casquete es lo que delataba el peinado de
            # muñeco: un desplazamiento con ruido lo deja irregular.
            tex = bpy.data.textures.new("RuidoPelo", "CLOUDS")
            tex.noise_scale = 0.025
            desp = pelo.modifiers.new("Mechones", "DISPLACE")
            desp.texture = tex
            desp.strength = 0.007
            desp.mid_level = 0.45
            # El desplazamiento va antes de suavizar, si no se come el ruido.
            nombres = [x.name for x in pelo.modifiers]
            pelo.modifiers.move(nombres.index("Mechones"), 1)
        return pelo

    def _ojos(self):
        """Los globos oculares salen de la geometría de ayuda de los ojos."""
        return self._malla_de_grupos(
            "Ojos", {"helper-l-eye", "helper-r-eye"},
            material=render.material_ojo(), grosor=0, subdividir=True)

    def _pintar_cejas(self):
        """Dos cejas pintadas sobre la frente.

        Sin ellas la cara se queda en blanco justo donde el ojo de quien mira
        busca la expresión, y eso se nota incluso a tamaño de icono."""
        if not self.ojos:
            return
        zs = [v.co.z for v in self.ojos.data.vertices]
        ys = [v.co.y for v in self.ojos.data.vertices]
        xs = [abs(v.co.x) for v in self.ojos.data.vertices]
        alto_ojo, frente_ojo = max(zs), min(ys)
        indice_pelo = len(self.cuerpo.data.materials)
        self.cuerpo.data.materials.append(render.material_pelo())
        malla = self.cuerpo.data
        for p in malla.polygons:
            c = sum((malla.vertices[i].co for i in p.vertices), Vector()) / len(p.vertices)
            if (alto_ojo - 0.008 < c.z < alto_ojo + 0.002
                    and c.y < frente_ojo + 0.016
                    and 0.016 < abs(c.x) < max(xs) + 0.002):
                p.material_index = indice_pelo

    def _zapatillas(self):
        """Zapatillas sobre el pie: ir descalzo es lo que más canta.

        Se construyen con las caras del propio pie engordadas, así que calzan
        solas y se deforman con el esqueleto sin pintar un solo peso."""
        tobillo = self.art["foot.L____head"].z + 0.035
        tela = render.material_mate((0.055, 0.06, 0.075, 1.0), 0.72)
        zapa = self._malla_de_grupos(
            "Zapatillas", {"body"}, filtro=lambda c: c.z < tobillo,
            material=tela, grosor=0.016)
        if zapa is None:
            return None
        # Suela clara: separa la zapatilla del suelo y le da peso visual.
        suela = render.material_mate((0.40, 0.42, 0.46, 1.0), 0.5)
        zapa.data.materials.append(suela)
        malla_z = zapa.data
        altura_suela = min(v.co.z for v in malla_z.vertices) + 0.020
        for p in malla_z.polygons:
            z = sum(malla_z.vertices[i].co.z for i in p.vertices) / len(p.vertices)
            if z < altura_suela:
                p.material_index = 1
        return zapa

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

    def vida(self, t):
        """Balanceo y respiración: milímetros, pero quitan el aire de maniquí.

        Se aplica después de la pose y desplaza el cuerpo entero. Como los
        pies están clavados en el mundo por la IK, el cuerpo se mueve contra
        ellos y sale solo el cambio de peso. Las dos ondas son periódicas en
        el bucle, si no el vídeo daría un salto al repetirse."""
        vaiven = 0.0045 * math.sin(2 * math.pi * t)
        aliento = 0.0045 * math.sin(4 * math.pi * t + 0.7)
        self.arm.matrix_world = (
            Matrix.Translation((vaiven, 0.0015 * aliento, aliento))
            @ self.arm.matrix_world)

    def orientar(self, rot=(0, 0, 0), pos=(0, 0, 0), cadera_en=None):
        """Gira y traslada el cuerpo entero arrastrando los objetivos de IK.

        Se usa para tumbar la figura en un banco: el rig trabaja en el mundo,
        así que los objetivos tienen que girar con ella o las manos y los pies
        se quedarían mirando hacia donde estaban. Parte siempre del reposo, de
        modo que se puede llamar en cada fotograma."""
        m = Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        if cadera_en is not None:
            # Colocar por los pies no sirve en cuanto la figura se tumba o se
            # reclina: lo que tiene que caer en el banco es la cadera.
            m.translation = Vector(cadera_en) - m.to_3x3() @ Vector(
                self.arm.data.bones["root"].head_local)
        else:
            m.translation = Vector(pos)
        self.arm.matrix_world = m
        for nombre, obj in self.objetivos.items():
            obj.location = m @ self.inicio_base[nombre]
            self.reposo[nombre] = (
                m.to_3x3() @ self.reposo_base[nombre].to_matrix()).to_euler()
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

    def puno(self, lado):
        """Centro del hueco que deja el puño cerrado: por ahí pasa la barra.

        El objetivo de IK de la mano es la muñeca, y una barra puesta ahí
        atraviesa la mano. El agarre de verdad cae unos nueve centímetros más
        allá, donde los dedos cierran el círculo."""
        bpy.context.view_layer.update()
        huesos = self.arm.pose.bones
        a = huesos["finger3-1." + lado].head
        b = huesos["finger3-3." + lado].tail
        return self.arm.matrix_world @ ((a + b) / 2)

    def agarrar(self, lado, punto, vueltas=2):
        """Coloca la mano para que el puño agarre `punto`.

        Se resuelve a la inversa: se mueve el objetivo, se mira dónde ha
        quedado el puño y se corrige. Dos pasadas bastan porque la mano apenas
        cambia de orientación entre una y otra."""
        objetivo = self.objetivos["mano." + lado]
        objetivo.location = Vector(punto)
        for _ in range(vueltas):
            objetivo.location = objetivo.location + (Vector(punto) - self.puno(lado))

    def palma(self, lado):
        """Dónde ha quedado la palma después de resolver la IK.

        Colgar la mancuerna del objetivo de la mano la deja flotando en cuanto
        el brazo no llega: hay que leer dónde está la mano de verdad."""
        bpy.context.view_layer.update()
        hueso = self.arm.pose.bones["wrist." + lado]
        return self.arm.matrix_world @ (hueso.head * 0.35 + hueso.tail * 0.65)

    def pos_hueso(self, hueso, punta=False):
        b = self.arm.data.bones[hueso]
        return Vector(b.tail_local if punta else b.head_local)
