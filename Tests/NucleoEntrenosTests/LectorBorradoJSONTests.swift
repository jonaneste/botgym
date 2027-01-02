import XCTest
@testable import NucleoEntrenos

final class LectorBorradoJSONTests: XCTestCase {

    func testSeLeeUnBorradoCompleto() throws {
        let json = """
        { "version": 1, "borrar": {
            "carpetas": ["Media maratón"],
            "rutinas": ["Lunes – Empuje"],
            "entrenosVacios": true
        } }
        """
        let borrado = try LectorBorradoJSON.leer(json)
        XCTAssertEqual(borrado.carpetas, ["Media maratón"])
        XCTAssertEqual(borrado.rutinas, ["Lunes – Empuje"])
        XCTAssertTrue(borrado.entrenosVacios)
        XCTAssertFalse(borrado.estaVacio)
    }

    func testUnaSolaClaveBasta() throws {
        let json = "{ \"version\": 1, \"borrar\": { \"carpetas\": [\"Vieja\"] } }"
        let borrado = try LectorBorradoJSON.leer(json)
        XCTAssertEqual(borrado.carpetas, ["Vieja"])
        XCTAssertTrue(borrado.rutinas.isEmpty)
        XCTAssertFalse(borrado.entrenosVacios)
    }

    func testSeLimpianLosEspacios() throws {
        let json = "{ \"version\": 1, \"borrar\": { \"rutinas\": [\"  Lunes  \"] } }"
        XCTAssertEqual(try LectorBorradoJSON.leer(json).rutinas, ["Lunes"])
    }

    func testUnBorradoQueNoNombraNadaSeRechaza() {
        // Casi siempre es una clave mal escrita. Aceptarlo en silencio se
        // llevaría el archivo de la bandeja sin hacer lo que pedía.
        let json = "{ \"version\": 1, \"borrar\": {} }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json)) { error in
            XCTAssertEqual((error as? ErrorImportacion)?.ruta, "borrar")
        }
    }

    func testUnNombreVacioSeRechaza() {
        // Un nombre vacío podría casar con cualquier cosa según cómo se
        // compare, y en un borrado eso no se puede permitir.
        let json = "{ \"version\": 1, \"borrar\": { \"carpetas\": [\"\"] } }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json)) { error in
            XCTAssertEqual((error as? ErrorImportacion)?.ruta, "borrar.carpetas[0]")
        }
    }

    func testUnNombreQueNoEsTextoSeRechaza() {
        let json = "{ \"version\": 1, \"borrar\": { \"rutinas\": [3] } }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json)) { error in
            XCTAssertEqual((error as? ErrorImportacion)?.ruta, "borrar.rutinas[0]")
        }
    }

    func testDemasiadosNombresSeRechazan() {
        let lista = (0..<60).map { "\"R\($0)\"" }.joined(separator: ",")
        let json = "{ \"version\": 1, \"borrar\": { \"rutinas\": [\(lista)] } }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json))
    }

    func testEntrenosVaciosTieneQueSerBooleano() {
        let json = "{ \"version\": 1, \"borrar\": { \"entrenosVacios\": \"sí\" } }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json)) { error in
            XCTAssertEqual((error as? ErrorImportacion)?.ruta, "borrar.entrenosVacios")
        }
    }

    func testEntrenosVaciosEnFalsoNoBastaPorSiSolo() {
        let json = "{ \"version\": 1, \"borrar\": { \"entrenosVacios\": false } }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json))
    }

    func testUnaVersionDistintaSeRechaza() {
        let json = "{ \"version\": 2, \"borrar\": { \"carpetas\": [\"X\"] } }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json)) { error in
            XCTAssertEqual((error as? ErrorImportacion)?.ruta, "version")
        }
    }

    // MARK: - Que no se confunda con los otros dos formatos

    func testUnJsonDeRutinasNoSeLeeComoBorrado() {
        let json = "{ \"version\": 1, \"rutinas\": [{ \"nombre\": \"R\", \"ejercicios\": [{ \"nombre\": \"E\", \"series\": 3 }] }] }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json)) { error in
            XCTAssertEqual((error as? ErrorImportacion)?.ruta, "borrar")
        }
    }

    func testUnJsonDePlanNoSeLeeComoBorrado() {
        let json = "{ \"version\": 1, \"plan\": { \"nombre\": \"P\", \"dias\": [{ \"fecha\": \"2026-10-13\", \"tipo\": \"gimnasio\" }] } }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json)) { error in
            XCTAssertEqual((error as? ErrorImportacion)?.ruta, "borrar")
        }
    }

    func testUnJsonDeBorradoNoSeLeeComoRutinasNiComoPlan() {
        // Los tres comparten carpeta: el que borra no se puede colar por los
        // otros dos lectores, ni al revés.
        let json = "{ \"version\": 1, \"borrar\": { \"carpetas\": [\"X\"] } }"
        XCTAssertThrowsError(try LectorRutinasJSON.leer(json))
        XCTAssertThrowsError(try LectorPlanJSON.leer(json))
    }

    func testSeLeenLosEjerciciosDuplicados() throws {
        let json = "{ \"version\": 1, \"borrar\": { \"ejerciciosDuplicados\": true } }"
        let borrado = try LectorBorradoJSON.leer(json)
        XCTAssertTrue(borrado.ejerciciosDuplicados)
        XCTAssertFalse(borrado.estaVacio)
    }

    func testEjerciciosDuplicadosNoAdmiteTexto() {
        let json = "{ \"version\": 1, \"borrar\": { \"ejerciciosDuplicados\": \"sí\" } }"
        XCTAssertThrowsError(try LectorBorradoJSON.leer(json)) { error in
            XCTAssertEqual((error as? ErrorImportacion)?.ruta, "borrar.ejerciciosDuplicados")
        }
    }

    func testUnUnoNumericoCuentaComoTrue() throws {
        // `JSONSerialization` entrega los números como `NSNumber`, que puentea
        // a `Bool`, así que un 1 pasa por true. Se deja así en vez de pelearse
        // con el puente: lo que decide qué se borra son las claves presentes,
        // y aquí el 1 significa exactamente lo que parece.
        let json = "{ \"version\": 1, \"borrar\": { \"ejerciciosDuplicados\": 1 } }"
        XCTAssertTrue(try LectorBorradoJSON.leer(json).ejerciciosDuplicados)
    }

    // MARK: - Planes

    func testLeeLosPlanes() throws {
        let borrado = try LectorBorradoJSON.leer("""
        {"version": 1, "borrar": {"planes": ["Media maratón Vitoria-Gasteiz"]}}
        """)
        XCTAssertEqual(borrado.planes, ["Media maratón Vitoria-Gasteiz"])
        XCTAssertTrue(borrado.carpetas.isEmpty)
        XCTAssertFalse(borrado.estaVacio)
    }

    func testUnArchivoSoloConPlanesNoEstaVacio() throws {
        let borrado = try LectorBorradoJSON.leer("""
        {"version": 1, "borrar": {"planes": ["Uno"]}}
        """)
        XCTAssertFalse(borrado.estaVacio)
    }

    func testUnPlanConNombreVacioSeRechaza() {
        // Un nombre vacío casaría con los días que no llevan plan apuntado.
        XCTAssertThrowsError(try LectorBorradoJSON.leer("""
        {"version": 1, "borrar": {"planes": ["  "]}}
        """))
    }

    func testLasListasVaciasSiguenSiendoUnArchivoVacio() {
        XCTAssertThrowsError(try LectorBorradoJSON.leer("""
        {"version": 1, "borrar": {"carpetas": [], "rutinas": [], "planes": []}}
        """))
    }
}
