import Foundation
import SwiftData

/// Ajustes de la app. Hay una sola fila; `Ajustes.cargar(en:)` la crea si falta.
@Model
final class Ajustes {
    var idPublico: UUID = UUID()

    /// Incremento por defecto al subir peso en barra, en kg.
    var incrementoBarra: Double = 2.5
    /// Incremento por defecto en poleas y máquinas, en kg.
    var incrementoPolea: Double = 2.5
    var incrementoMaquina: Double = 2.5
    /// Incremento en segundos para los ejercicios isométricos.
    var incrementoTiempo: Int = 5

    /// Mancuernas disponibles en el gimnasio, en kg. La progresión salta al
    /// siguiente valor de esta lista en lugar de sumar una cantidad fija.
    var mancuernasDisponibles: [Double] = [
        2, 4, 6, 8, 10, 12, 14, 16, 18, 20,
        22.5, 25, 27.5, 30, 32.5, 35, 40, 45, 50,
    ]

    /// Lo que pesa la barra que se usa, en kg. La olímpica son 20, pero las
    /// cortas y las de hex pesan otra cosa y eso cambia todo el reparto.
    var pesoBarra: Double = CalculadoraDiscos.barraHabitual

    /// Discos que hay en el gimnasio, en kg. Uno por peso, no por unidad: lo
    /// que importa es qué tamaños existen, y de cada uno siempre hay un par.
    var discosDisponibles: [Double] = CalculadoraDiscos.discosHabituales

    /// RIR objetivo por defecto, para los ejercicios donde la rutina no lo fija.
    var rirPorDefectoMin: Int = 1
    var rirPorDefectoMax: Int = 2

    var descansoPorDefecto: Int = 90

    /// Objetivo de series semanales por grupo muscular, como pares
    /// "grupo:series". Se guarda así porque SwiftData en iOS 17 no lleva bien
    /// los diccionarios con claves de tipo enum.
    var objetivosSemanalesRaw: [String] = []

    /// Si los objetivos semanales ya se pusieron solos a partir de las
    /// rutinas. Existe para no volver a ponerlos: quien los borra a propósito
    /// no quiere encontrárselos otra vez al abrir Progreso.
    var objetivosPuestosSolos: Bool = false

    /// De qué carpeta salió ese cálculo.
    ///
    /// Sin esto, los objetivos se quedan clavados en el plan con el que se
    /// pusieron. Al cargar un plan nuevo, el de antes sigue mandando y no hay
    /// forma de salir de él salvo borrarlos a mano. Vacío en las instalaciones
    /// de antes de este campo, que es justo lo que hace que se rehagan la
    /// primera vez.
    var objetivosDeLaCarpeta: String = ""

    /// Cómo te llamas, para el saludo de la pantalla de entrenar.
    ///
    /// Con valor por defecto y no vacío porque la app es de una sola persona:
    /// al añadir el campo, SwiftData rellena las filas que ya existían con
    /// este valor, así que el saludo sale bien sin tener que ir a escribirlo.
    var nombre: String = "Jon Andoni"

    /// Tema de color y apariencia. Como enums crudos, igual que el resto:
    /// en iOS 17 SwiftData no filtra ni ordena de forma fiable por enums.
    var temaRaw: String = Tema.porDefecto.rawValue
    var aparienciaRaw: String = AparienciaApp.sistema.rawValue

    /// Avisar con una notificación local cuando acaba el descanso.
    var notificarFinDescanso: Bool = true
    /// Vibrar al terminar el descanso.
    var vibrarFinDescanso: Bool = true
    /// Arrancar el descanso solo al marcar una serie.
    var descansoAutomatico: Bool = true

    /// Interruptor de HealthKit. Apagado por defecto: con un Apple ID gratuito
    /// la capability no se puede activar, y la app tiene que funcionar igual.
    var healthKitActivado: Bool = false

