import XCTest
@testable import NucleoEntrenos

final class ServicioConstanciaTests: XCTestCase {

    private let calendario = CalendarioEntrenos.es

    /// 5 de octubre de 2026 es lunes; el 19 también.
    private func fecha(_ dia: Int, _ mes: Int = 10, _ año: Int = 2026) -> Date {
        var componentes = DateComponents()
        componentes.year = año
        componentes.month = mes
        componentes.day = dia
        componentes.hour = 19
        return calendario.date(from: componentes)!
    }

    private func lunes(_ dia: Int) -> Date {
        CalendarioEntrenos.inicioDeSemana(de: fecha(dia), calendario: calendario)
    }

    // MARK: - Cuenta por semana

    func testCuentaLasSesionesDeCadaSemana() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(5), fecha(7), fecha(10), fecha(13)],
            semanas: 2,
            hasta: fecha(16)
        )
        XCTAssertEqual(semanas.count, 2)
        XCTAssertEqual(semanas[0].inicioSemana, lunes(5))
        XCTAssertEqual(semanas[0].sesiones, 3)
        XCTAssertEqual(semanas[1].sesiones, 1)
    }

    func testLasSemanasVanDeLaMasAntiguaALaMasReciente() {
        let semanas = ServicioConstancia.ultimasSemanas([], semanas: 3, hasta: fecha(19))
        XCTAssertEqual(semanas.map(\.inicioSemana), [lunes(5), lunes(12), lunes(19)])
    }

    /// Una semana sin entrenos sale igual, con cero. Aquí sí: la pregunta es
    /// justo si fue o no fue, y ocultarla sería esconder la respuesta.
    func testLaSemanaSinEntrenosSaleConCero() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(19)],
            semanas: 3,
            hasta: fecha(19)
        )
        XCTAssertEqual(semanas.map(\.sesiones), [0, 0, 1])
    }

    // MARK: - Suelo

    func testCumpleAlLlegarAlSuelo() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(5), fecha(7)],
            semanas: 1,
            suelo: 2,
            hasta: fecha(9)
        )
        XCTAssertTrue(semanas[0].cumplida)
        XCTAssertEqual(semanas[0].faltan, 0)
    }

    func testLoQueFaltaNuncaEsNegativo() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(5), fecha(6), fecha(7), fecha(8)],
            semanas: 1,
            suelo: 2,
            hasta: fecha(9)
        )
        XCTAssertEqual(semanas[0].faltan, 0)
    }

    func testDiceCuantasFaltan() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(5)],
            semanas: 1,
            suelo: 3,
            hasta: fecha(9)
        )
        XCTAssertEqual(semanas[0].faltan, 2)
    }

    func testElSueloPorDefectoSonDos() {
        XCTAssertEqual(ServicioConstancia.sueloPorDefecto, 2)
        let semanas = ServicioConstancia.ultimasSemanas([], semanas: 1, hasta: fecha(9))
        XCTAssertEqual(semanas[0].suelo, 2)
    }

    func testUnSueloNegativoNoRompeLasCuentas() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [],
            semanas: 1,
            suelo: -5,
            hasta: fecha(9)
        )
        XCTAssertEqual(semanas[0].suelo, 0)
        XCTAssertTrue(semanas[0].cumplida)
    }

    // MARK: - Semana en curso

    /// La semana en curso se marca para que no se pinte como incumplida el
    /// lunes por la mañana, cuando todavía puede llegar.
    func testLaSemanaEnCursoSeMarca() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(19)],
            semanas: 2,
            hasta: fecha(20)
        )
        XCTAssertFalse(semanas[0].enCurso)
        XCTAssertTrue(semanas[1].enCurso)
    }

    // MARK: - Racha

    func testLaRachaCuentaLasSemanasCumplidasSeguidas() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(5), fecha(7), fecha(12), fecha(14)],
            semanas: 3,
            suelo: 2,
            hasta: fecha(20)
        )
        // Las del 5 y el 12 están cerradas y cumplidas; la del 19 está en curso.
        XCTAssertEqual(ServicioConstancia.racha(semanas), 2)
    }

    func testLaRachaSeCortaEnLaPrimeraSemanaSinCumplir() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(5), fecha(7), fecha(12), fecha(19), fecha(21)],
            semanas: 4,
            suelo: 2,
            hasta: fecha(27)
        )
        // La del 12 se quedó en una sesión: la racha es solo la del 19.
        XCTAssertEqual(ServicioConstancia.racha(semanas), 1)
    }

    /// La semana en curso no entra en la racha: contarla la pondría a cero
    /// cada lunes y la subiría otra vez el miércoles.
    func testLaRachaIgnoraLaSemanaEnCurso() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [fecha(5), fecha(7), fecha(12), fecha(14), fecha(19)],
            semanas: 3,
            suelo: 2,
            hasta: fecha(20)
        )
        XCTAssertTrue(semanas[2].enCurso)
        XCTAssertFalse(semanas[2].cumplida)
        XCTAssertEqual(ServicioConstancia.racha(semanas), 2)
    }

    func testSinSemanasNoHayRacha() {
        XCTAssertEqual(ServicioConstancia.racha([]), 0)
    }
}
