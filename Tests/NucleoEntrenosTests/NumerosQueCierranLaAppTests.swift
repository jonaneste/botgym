import XCTest
@testable import NucleoEntrenos

/// Valores que **atrapan** al convertirlos a `Int`, y por tanto cierran la app
/// sin posibilidad de capturarlo.
///
/// No son casos de laboratorio: el JSON lo escribe cualquiera fuera de la app
/// y la importación corre sola al arrancar, así que un número absurdo en un
/// archivo de la carpeta cerraría la app en cada arranque y no habría forma de
/// salir desde dentro.
final class NumerosQueCierranLaAppTests: XCTestCase {

    // MARK: - Enteros que llegan del JSON

    func testUnNumeroQueNoCabeEnIntSeRechaza() {
        XCTAssertNil(LectorRutinasJSON.enteroDe(1e30))
        XCTAssertNil(LectorRutinasJSON.enteroDe(-1e30))
    }

    func testInfinitoYNaNSeRechazan() {
        XCTAssertNil(LectorRutinasJSON.enteroDe(Double.infinity))
        XCTAssertNil(LectorRutinasJSON.enteroDe(-Double.infinity))
        XCTAssertNil(LectorRutinasJSON.enteroDe(Double.nan))
    }

    func testLosNumerosNormalesSiguenEntrando() {
        XCTAssertEqual(LectorRutinasJSON.enteroDe(3), 3)
        XCTAssertEqual(LectorRutinasJSON.enteroDe(3.0), 3)
        XCTAssertEqual(LectorRutinasJSON.enteroDe("12"), 12)
        XCTAssertEqual(LectorRutinasJSON.enteroDe(0.0), 0)
        XCTAssertEqual(LectorRutinasJSON.enteroDe(-5.0), -5)
    }

    /// Lo que ya hacía: un decimal de verdad no es un entero.
    func testUnDecimalSigueRechazandose() {
        XCTAssertNil(LectorRutinasJSON.enteroDe(3.5))
        XCTAssertNil(LectorRutinasJSON.enteroDe("3,5"))
    }

    // MARK: - Ritmo de carrera

    func testUnRitmoInfinitoNoSePinta() {
        XCTAssertNil(Carrera.textoDeRitmo(.infinity))
        XCTAssertNil(Carrera.textoDeRitmo(.nan))
    }

    func testUnRitmoEnormeNoCierraLaApp() {
        XCTAssertNotNil(Carrera.textoDeRitmo(1e300))
    }

    func testUnRitmoNegativoNoSePinta() {
        XCTAssertNil(Carrera.textoDeRitmo(-60))
    }

    func testElRitmoNormalSeEscribeComoSiempre() {
        XCTAssertEqual(Carrera.textoDeRitmo(312), "5:12")
        XCTAssertEqual(Carrera.textoDeRitmo(300), "5:00")
    }

    /// El caso que obliga a redondear antes de dividir: 359,6 s/km son 6:00,
    /// no 5:60.
    func testSeRedondeaAntesDeDividir() {
        XCTAssertEqual(Carrera.textoDeRitmo(359.6), "6:00")
    }
}
