import Foundation
import SwiftData

/// Aplica a SwiftData unas rutinas ya leídas y validadas.
///
/// La validación del JSON vive en el núcleo. Aquí solo queda casar los nombres
/// de ejercicio con la biblioteca y escribir.
@MainActor
struct ImportadorRutinas {
    let contexto: ModelContext

    init(contexto: ModelContext) {
        self.contexto = contexto
    }

    /// Lo que hay que resolver antes de poder importar.
    struct Revision {
        var rutinas: RutinasImportadas
        /// Nombres que no están en la biblioteca, con sus parecidos.
        var desconocidos: [NombreDesconocido]

        var todoResuelto: Bool { desconocidos.isEmpty }
    }

    struct NombreDesconocido: Identifiable {
        var id: String { nombre }
        var nombre: String
        /// Ejercicios de la biblioteca con un nombre parecido.
        var parecidos: [Ejercicio]
    }

    /// Resultado de una importación.
    struct Resultado {
        var rutinasCreadas: Int
        var ejerciciosCreados: Int
        var carpeta: String?
    }

    // MARK: - Revisar

    /// Comprueba qué nombres de ejercicio no existen todavía.
    func revisar(_ rutinas: RutinasImportadas) -> Revision {
        let repositorio = RepositorioEntrenos(contexto: contexto)
        let biblioteca = repositorio.ejercicios()
        let indice = Dictionary(
            biblioteca.map { ($0.nombreNormalizado, $0) },
            uniquingKeysWith: { primero, _ in primero }
        )

        var desconocidos: [NombreDesconocido] = []
        for nombre in rutinas.nombresDeEjercicio {
            let clave = Ejercicio.normalizar(nombre)
            guard indice[clave] == nil else { continue }
            desconocidos.append(
                NombreDesconocido(nombre: nombre, parecidos: parecidos(a: clave, en: biblioteca))
            )
        }
        return Revision(rutinas: rutinas, desconocidos: desconocidos)
    }

    /// Ejercicios de la biblioteca cuyo nombre se parece al buscado.
    ///
    /// Se usa coincidencia por palabras y no distancia de edición: "press
    /// inclinado mancuernas" y "press inclinado con mancuernas" comparten tres
    /// palabras, que es la clase de diferencia que mete una IA al generar
    /// rutinas.
    private func parecidos(a clave: String, en biblioteca: [Ejercicio], maximo: Int = 3) -> [Ejercicio] {
        let palabrasBuscadas = Set(clave.split(separator: " ").map(String.init)).filter { $0.count > 2 }
        guard !palabrasBuscadas.isEmpty else { return [] }

        let puntuados = biblioteca.compactMap { ejercicio -> (Ejercicio, Int)? in
            let palabras = Set(ejercicio.nombreNormalizado.split(separator: " ").map(String.init))
            let comunes = palabrasBuscadas.intersection(palabras).count
            return comunes > 0 ? (ejercicio, comunes) : nil
        }

        return puntuados
            .sorted { izquierda, derecha in
                izquierda.1 != derecha.1
                    ? izquierda.1 > derecha.1
                    : izquierda.0.nombre < derecha.0.nombre
            }
            .prefix(maximo)
            .map(\.0)
    }

    // MARK: - Importar

