import Foundation

/// Un entreno terminado, visto por la rotación: solo lo que necesita.
public struct EntrenoEnRotacion: Equatable, Sendable {
    public var nombreRutina: String
    public var fecha: Date

    public init(nombreRutina: String, fecha: Date) {
        self.nombreRutina = nombreRutina
        self.fecha = fecha
    }
}

/// Lo que toca y lo que viene detrás.
public struct ToqueDeRotacion: Equatable, Sendable {
    /// La rutina que toca, con el nombre tal y como está escrito en la carpeta.
    public var toca: String
    /// La de después, para saber hacia dónde va sin abrir nada.
    public var despues: String?
    /// La última de esta carpeta que se hizo, y cuándo.
    public var ultima: String?
    public var ultimaFecha: Date?
    /// `true` si ya se ha entrenado **hoy** una rutina de esta carpeta. No
    /// cambia lo que toca: solo sirve para no decirle «hoy toca» a quien
    /// acaba de terminar.
    public var yaEntrenadoHoy: Bool
    /// `true` si no hay ni un entreno de esta carpeta: la rotación arranca.
    public var esElPrimero: Bool

    public init(
        toca: String,
        despues: String? = nil,
        ultima: String? = nil,
        ultimaFecha: Date? = nil,
        yaEntrenadoHoy: Bool = false,
        esElPrimero: Bool = false
    ) {
        self.toca = toca
        self.despues = despues
        self.ultima = ultima
        self.ultimaFecha = ultimaFecha
        self.yaEntrenadoHoy = yaEntrenadoHoy
        self.esElPrimero = esElPrimero
    }
}

/// Qué rutina toca ahora, siguiendo el orden de su carpeta.
///
/// Existe porque la app no sabía contestar a la única pregunta que se le hace
/// nada más abrirla: *¿qué entreno me toca hoy?* La contestaba solo si había un
/// plan con calendario cargado, y un plan con fechas se queda viejo en cuanto
/// te saltas un día o entrenas el martes en vez del lunes.
///
/// Esto no usa fechas para decidir: usa **el orden de la carpeta y lo último
/// que hiciste**. Es justo como están escritas las rutinas del plan —«alterna
/// con la A», «rotación Torso A, Pierna A, Torso B, Pierna B, sin reiniciarla
/// nunca»—, y así saltarse una semana no descoloca nada: al volver, toca la
/// siguiente, que es lo que querías.
public enum ServicioRotacion {

    /// Qué toca en una carpeta.
    ///
    /// - Parameters:
    ///   - rutinas: los nombres de la carpeta, **en su orden**.
    ///   - historial: entrenos terminados, en cualquier orden.
    ///   - hoy: la fecha contra la que se mira «ya entrenado hoy».
    ///
    /// Devuelve `nil` si la carpeta está vacía, que es el único caso en el que
    /// no hay nada que contestar.
    public static func siguiente(
        rutinas: [String],
        historial: [EntrenoEnRotacion],
        hoy: Date = Date(),
        calendario: Calendar = CalendarioEntrenos.es
    ) -> ToqueDeRotacion? {
        let limpias = rutinas
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !limpias.isEmpty else { return nil }

        let indicePorNombre = indicesPorNombre(limpias)

        // El último entreno que sea de una rutina DE ESTA CARPETA. Los de
        // fuera no cuentan: un entreno vacío o una rutina suelta no mueve una
        // rotación a la que no pertenece.
        let deLaCarpeta = historial
            .filter { indicePorNombre[NombreNormalizado.de($0.nombreRutina)] != nil }
            .sorted { $0.fecha < $1.fecha }

        guard let ultimo = deLaCarpeta.last else {
            return ToqueDeRotacion(
                toca: limpias[0],
                despues: limpias.count > 1 ? limpias[1] : nil,
                esElPrimero: true
            )
        }

        let indiceUltimo = indicePorNombre[NombreNormalizado.de(ultimo.nombreRutina)] ?? 0
        // El resto da la vuelta sola: después de la última de la carpeta viene
        // la primera. Eso es lo que significa «sin reiniciarla nunca».
        let indiceToca = (indiceUltimo + 1) % limpias.count
        let indiceDespues = (indiceToca + 1) % limpias.count

        return ToqueDeRotacion(
            toca: limpias[indiceToca],
            despues: limpias.count > 1 ? limpias[indiceDespues] : nil,
            ultima: limpias[indiceUltimo],
            ultimaFecha: ultimo.fecha,
            yaEntrenadoHoy: deLaCarpeta.contains {
                calendario.isDate($0.fecha, inSameDayAs: hoy)
            },
            esElPrimero: false
        )
    }

