import XCTest
@testable import NucleoEntrenos

final class EntrenoAbiertoTests: XCTestCase {

    private let inicio = Date(timeIntervalSince1970: 1_760_000_000)

    private func mas(_ horas: Double) -> Date {
        inicio.addingTimeInterval(horas * 3600)
    }

    // MARK: - Abandonado

    func testUnEntrenoRecienEmpezadoNoEstaAbandonado() {
        XCTAssertFalse(EntrenoAbierto.estaAbandonado(inicio: inicio, ahora: mas(0.5)))
    }

    /// Una sesión larga con pausa sigue siendo una sesión.
    func testUnaSesionDeDosHorasNoEstaAbandonada() {
        XCTAssertFalse(EntrenoAbierto.estaAbandonado(inicio: inicio, ahora: mas(2)))
    }

    func testJustoEnElMargenTodaviaNoEstaAbandonado() {
        XCTAssertFalse(EntrenoAbierto.estaAbandonado(inicio: inicio, ahora: mas(6)))
    }

    func testPasadoElMargenSiEstaAbandonado() {
        XCTAssertTrue(EntrenoAbierto.estaAbandonado(inicio: inicio, ahora: mas(6.1)))
    }

    /// El caso que lo destapó: el entreno del simulador llevaba 78 días.
    func testElEntrenoDeHaceDosMesesEstaAbandonado() {
        XCTAssertTrue(EntrenoAbierto.estaAbandonado(inicio: inicio, ahora: mas(24 * 78)))
    }

    // MARK: - Duración creíble

    func testTerminadoValeLaDuracionDeVerdad() {
        let duracion = EntrenoAbierto.duracionCreible(
            inicio: inicio, fin: mas(1.25), ahora: mas(50)
        )
        XCTAssertEqual(duracion, 1.25 * 3600, accuracy: 0.001)
    }

    func testEnCursoYDentroDelMargenCuentaLoQueLleva() {
        let duracion = EntrenoAbierto.duracionCreible(
            inicio: inicio, fin: nil, ahora: mas(1.5)
        )
        XCTAssertEqual(duracion, 1.5 * 3600, accuracy: 0.001)
    }

    /// 1877 horas no se enseñan ni se guardan: el tope es el margen.
    func testAbandonadoSeRecortaAlMargen() {
        let duracion = EntrenoAbierto.duracionCreible(
            inicio: inicio, fin: nil, ahora: mas(24 * 78)
        )
        XCTAssertEqual(duracion, EntrenoAbierto.margenAbandono, accuracy: 0.001)
    }

    /// Un reloj movido hacia atrás daría una duración negativa, y de ahí pasa
    /// a un `Int(...)` y a una gráfica.
    func testUnaDuracionNegativaSeRecortaACero() {
        XCTAssertEqual(
            EntrenoAbierto.duracionCreible(inicio: inicio, fin: mas(-3), ahora: mas(1)),
            0
        )
        XCTAssertEqual(
            EntrenoAbierto.duracionCreible(inicio: inicio, fin: nil, ahora: mas(-3)),
            0
        )
    }

    // MARK: - Cerrar

    func testCerrarUnEntrenoNormalLoCierraAhora() {
        let fin = EntrenoAbierto.fechaFinAlCerrar(inicio: inicio, ahora: mas(1.5))
        XCTAssertEqual(fin, mas(1.5))
    }

    /// Cerrar el abandonado no puede meter 78 días en el historial: se cierra
    /// en el margen, que es el único número defendible.
    func testCerrarUnEntrenoAbandonadoNoMeteDosMesesEnElHistorial() {
        let fin = EntrenoAbierto.fechaFinAlCerrar(inicio: inicio, ahora: mas(24 * 78))
        XCTAssertEqual(fin, inicio.addingTimeInterval(EntrenoAbierto.margenAbandono))
        XCTAssertEqual(
            EntrenoAbierto.duracionCreible(inicio: inicio, fin: fin),
            EntrenoAbierto.margenAbandono,
            accuracy: 0.001
        )
    }
}