    /// Escribe las rutinas.
    ///
    /// - Parameter mapeo: para cada nombre desconocido, el ejercicio existente
    ///   al que apuntarlo. Los que no estén en el mapeo se crean nuevos.
    @discardableResult
    func importar(_ rutinas: RutinasImportadas, mapeo: [String: Ejercicio] = [:]) -> Resultado {
        let repositorio = RepositorioEntrenos(contexto: contexto)
        let ajustes = Ajustes.cargar(en: contexto)

        var indice = Dictionary(
            repositorio.ejercicios().map { ($0.nombreNormalizado, $0) },
            uniquingKeysWith: { primero, _ in primero }
        )
        for (nombre, ejercicio) in mapeo {
            indice[Ejercicio.normalizar(nombre)] = ejercicio
        }

        var ejerciciosCreados = 0
        let carpeta = carpetaDestino(rutinas.carpeta, repositorio: repositorio)

        // El orden de partida se lee UNA vez, antes del bucle. Leyéndolo
        // dentro, cada `rutina.carpeta = carpeta` hacía crecer la relación y el
        // contador avanzaba dos veces por rutina: cinco rutinas importadas
        // quedaban en 0, 2, 4, 6 y 8. Los huecos importan porque crear o
        // duplicar una rutina a mano asigna `max(orden) + 1`, así que caía
        // sobre un orden ya usado y el empate se ordenaba de forma distinta en
        // cada arranque. Y de paso, `rutinasSueltas()` era una consulta
        // completa por iteración.
        let ordenBase = carpeta?.rutinas.count ?? repositorio.rutinasSueltas().count

        for (indiceRutina, definicion) in rutinas.rutinas.enumerated() {
            let orden = ordenBase + indiceRutina
            let rutina = Rutina(nombre: definicion.nombre, notas: definicion.notas, orden: orden)
            contexto.insert(rutina)
            rutina.carpeta = carpeta

            var idsSuperserie: [String: UUID] = [:]

            for (posicion, elementoDef) in definicion.ejercicios.enumerated() {
                let clave = Ejercicio.normalizar(elementoDef.nombre)
                let ejercicio: Ejercicio
                if let existente = indice[clave] {
                    ejercicio = existente
                } else {
                    ejercicio = crear(desde: elementoDef)
                    contexto.insert(ejercicio)
                    indice[clave] = ejercicio
                    ejerciciosCreados += 1
                }

                var idSuperserie: UUID?
                if let etiqueta = elementoDef.etiquetaSuperserie {
                    if let existente = idsSuperserie[etiqueta] {
                        idSuperserie = existente
                    } else {
                        let nuevo = UUID()
                        idsSuperserie[etiqueta] = nuevo
                        idSuperserie = nuevo
                    }
                }

                // El RIR por defecto solo vale para lo que se mide en
                // repeticiones. Un cardio de calentamiento o una movilidad se
                // miden en minutos, y ahí «RIR 1-2» dice que llegues casi al
                // fallo: lo contrario de lo que pone su propia nota. Es un
                // objetivo de esfuerzo que no escribió nadie. Puesto a mano en
                // el JSON sí se respeta.
                let llevaRIR = ejercicio.tipoRegistro != .tiempo
                let rirMin = elementoDef.rirMin ?? (llevaRIR ? ajustes.rirPorDefectoMin : nil)
                let rirMax = elementoDef.rirMax ?? (llevaRIR ? ajustes.rirPorDefectoMax : nil)

                let elemento = ElementoRutina(
                    ejercicio: ejercicio,
                    orden: posicion,
                    seriesObjetivo: elementoDef.series,
                    seriesCalentamiento: elementoDef.seriesCalentamiento,
                    objetivoMin: elementoDef.objetivoMin,
                    objetivoMax: elementoDef.objetivoMax,
                    rirMin: rirMin,
                    rirMax: rirMax,
                    descansoSegundos: elementoDef.descansoSegundos,
                    notas: elementoDef.notas,
                    idSuperserie: idSuperserie
                )
                contexto.insert(elemento)
                elemento.rutina = rutina
            }
        }

        try? contexto.save()

        return Resultado(
            rutinasCreadas: rutinas.rutinas.count,
            ejerciciosCreados: ejerciciosCreados,
            carpeta: carpeta?.nombre
        )
    }

