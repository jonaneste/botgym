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
    /// `true` si la semana es anterior al primer entreno que hay registrado.
    ///
    /// No es lo mismo no haber ido que no haber estado. Una semana anterior a
    /// que existiese un solo entreno no se incumplió: no hay nada que contar.
    /// Pintarlas en rojo llenaba la tira de fallos el día que se instala la
    /// app, que es justo el día en que no se ha fallado nada todavía. Es la
    /// misma regla que en el peso, donde una semana sin pesajes se omite en
    /// vez de valer cero.
    public var sinDatos: Bool

    public init(
        inicioSemana: Date,
        sesiones: Int,
        suelo: Int,
        enCurso: Bool = false,
        sinDatos: Bool = false
    ) {
        self.inicioSemana = inicioSemana
        self.sesiones = sesiones
        self.suelo = suelo
        self.enCurso = enCurso
        self.sinDatos = sinDatos
    }

    public var cumplida: Bool { sesiones >= suelo }

    /// La semana está incumplida y ya no puede arreglarse. Es lo único que
    /// debería pintarse en rojo.
    public var incumplida: Bool { !cumplida && !enCurso && !sinDatos }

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
        // El primer entreno de la historia, no el primero de la ventana: una
        // semana vacía entre dos entrenadas sí es una semana que se falló.
        let primera = fechas.min()

        return lunes.map { inicio in
            let fin = calendario.date(byAdding: .weekOfYear, value: 1, to: inicio) ?? inicio
            let cuenta = fechas.filter { $0 >= inicio && $0 < fin }.count
            return SemanaDeConstancia(
                inicioSemana: inicio,
                sesiones: cuenta,
                suelo: sueloValido,
                enCurso: inicio == semanaEnCurso,
                sinDatos: primera.map { $0 >= fin } ?? true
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
        for semana in semanas.reversed() where !semana.enCurso && !semana.sinDatos {
            guard semana.cumplida else { break }
            cuenta += 1
        }
        return cuenta
    }
}

public extension ServicioConstancia {
    /// Aviso cuando el objetivo de constancia se ha quedado corto respecto al
    /// plan que hay cargado, o `nil` si cuadran.
    ///
    /// El objetivo lo pone el usuario una vez y se queda ahí. Al cargar un
    /// plan nuevo con más días, la pantalla sigue diciendo «0/2» y da por
    /// cumplida una semana en la que faltan dos entrenos: informa de lo
    /// contrario de lo que pasa, que es peor que no informar.
    ///
    /// No se cambia el objetivo solo. Es una decisión del usuario, y puede
    /// tener el suyo a propósito: un plan de cuatro días con un suelo de dos
    /// es «voy cuando puedo, y dos es mi mínimo». Se dicen los dos números y
    /// se señala dónde se cambia.
    ///
    /// Solo avisa cuando el plan pide **más**. Un plan de menos rutinas que el
    /// suelo no es un desajuste: las rutinas se repiten dentro de la semana.
    static func avisoDeObjetivoCorto(rutinasDelPlan: Int, sueloSemanal: Int) -> String? {
        guard sueloSemanal > 0, rutinasDelPlan > sueloSemanal else { return nil }
        let rutinas = rutinasDelPlan == 1 ? "1 rutina" : "\(rutinasDelPlan) rutinas"
        let suelo = sueloSemanal == 1 ? "1 sesión" : "\(sueloSemanal) sesiones"
        return "Tu plan tiene \(rutinas) y el objetivo está en \(suelo) por semana. "
            + "Si quieres que la constancia cuente el plan entero, súbelo en Ajustes."
    }
}
