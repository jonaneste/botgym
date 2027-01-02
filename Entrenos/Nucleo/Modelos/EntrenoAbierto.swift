import Foundation

/// Qué hacer con un entreno que se quedó abierto.
///
/// La app guarda el entreno en SwiftData desde el primer instante y lo retoma
/// al abrirla, que es justo lo que tiene que hacer: cerrar la app a mitad de
/// una serie no puede perder nada. Pero «a mitad de una serie» y «lo dejé
/// abierto hace dos meses» son dos cosas distintas, y el código las trataba
/// igual: el entreno seguía en curso y el cronómetro seguía sumando, así que
/// la pantalla llegó a enseñar **1877:21:00** en el hueco de TIEMPO.
///
/// Eso no es solo feo. Al cerrarlo, esa duración entraría en el historial, en
/// la media de duración y en lo que se escribe en Salud, y una sesión de 78
/// días desplaza cualquier media para siempre.
public enum EntrenoAbierto {

    /// A partir de aquí, un entreno abierto se da por abandonado.
    ///
    /// Seis horas es largo de sobra para cualquier sesión de verdad, incluida
    /// una con una pausa para comer, y corto de sobra para que un entreno de
    /// ayer no se retome hoy como si siguiera vivo.
    public static let horasHastaAbandonado: Double = 6

    public static var margenAbandono: TimeInterval { horasHastaAbandonado * 3600 }

    /// `true` si lleva abierto más de la cuenta.
    public static func estaAbandonado(inicio: Date, ahora: Date = Date()) -> Bool {
        ahora.timeIntervalSince(inicio) > margenAbandono
    }

    /// La duración que se puede enseñar y guardar sin mentir.
    ///
    /// Terminado, la de verdad. En curso y dentro del margen, lo que lleva
    /// corriendo. En curso y abandonado, **el margen**: no se sabe cuánto duró
    /// de verdad, pero se sabe que no fueron 78 días, y un tope conocido es
    /// más honesto que un número que crece solo.
    ///
    /// Una `fechaFin` anterior al inicio —un reloj movido, un archivo
    /// importado— daría una duración negativa, que luego acaba en un
    /// `Int(...)` y en una gráfica. Se recorta a cero.
    public static func duracionCreible(
        inicio: Date,
        fin: Date?,
        ahora: Date = Date()
    ) -> TimeInterval {
        if let fin {
            return max(0, fin.timeIntervalSince(inicio))
        }
        let transcurrido = ahora.timeIntervalSince(inicio)
        guard transcurrido > 0 else { return 0 }
        return min(transcurrido, margenAbandono)
    }

    /// La `fechaFin` con la que cerrar un entreno abandonado, para que su
    /// duración sea la creíble y no la del calendario.
    public static func fechaFinAlCerrar(
        inicio: Date,
        ahora: Date = Date()
    ) -> Date {
        guard estaAbandonado(inicio: inicio, ahora: ahora) else { return ahora }
        return inicio.addingTimeInterval(margenAbandono)
    }
}
