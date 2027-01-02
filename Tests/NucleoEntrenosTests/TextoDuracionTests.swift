import XCTest
@testable import NucleoEntrenos

final class TextoDuracionTests: XCTestCase {

    // MARK: - Una duración sola

    func testPorDebajoDelMinutoVaEnSegundos() {
        XCTAssertEqual(TextoDuracion.sola(45), "45 s")
        XCTAssertEqual(TextoDuracion.sola(59), "59 s")
        XCTAssertEqual(TextoDuracion.sola(1), "1 s")
    }

    func testElMinutoJustoYaVaEnMinutos() {
        XCTAssertEqual(TextoDuracion.sola(60), "1 min")
        XCTAssertEqual(TextoDuracion.sola(300), "5 min")
        XCTAssertEqual(TextoDuracion.sola(600), "10 min")
    }

    /// Minuto y medio en minutos sería "1,5 min", que se lee peor que el
    /// número de segundos.
    func testLoQueNoEsMinutoEnteroSeQuedaEnSegundos() {
        XCTAssertEqual(TextoDuracion.sola(90), "90 s")
        XCTAssertEqual(TextoDuracion.sola(150), "150 s")
    }

    func testCeroNoDiceCeroMinutos() {
        XCTAssertEqual(TextoDuracion.sola(0), "0 s")
    }

    /// Un negativo no debería llegar nunca, pero si llega no se pinta.
    func testUnNegativoSeTrataComoCero() {
        XCTAssertEqual(TextoDuracion.sola(-30), "0 s")
    }

    // MARK: - Rangos

    func testUnRangoDeSegundos() {
        XCTAssertEqual(TextoDuracion.rango(30, 45), "30-45 s")
    }

    func testUnRangoDeMinutosEnteros() {
        XCTAssertEqual(TextoDuracion.rango(180, 240), "3-4 min")
        XCTAssertEqual(TextoDuracion.rango(300, 420), "5-7 min")
        XCTAssertEqual(TextoDuracion.rango(480, 600), "8-10 min")
    }

    /// Mezclar unidades dentro del mismo rango engañaría, así que manda el
    /// extremo que no es redondo y los dos van en segundos.
    func testSiUnExtremoNoEsMinutoEnteroElRangoVaEnSegundos() {
        XCTAssertEqual(TextoDuracion.rango(60, 90), "60-90 s")
        XCTAssertEqual(TextoDuracion.rango(90, 120), "90-120 s")
    }

    func testUnRangoConLosDosExtremosIgualesEsUnaDuracionSola() {
        XCTAssertEqual(TextoDuracion.rango(60, 60), "1 min")
        XCTAssertEqual(TextoDuracion.rango(45, 45), "45 s")
    }

    func testUnRangoDelRevesSeOrdenaSolo() {
        XCTAssertEqual(TextoDuracion.rango(420, 300), "5-7 min")
        XCTAssertEqual(TextoDuracion.rango(45, 30), "30-45 s")
    }

    // MARK: - Cómo queda en el objetivo del ejercicio

    /// Los casos tal y como vienen en las rutinas de empuje, tirón y pierna.
    func testElObjetivoDeUnEjercicioPorTiempoSeLeeEnMinutos() {
        let calentamiento = ObjetivoEjercicio(
            series: 1, objetivoMin: 300, objetivoMax: 420, descansoSegundos: 0)
        XCTAssertEqual(calentamiento.textoRango(tipo: .tiempo), "5-7 min")

        let movilidad = ObjetivoEjercicio(
            series: 1, objetivoMin: 180, objetivoMax: 240, descansoSegundos: 60)
        XCTAssertEqual(movilidad.textoRango(tipo: .tiempo), "3-4 min")

        let intervalos = ObjetivoEjercicio(
            series: 1, objetivoMin: 60, objetivoMax: 60, descansoSegundos: 90)
        XCTAssertEqual(intervalos.textoRango(tipo: .tiempo), "1 min")
    }

    func testLaPlanchaSigueEnSegundos() {
        let plancha = ObjetivoEjercicio(
            series: 1, objetivoMin: 30, objetivoMax: 45, descansoSegundos: 60)
        XCTAssertEqual(plancha.textoRango(tipo: .tiempo), "30-45 s")
    }

    /// Lo de siempre no cambia: las repeticiones no llevan unidad.
    func testLasRepeticionesSiguenIgual() {
        let fuerza = ObjetivoEjercicio(
            series: 1, objetivoMin: 8, objetivoMax: 10, descansoSegundos: 180)
        XCTAssertEqual(fuerza.textoRango(tipo: .repeticiones), "8-10")

        let exactas = ObjetivoEjercicio(
            series: 1, objetivoMin: 15, objetivoMax: 15, descansoSegundos: 60)
        XCTAssertEqual(exactas.textoRango(tipo: .repeticiones), "15")
    }

    func testSinRangoSigueDiciendoLibre() {
        let libre = ObjetivoEjercicio(
            series: 1, objetivoMin: nil, objetivoMax: nil, descansoSegundos: 90)
        XCTAssertEqual(libre.textoRango(tipo: .tiempo), "libre")
        XCTAssertEqual(libre.textoRango(tipo: .repeticiones), "libre")
    }
}
