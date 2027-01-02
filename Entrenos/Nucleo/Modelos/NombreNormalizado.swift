import Foundation

/// Cómo se comparan los nombres en toda la app.
///
/// Vivía en `Ejercicio`, que es un modelo de SwiftData, así que el núcleo no
/// podía usarlo y la rotación de rutinas habría tenido que comparar nombres a
/// su manera. Dos formas de casar el mismo nombre es como se acaba con una
/// rutina que la app encuentra en una pantalla y no en otra.
public enum NombreNormalizado {

    /// Sin mayúsculas, sin acentos y sin espacios de sobra.
    ///
    /// Los acentos se ignoran a propósito: quien escribe un JSON de rutinas o
    /// de plan no tiene por qué acertar con la tilde de «Torso B – tirón», y
    /// que no case por eso es un fallo que no se ve, solo se nota en que la
    /// rutina no sale.
    public static func de(_ texto: String) -> String {
        var limpio = texto.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "es_ES")
        )

        // Los guiones largos se igualan al normal. «Torso B – tirón» lleva el
        // que meten los editores de texto, y quien lo escribe luego a mano
        // teclea el corto: sin esto no casaban, y la rotación se reiniciaba
        // sola sin decir nada. El importador ya hacía esto mismo con los
        // rangos de repeticiones, pero no con los nombres.
        for guion in ["\u{2013}", "\u{2014}", "\u{2212}", "\u{2010}", "\u{2011}"] {
            limpio = limpio.replacingOccurrences(of: guion, with: "-")
        }

        return limpio
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }
}