    /// Escribir una estimación de calorías en los entrenos que van a Salud.
    ///
    /// Apagado por defecto. Si entrenas con el reloj puesto, el dato real lo
    /// escribe Zepp y no hace falta estimar nada.
    var estimarCalorias: Bool = false
    /// Peso corporal en kg, para la fórmula MET. 0 = sin dato, y entonces no
    /// se estima.
    ///
    /// Es **una copia del último pesaje**, no la fuente: el historial vive en
    /// `Pesaje`. Se mantiene porque la fórmula MET y el volcado ya la leían, y
    /// porque un dato suelto es lo que esa fórmula necesita.
    var pesoCorporal: Double = 0

    /// Peso al que se apunta, en kg. 0 = sin objetivo, y entonces la app no
    /// habla de lo que falta ni de cuándo se llega: inventarse una meta sería
    /// inventarse un dato de salud.
    var objetivoPesoKg: Double = 0

    /// Mínimo de sesiones por semana por debajo del cual la semana se da por
    /// no cumplida. Dos es el suelo con el que un plan de varias semanas sigue
    /// siendo un plan; 0 apaga el seguimiento.
    var sesionesMinimasSemana: Int = ServicioConstancia.sueloPorDefecto
    /// Sesiones de una semana completa, cuando el plan tiene más días que el
    /// suelo. 0 lo apaga, y entonces cumplir el suelo es completar la semana.
    ///
    /// Es un número aparte y no sustituye al suelo. El suelo se pone bajo a
    /// propósito, para que una semana mala no rompa el plan; con un solo
    /// número no se puede a la vez tener ese colchón y ver si se hizo el plan
    /// entero.
    var sesionesSemanaCompleta: Int = 0
    /// MET del entrenamiento de fuerza. 4,5 es una sesión de hipertrofia
    /// normal con descansos.
    var metFuerza: Double = EstimadorEnergia.metPorDefecto

    /// No escribir en Salud si ya hay un entrenamiento de fuerza de otra app
    /// solapado, típicamente el que registra el reloj.
    var evitarDuplicadosEnSalud: Bool = true

    init() {
        self.idPublico = UUID()
    }

    // MARK: - Apariencia

    var tema: Tema {
        get { Tema(rawValue: temaRaw) ?? .porDefecto }
        set { temaRaw = newValue.rawValue }
    }

    var apariencia: AparienciaApp {
        get { AparienciaApp(rawValue: aparienciaRaw) ?? .sistema }
        set { aparienciaRaw = newValue.rawValue }
    }

    // MARK: - Objetivos semanales

    var objetivosSemanales: [GrupoMuscular: Int] {
        get {
            var resultado: [GrupoMuscular: Int] = [:]
            for par in objetivosSemanalesRaw {
                let trozos = par.split(separator: ":", maxSplits: 1)
                guard trozos.count == 2,
                      let grupo = GrupoMuscular(rawValue: String(trozos[0])),
                      let series = Int(trozos[1]) else { continue }
                resultado[grupo] = series
            }
            return resultado
        }
        set {
            objetivosSemanalesRaw = newValue
                .map { "\($0.key.rawValue):\($0.value)" }
                .sorted()
        }
    }

    /// Reglas de incremento con las que alimentar la lógica de progresión.
    var reglasIncremento: ReglasIncremento {
        ReglasIncremento(
            incrementoBarra: incrementoBarra,
            incrementoPolea: incrementoPolea,
            incrementoMaquina: incrementoMaquina,
            incrementoTiempo: incrementoTiempo,
            mancuernasDisponibles: mancuernasDisponibles
        )
    }

    /// La calculadora con la barra y los discos de este gimnasio.
    var calculadoraDiscos: CalculadoraDiscos {
        CalculadoraDiscos(barra: pesoBarra, discos: discosDisponibles)
    }

    // MARK: - Carga

    /// Devuelve la fila de ajustes, creándola la primera vez.
    static func cargar(en contexto: ModelContext) -> Ajustes {
        let descriptor = FetchDescriptor<Ajustes>()
        if let existentes = try? contexto.fetch(descriptor), let primero = existentes.first {
            return primero
        }
        let nuevos = Ajustes()
        contexto.insert(nuevos)
        return nuevos
    }
}
