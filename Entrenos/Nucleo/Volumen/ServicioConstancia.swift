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
    /// Sesiones de una semana **completa**, cuando el plan tiene más días que
    /// el suelo. `nil` si no se ha puesto.
    ///
    /// El suelo y la semana completa son dos cosas distintas y las dos
    /// importan. El suelo es lo que no se baja ni en una semana mala, y por
    /// eso se pone bajo a propósito; la semana completa es el plan entero. Con
    /// un solo número hay que elegir: puesto en el suelo, una semana al
    /// mínimo se pinta igual que el plan entero y no se distingue; puesto en
    /// el plan entero, una semana mala sale en rojo y el suelo deja de servir
    /// para lo único que servía.
    public var objetivo: Int?

    public init(
        inicioSemana: Date,
        sesiones: Int,
        suelo: Int,
        enCurso: Bool = false,
        sinDatos: Bool = false,
        objetivo: Int? = nil
    ) {
        self.inicioSemana = inicioSemana
        self.sesiones = sesiones
        self.suelo = suelo
        self.enCurso = enCurso
        self.sinDatos = sinDatos
        // Un objetivo que no supere al suelo no añade nada que pintar.
        self.objetivo = objetivo.flatMap { $0 > suelo ? $0 : nil }
    }

    public var cumplida: Bool { sesiones >= suelo }

    /// La semana entera, no solo el suelo. Sin objetivo puesto, cumplir es
    /// completar: no hay un segundo listón que se pueda estar fallando.
    public var completa: Bool {
        guard let objetivo else { return cumplida }
        return sesiones >= objetivo
    }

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
        objetivo: Int? = nil,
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
                sinDatos: primera.map { $0 >= fin } ?? true,
                objetivo: objetivo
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
    /// Línea que separa el suelo de la semana completa, o `nil` cuando no hay
    /// dos listones que separar.
    ///
    /// Llegar al suelo es cumplir, y se dice así. El suelo está puesto bajo a
    /// propósito para que una semana mala no rompa el plan, de modo que una
    /// semana al mínimo no es una semana corta: decirle «te faltan dos» a
    /// quien hizo justo lo que su plan le pide como mínimo es reprocharle
    /// haber acertado. El otro número se da como dato, no como deuda.
    static func textoDeSemana(_ semana: SemanaDeConstancia) -> String? {
        guard let objetivo = semana.objetivo else { return nil }
        if semana.completa { return "Semana completa" }
        if semana.cumplida { return "Mínimo cumplido. La semana completa son \(objetivo)." }
        return "El mínimo son \(semana.suelo) y la semana completa, \(objetivo)."
    }
}
