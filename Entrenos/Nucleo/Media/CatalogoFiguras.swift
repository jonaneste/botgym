import Foundation

/// Qué ejercicios tienen figura 3D y con qué nombre de fichero.
///
/// Vive en el núcleo para que un test pueda comprobar que todas las claves
/// casan con ejercicios de la semilla: un nombre mal escrito aquí no rompe
/// nada, simplemente deja al ejercicio sin vídeo, y eso no se ve.
public enum CatalogoFiguras {

    /// Nombre normalizado del ejercicio -> base del fichero, sin extensión.
    ///
    /// Los ficheros son `<clave>.mp4` (bucle de la ejecución) y
    /// `<clave>-icono.png` (fotograma suelto para las listas).
    public static let claves: [String: String] = Dictionary(
        uniqueKeysWithValues: porNombre.map { (NombreNormalizado.de($0.key), $0.value) }
    )

    private static let porNombre: [String: String] = [
        "Sentadilla": "sentadilla",
        "Sentadilla a cajón (o prensa)": "sentadilla",
        "Press militar con mancuernas": "press-militar-mancuernas",
        "Press banca con barra": "press-banca",
    ]

    /// `nil` si ese ejercicio todavía no tiene figura.
    public static func clave(de nombre: String) -> String? {
        claves[NombreNormalizado.de(nombre)]
    }
}
