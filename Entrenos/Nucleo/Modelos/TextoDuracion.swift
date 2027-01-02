import Foundation

/// Cómo se escribe una duración que el usuario lee de un vistazo.
///
/// Los ejercicios por tiempo se guardan siempre en segundos, porque es lo que
/// se teclea y lo que cuenta el temporizador. Pero escribirlos en segundos se
/// lee mal en cuanto pasan del minuto: delante del rack, «300-420 s» hay que
/// dividirlo mentalmente, mientras que «5-7 min» se entiende solo. Pasa en
/// todos los calentamientos y en todo el cardio, así que es casi la mitad de
/// las líneas de una rutina con cardio dentro.
///
/// Solo se pasa a minutos cuando **todos** los extremos son minutos enteros.
/// Un rango con un lado redondo y otro no se quedaría en «1-1,5 min», que se
/// lee peor que «60-90 s», y mezclar unidades dentro del mismo rango sería
/// directamente engañoso.
public enum TextoDuracion: Sendable {

    /// Una duración suelta: "45 s", "5 min".
    public static func sola(_ segundos: Int) -> String {
        let s = max(0, segundos)
        guard esMinutoEntero(s) else { return "\(s) s" }
        return "\(s / 60) min"
    }

    /// Un rango: "30-45 s", "5-7 min", o la duración sola si coinciden.
    public static func rango(_ suelo: Int, _ tope: Int) -> String {
        let a = max(0, min(suelo, tope))
        let b = max(0, max(suelo, tope))
        if a == b { return sola(a) }
        guard esMinutoEntero(a), esMinutoEntero(b) else { return "\(a)-\(b) s" }
        return "\(a / 60)-\(b / 60) min"
    }

    /// A partir del minuto y justo: por debajo, los segundos se leen mejor
    /// tal cual, y «0 min» no diría nada.
    private static func esMinutoEntero(_ segundos: Int) -> Bool {
        segundos >= 60 && segundos % 60 == 0
    }
}
