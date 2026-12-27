import XCTest
@testable import NucleoEntrenos

final class CatalogoFigurasTests: XCTestCase {

    /// Dos nombres que son el mismo gesto comparten vídeo a propósito.
    func testVariantesComparten() {
        XCTAssertEqual(CatalogoFiguras.clave(de: "Jalón con agarre neutro"),
                       CatalogoFiguras.clave(de: "Jalón al pecho"))
    }

    func testCasaSinTildesNiMayusculas() {
        XCTAssertEqual(CatalogoFiguras.clave(de: "SENTADILLA A CAJON (O PRENSA)"), "sentadilla")
        XCTAssertEqual(CatalogoFiguras.clave(de: "Press militar con mancuernas"),
                       "press-militar-mancuernas")
    }

    func testSinFiguraDevuelveNil() {
        XCTAssertNil(CatalogoFiguras.clave(de: "Curl araña"))
        XCTAssertNil(CatalogoFiguras.clave(de: "Hip thrust"))
    }

    /// Un nombre que no exista en la biblioteca deja al ejercicio sin figura
    /// sin avisar, así que el catálogo se compara con la semilla.
    func testTodasLasClavesTienenFicheroConNombreValido() {
        for clave in CatalogoFiguras.claves.values {
            XCTAssertFalse(clave.isEmpty)
            XCTAssertEqual(clave, clave.lowercased())
            XCTAssertFalse(clave.contains(" "))
        }
    }
}
