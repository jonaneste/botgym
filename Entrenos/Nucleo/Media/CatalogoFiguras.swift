import Foundation

/// Qué ejercicios tienen figura 3D y con qué nombre de fichero.
///
/// Vive en el núcleo para que un test pueda comprobar que todas las claves
/// casan con ejercicios de la semilla: un nombre mal escrito aquí no rompe
/// nada, simplemente deja al ejercicio sin vídeo, y eso no se ve.
public enum CatalogoFiguras {

    /// Nombre normalizado del ejercicio -> base del fichero, sin extensión.
    ///
    /// Dos nombres solo comparten figura cuando el gesto y el material son el
    /// mismo: el jalón con agarre neutro vale para el jalón al pecho, pero las
    /// elevaciones en polea no valen para las de mancuerna, porque lo que se
    /// ve en el vídeo es de dónde tira el peso.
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
        "Remo con barra": "remo-con-barra",
        "Peso muerto rumano": "peso-muerto-rumano",
        "Peso muerto": "peso-muerto",
        "Elevaciones laterales": "elevaciones-laterales",
        "Plancha": "plancha",
        "Jalón al pecho": "jalon-al-pecho",
        "Jalón con agarre neutro": "jalon-al-pecho",
        "Face pull": "face-pull",
        "Pallof press": "pallof-press",
        "Press inclinado con mancuernas": "press-inclinado-mancuernas",
        "Press inclinado con mancuernas, agarre neutro": "press-inclinado-mancuernas",
        "Curl con barra": "curl-con-barra",
        "Curl martillo": "curl-martillo",
        "Pájaros": "pajaros",
        "Dominadas agarre neutro (o jalón)": "dominadas-neutro",
        "Remo en polea sentado": "remo-en-polea-sentado",
        "Gemelo de pie": "gemelo-de-pie",
        "Prensa": "prensa",
        "Curl femoral": "curl-femoral",
        "Extensión de cuádriceps": "extension-cuadriceps",
        "Máquina de pecho": "maquina-de-pecho",
        "Hip thrust": "hip-thrust",
        "Rueda abdominal": "rueda-abdominal",
        "Extensión de tríceps en polea": "extension-triceps-polea",
    ]

    /// `nil` si ese ejercicio todavía no tiene figura.
    public static func clave(de nombre: String) -> String? {
        claves[NombreNormalizado.de(nombre)]
    }
}