    /// De qué carpeta hablar cuando hay varias.
    ///
    /// La del último entreno terminado. Sin esto, al tener el plan nuevo y el
    /// viejo a la vez la pantalla de inicio proponía el que no tocaba, que es
    /// peor que no proponer nada.
    ///
    /// Si el historial no casa con ninguna carpeta, gana **la última**, no la
    /// primera. Pasa al cargar un plan nuevo cuando lo anterior se entrenó con
    /// otros nombres: ahí la primera es la carpeta más vieja, justo la que
    /// menos probable es que sea la de ahora, y la rotación se quedaba clavada
    /// en el plan antiguo sin forma de salir, porque para salir había que
    /// terminar un entreno del nuevo y el nuevo no se proponía nunca.
    ///
    /// Llega ordenada por `orden`, así que la última es la que se añadió
    /// después.
    /// - Parameter creadas: cuándo se cargó cada carpeta, por nombre. Con eso,
    ///   una carpeta que llegó **después** del último entreno gana sin esperar
    ///   a que se entrene: cargar un plan es decir que el siguiente entreno es
    ///   de ese plan, y si no, la pantalla de inicio sigue empujando el plan
    ///   viejo justo el día que se cambia de plan. Vacío, manda el historial
    ///   como siempre.
    public static func carpetaActiva(
        carpetas: [(nombre: String, rutinas: [String])],
        historial: [EntrenoEnRotacion],
        creadas: [String: Date] = [:]
    ) -> String? {
        let conRutinas = carpetas.filter { !$0.rutinas.isEmpty }
        guard !conRutinas.isEmpty else { return nil }

        let porFecha = historial.sorted(by: { $0.fecha > $1.fecha })

        // Sin entrenos no hay «después del último» que valga, y manda la regla
        // de siempre.
        if let ultimo = porFecha.first?.fecha {
            let recién = conRutinas.compactMap { carpeta -> (nombre: String, fecha: Date)? in
                guard let fecha = creadas[carpeta.nombre], fecha > ultimo else { return nil }
                return (carpeta.nombre, fecha)
            }
            // La más nueva de las nuevas: cargar dos planes seguidos deja el
            // segundo como el de ahora.
            if let gana = recién.max(by: { $0.fecha < $1.fecha }) {
                return gana.nombre
            }
        }

        for entreno in porFecha {
            let buscado = NombreNormalizado.de(entreno.nombreRutina)
            if let carpeta = conRutinas.first(where: { carpeta in
                carpeta.rutinas.contains { NombreNormalizado.de($0) == buscado }
            }) {
                return carpeta.nombre
            }
        }
        return conRutinas[conRutinas.count - 1].nombre
    }

    /// Índice de cada nombre, normalizado. Con un nombre repetido en la misma
    /// carpeta gana el primero: la rotación tiene que avanzar siempre, y con
    /// el último se quedaría clavada al llegar al repetido.
    private static func indicesPorNombre(_ rutinas: [String]) -> [String: Int] {
        var indices: [String: Int] = [:]
        for (indice, nombre) in rutinas.enumerated() {
            let clave = NombreNormalizado.de(nombre)
            if indices[clave] == nil { indices[clave] = indice }
        }
        return indices
    }
}
