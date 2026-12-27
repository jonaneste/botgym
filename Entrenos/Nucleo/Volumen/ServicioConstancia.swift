import Foundation

/// Cómo fue una semana frente al suelo de sesiones.
public struct SemanaDeConstancia: Equatable, Sendable, Identifiable {
    public var id: Date { inicioSemana }
    public var inicioSemana: Date
    /// Entrenos terminados de esa semana.
    public var sesiones: Int
    /// El suelo contra el que se mide. Se guarda en cada semana y no se mira
    /// aparte: una lista de semanas tiene que poder pintarse sin arrastrar el
    /// ajuste por separado.
    public var suelo: Int
    /// `true` si la semana todavía puede llegar al suelo, es decir, la semana
    /// en curso. Una semana a medias que va por una sesión **no está
    /// incumplida**, y pintarla en rojo el lunes era un castigo por nada.
    public var enCurso: Bool

    public init(inicioSemana: Date, sesiones: Int, suelo: Int, enCurso: Bool = false) {
        self.inicioSemana = inicioSemana
        self.sesiones = sesiones
        self.suelo = suelo
        self.enCurso = enCurso
    }

    public var cumplida: Bool { sesiones >= suelo }

    /// Sesiones que faltan para el suelo, nunca negativo.
    public var faltan: Int { max(0, suelo - sesiones) }
}

/// Cuenta entrenos por semana contra un suelo.
///
/// Un plan de doce semanas se cae por no entrenar, no por entrenar poco un día.
/// Lo que hay que ver de un vistazo es si la semana llega al mínimo, y por eso
/// esto cuenta **sesiones** y no series: la pregunta no es cuánto volumen hizo,
/// es si fue.
public enum ServicioConstancia {

    /// Suelo por defecto. Dos sesiones es el mínimo con el que el plan de
    /// doce semanas sigue siendo un plan.
    public static let sueloPorDefecto = 2

    /// Las últimas `semanas` semanas, de la más antigua a la más reciente.
    ///
    /// `fechas` son las de los entrenos **terminados**: un entreno a medias no
    /// cuenta, porque abrir la app y marcar una serie no es haber entrenado.
    /// Quien llame se encarga de filtrar, que es donde está el estado.
    public static func ultimasSemanas(
        _ fechas: [Date],
        semanas: Int,
        suelo: Int = sueloPorDefecto,
        hasta fecha: Date = Date(),
        calendario: Calendar = CalendarioEntrenos.es
    ) -> [SemanaDeConstancia] {
        let sueloValido = max(0, suelo)
        let lunes = CalendarioEntrenos.ultimasSemanas(semanas, hasta: fecha, calendario: calendario)
        let semanaEnCurso = CalendarioEntrenos.inicioDeSemana(de: fecha, calendario: calendario)

        return lunes.map { inicio in
            let fin = calendario.date(byAdding: .weekOfYear, value: 1, to: inicio) ?? inicio
            let cuenta = fechas.filter { $0 >= inicio && $0 < fin }.count
            return SemanaDeConstancia(
                inicioSemana: inicio,
                sesiones: cuenta,
                suelo: sueloValido,
                enCurso: inicio == semanaEnCurso
            )
        }
    }

    /// Semanas cumplidas seguidas contando desde la última **cerrada**.
    ///
    /// La semana en curso se deja fuera a propósito: el lunes la racha se
    /// pondría a cero y volvería a subir el miércoles, y una racha que
    /// parpadea no dice nada.
    public static func racha(_ semanas: [SemanaDeConstancia]) -> Int {
        var cuenta = 0
        for semana in semanas.reversed() where !semana.enCurso {
            guard semana.cumplida else { break }
            cuenta += 1
        }
        return cuenta
    }
}
