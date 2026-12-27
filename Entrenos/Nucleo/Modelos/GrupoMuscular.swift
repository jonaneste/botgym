import Foundation

/// Grupos musculares usados para contar series semanales.
///
/// El hombro va dividido en tres porque en esta rutina hay mucho volumen de
/// elevaciones laterales, face pull y pájaros, y contarlos como un solo
/// "hombro" escondería el desequilibrio.
public enum GrupoMuscular: String, Codable, CaseIterable, Sendable {
    case pecho
    case espalda
    case dorsal
    case trapecio
    case hombroAnterior
    case hombroLateral
    case hombroPosterior
    case biceps
    case triceps
    case antebrazo
    case cuadriceps
    case isquios
    case gluteo
    case gemelo
    case core
    case lumbar
    /// Un ejercicio que todavía no se ha clasificado. No es un músculo: no
    /// suma series en ningún recuento. Lo lleva lo que entra por importación
    /// sin grupo declarado, para que el usuario lo complete a mano.
    ///
    /// Va al final a propósito: el orden de declaración es el que usan las
    /// listas de la interfaz y el recuento semanal.
    case sinClasificar

    public var nombre: String {
        switch self {
        case .pecho: return "Pecho"
        case .espalda: return "Espalda"
        case .dorsal: return "Dorsal"
        case .trapecio: return "Trapecio"
        case .hombroAnterior: return "Hombro anterior"
        case .hombroLateral: return "Hombro lateral"
        case .hombroPosterior: return "Hombro posterior"
        case .biceps: return "Bíceps"
        case .triceps: return "Tríceps"
        case .antebrazo: return "Antebrazo"
        case .cuadriceps: return "Cuádriceps"
        case .isquios: return "Isquiosurales"
        case .gluteo: return "Glúteo"
        case .gemelo: return "Gemelo"
        case .core: return "Core"
        case .lumbar: return "Lumbar"
        case .sinClasificar: return "Sin clasificar"
        }
    }

    /// `false` para lo que no es un músculo y por tanto no puede sumar series.
    ///
    /// Un ejercicio sin clasificar no se reparte entre grupos ni se mete en
    /// uno cualquiera: contarlo como core hacía que una sesión de pierna
    /// importada subiera el recuento de core en silencio.
    public var cuentaEnVolumen: Bool { self != .sinClasificar }

    /// Agrupación amplia, para resúmenes de alto nivel.
    public var region: RegionCorporal {
        switch self {
        case .pecho, .espalda, .dorsal, .trapecio, .lumbar, .core:
            return .torso
        case .hombroAnterior, .hombroLateral, .hombroPosterior:
            return .hombro
        case .biceps, .triceps, .antebrazo:
            return .brazo
        case .cuadriceps, .isquios, .gluteo, .gemelo:
            return .pierna
        case .sinClasificar:
            return .sinClasificar
        }
    }
}

public enum RegionCorporal: String, Codable, CaseIterable, Sendable {
    case torso
    case hombro
    case brazo
    case pierna
    /// Región de los grupos que no son músculo. Existe para que `region` siga
    /// sin ser opcional y la biblioteca pueda agrupar lo pendiente de revisar.
    case sinClasificar

    public var nombre: String {
        switch self {
        case .torso: return "Torso"
        case .hombro: return "Hombro"
        case .brazo: return "Brazo"
        case .pierna: return "Pierna"
        case .sinClasificar: return "Sin clasificar"
        }
    }
}

extension RegionCorporal {
    /// La región que más series se lleva, para dar color a una rutina.
    ///
    /// El empate se rompe por el orden de `allCases` y no por el del
    /// diccionario: Swift aleatoriza el recorrido de un `Dictionary` en cada
    /// instancia, así que un `max(by:)` a pelo pintaba la misma rutina de un
    /// color en la tarjeta de «hoy toca» y de otro en la lista de abajo, y lo
    /// cambiaba al reabrir la app.
    ///
    /// `sinClasificar` queda fuera porque no es una región, es lo que falta
    /// por clasificar: si diese color, una rutina recién importada se teñiría
    /// de algo que nadie ha decidido.
    public static func dominante(porSeries series: [RegionCorporal: Int]) -> RegionCorporal? {
        let candidatas = series.filter { $0.key != .sinClasificar && $0.value > 0 }
        guard !candidatas.isEmpty else { return nil }
        return candidatas.sorted {
            $0.value != $1.value ? $0.value > $1.value : orden($0.key) < orden($1.key)
        }.first?.key
    }

    private static func orden(_ region: RegionCorporal) -> Int {
        allCases.firstIndex(of: region) ?? allCases.count
    }
}
