import Foundation

/// Encuentra en el paquete de la app el vídeo y el icono de cada ejercicio.
///
/// Los ficheros van en `Entrenos/Recursos/Figuras3D`, que el proyecto copia
/// tal cual al paquete. Si falta uno, la vista se queda con el símbolo de
/// siempre: una figura es un adorno, nunca un requisito.
enum FigurasEjercicio {

    static func video(para nombre: String) -> URL? {
        guard let clave = CatalogoFiguras.clave(de: nombre) else { return nil }
        return Bundle.main.url(forResource: clave, withExtension: "mp4", subdirectory: "Figuras3D")
            ?? Bundle.main.url(forResource: clave, withExtension: "mp4")
    }

    static func icono(para nombre: String) -> URL? {
        guard let clave = CatalogoFiguras.clave(de: nombre) else { return nil }
        return Bundle.main.url(forResource: "\(clave)-icono", withExtension: "png",
                               subdirectory: "Figuras3D")
            ?? Bundle.main.url(forResource: "\(clave)-icono", withExtension: "png")
    }

    static func hayFigura(para nombre: String) -> Bool {
        video(para: nombre) != nil
    }
}
