import Foundation
import SwiftData

/// Un pesaje corporal.
///
/// Hasta ahora el peso era **un solo número** en `Ajustes`, puesto ahí para la
/// fórmula MET de las calorías. Para eso bastaba, pero con un plan de bajar de
/// peso la pregunta no es cuánto pesas: es hacia dónde vas. Un número que se
/// sobrescribe no tiene tendencia, así que cada pesaje se guarda como una fila
/// y `Ajustes.pesoCorporal` pasa a ser la copia del último, para no romper lo
/// que ya la usaba.
@Model
final class Pesaje {
    var idPublico: UUID = UUID()
    var fecha: Date = Date()
    /// Kilos. Siempre mayor que cero.
    var kg: Double = 0
    var notas: String = ""

    init(fecha: Date = Date(), kg: Double, notas: String = "") {
        self.idPublico = UUID()
        self.fecha = fecha
        self.kg = kg
        self.notas = notas
    }

    /// Como lo lee el núcleo, que no conoce SwiftData.
    var valor: PesajeValor {
        PesajeValor(id: idPublico, fecha: fecha, kg: kg)
    }
}
