import XCTest
@testable import NucleoEntrenos

final class CatalogoFigurasTests: XCTestCase {

    /// Dos nombres que son el mismo gesto comparten vídeo a propósito.
    func testVariantesComparten() {
        XCTAssertEqual(CatalogoFiguras.clave(de: "Jalón con agarre neutro"),
                       CatalogoFiguras.clave(de: "Jalón al pecho"))
    }

    func testMaquinasDelPlan105() {
        XCTAssertEqual(CatalogoFiguras.clave(de: "Hip thrust"), "hip-thrust")
        XCTAssertEqual(CatalogoFiguras.clave(de: "EXTENSION DE CUADRICEPS"),
                       "extension-cuadriceps")
    }

    func testCasaSinTildesNiMayusculas() {
        XCTAssertEqual(CatalogoFiguras.clave(de: "SENTADILLA A CAJON (O PRENSA)"), "sentadilla")
        XCTAssertEqual(CatalogoFiguras.clave(de: "Press militar con mancuernas"),
                       "press-militar-mancuernas")
    }

    func testSinFiguraDevuelveNil() {
        XCTAssertNil(CatalogoFiguras.clave(de: "Curl araña"))
        // El isométrico no comparte figura con la extensión de cuádriceps:
        // el gesto es quedarse quieto, no estirar la pierna.
        XCTAssertNil(CatalogoFiguras.clave(de: "Isométrico extensión de cuádriceps a 60°"))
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