    /// Mete en la biblioteca los ejercicios de un catálogo.
    ///
    /// Los que ya existen **no se tocan**: lo que tengas configurado a mano
    /// manda sobre lo que diga un archivo, igual que al importar una rutina.
    /// Devuelve cuántos se crearon de verdad.
    @discardableResult
    func importarCatalogo(_ sueltos: [EjercicioSuelto]) -> Int {
        let repositorio = RepositorioEntrenos(contexto: contexto)
        var indice = Set(repositorio.ejercicios().map(\.nombreNormalizado))

        var creados = 0
        for suelto in sueltos {
            let clave = Ejercicio.normalizar(suelto.nombre)
            guard !clave.isEmpty, !indice.contains(clave) else { continue }

            // Un grupo que no exista en el catálogo de la app se ignora y el
            // ejercicio no entra: es preferible que falte a que entre contando
            // en un grupo equivocado.
            guard let grupo = GrupoMuscular(rawValue: suelto.grupoPrincipal), grupo.cuentaEnVolumen else {
                continue
            }

            let ejercicio = Ejercicio(
                nombre: suelto.nombre,
                grupoPrincipal: grupo,
                gruposSecundarios: suelto.gruposSecundarios.compactMap(GrupoMuscular.init(rawValue:)),
                material: suelto.material.flatMap(Material.init(rawValue:)) ?? .otro,
                tipoRegistro: suelto.tipoRegistro.flatMap(TipoRegistro.init(rawValue:)) ?? .repeticiones,
                notas: suelto.notas,
                esPersonalizado: true
            )
            contexto.insert(ejercicio)
            indice.insert(clave)
            creados += 1
        }

        if creados > 0 { try? contexto.save() }
        return creados
    }

    /// Un ejercicio nuevo nacido de una importación.
    ///
    /// Sigue sin adivinarse nada a partir del nombre: una suposición mala
    /// contamina el recuento semanal en silencio. Lo que sí se usa es el
    /// grupo y el material si el archivo los declara, que es información del
    /// que escribe la rutina y no una conjetura nuestra.
    ///
    /// Cuando no vienen, el grupo es `sinClasificar`, que no suma series en
    /// ningún recuento. Antes caía en `core`, que sí sumaba: un ejercicio de
    /// pierna contado como core desequilibraba la cuenta semanal hacia el
    /// lado contrario sin decir nada.
    private func crear(desde def: EjercicioImportado) -> Ejercicio {
        let grupo = def.grupoPrincipal.flatMap(GrupoMuscular.init(rawValue:))
        let secundarios = def.gruposSecundarios.compactMap(GrupoMuscular.init(rawValue:))
        let material = def.material.flatMap(Material.init(rawValue:))

        // La nota no manda ponerle grupo, porque no siempre lo tiene. El
        // cardio y la movilidad no son de ningún grupo, y decirle al usuario
        // que les ponga uno es pedirle que falsee su propio recuento: un
        // calentamiento de siete minutos sumando series de core es
        // exactamente lo que `sinClasificar` existe para evitar. Se dice la
        // consecuencia y se deja decidir.
        let nota = grupo == nil
            ? """
              Creado al importar sin grupo muscular, así que no cuenta en las \
              series semanales. Si es trabajo de fuerza, ponle el suyo; si es \
              cardio o movilidad, déjalo como está.
              """
            : "Creado al importar."

        return Ejercicio(
            nombre: def.nombre,
            grupoPrincipal: grupo ?? .sinClasificar,
            gruposSecundarios: secundarios,
            material: material ?? .otro,
            tipoRegistro: def.esTiempo ? .tiempo : .repeticiones,
            notas: nota,
            esPersonalizado: true
        )
    }

    private func carpetaDestino(_ nombre: String?, repositorio: RepositorioEntrenos) -> CarpetaRutinas? {
        guard let nombre, !nombre.isEmpty else { return nil }
        let existentes = repositorio.carpetas()
        if let existente = existentes.first(where: {
            Ejercicio.normalizar($0.nombre) == Ejercicio.normalizar(nombre)
        }) {
            return existente
        }
        let nueva = CarpetaRutinas(nombre: nombre, orden: existentes.count)
        contexto.insert(nueva)
        return nueva
    }
}
