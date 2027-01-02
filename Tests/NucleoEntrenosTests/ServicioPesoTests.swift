import XCTest
@testable import NucleoEntrenos

final class ServicioPesoTests: XCTestCase {

    private let calendario = CalendarioEntrenos.es

    /// 5 de octubre de 2026 es lunes.
    private func fecha(_ dia: Int, _ mes: Int = 10, _ año: Int = 2026) -> Date {
        var componentes = DateComponents()
        componentes.year = año
        componentes.month = mes
        componentes.day = dia
        componentes.hour = 8
        return calendario.date(from: componentes)!
    }

    private func pesaje(_ dia: Int, _ kg: Double, mes: Int = 10) -> PesajeValor {
        PesajeValor(fecha: fecha(dia, mes), kg: kg)
    }

    // MARK: - Límites

    func testKgValidoRecortaElTope() {
        XCTAssertEqual(ServicioPeso.kgValido(5_000), ServicioPeso.kgMaximo)
    }

    func testKgValidoRechazaCeroYNegativos() {
        XCTAssertEqual(ServicioPeso.kgValido(0), 0)
        XCTAssertEqual(ServicioPeso.kgValido(-80), 0)
    }

    /// Un `Double` infinito llega desde un campo de texto y no puede pasar de
    /// aquí: más adelante acabaría en un `Int(...)` que cierra la app.
    func testKgValidoRechazaInfinito() {
        XCTAssertEqual(ServicioPeso.kgValido(.infinity), 0)
        XCTAssertEqual(ServicioPeso.kgValido(.nan), 0)
    }

    // MARK: - Medias por semana

    func testMediaDeLaSemanaPromediaLosPesajes() {
        let semanas = ServicioPeso.mediasPorSemana([
            pesaje(5, 108),
            pesaje(7, 107),
            pesaje(9, 106),
        ])
        XCTAssertEqual(semanas.count, 1)
        XCTAssertEqual(semanas[0].media, 107, accuracy: 0.001)
        XCTAssertEqual(semanas[0].pesajes, 3)
        XCTAssertEqual(semanas[0].inicioSemana, CalendarioEntrenos.inicioDeSemana(de: fecha(5)))
    }

    func testLasSemanasVanDeLaMasAntiguaALaMasReciente() {
        let semanas = ServicioPeso.mediasPorSemana([
            pesaje(19, 105),
            pesaje(5, 108),
            pesaje(12, 106),
        ])
        XCTAssertEqual(semanas.map(\.media), [108, 106, 105])
    }

    /// Una semana sin pesajes no sale. Saliendo con media 0, la gráfica caía a
    /// cero cada semana que no te pesaste.
    func testLaSemanaSinPesajesNoSale() {
        let semanas = ServicioPeso.mediasPorSemana([
            pesaje(5, 108),
            pesaje(19, 106),
        ])
        XCTAssertEqual(semanas.count, 2)
        XCTAssertFalse(semanas.contains { $0.media == 0 })
    }

    func testUnPesajeDeCeroNoCuenta() {
        let semanas = ServicioPeso.mediasPorSemana([
            pesaje(5, 108),
            pesaje(6, 0),
        ])
        XCTAssertEqual(semanas[0].pesajes, 1)
        XCTAssertEqual(semanas[0].media, 108, accuracy: 0.001)
    }

    // MARK: - Tendencia

    func testCambioPorSemanaEntreDosSemanasSeguidas() {
        let tendencia = ServicioPeso.tendencia(
            [pesaje(5, 108), pesaje(12, 107)],
            hasta: fecha(12)
        )
        XCTAssertEqual(tendencia.mediaActual, 107)
        XCTAssertEqual(tendencia.mediaAnterior, 108)
        XCTAssertEqual(tendencia.cambioPorSemana!, -1, accuracy: 0.001)
    }

    /// Con un hueco, la bajada se reparte entre las semanas que de verdad
    /// pasaron. Dos kilos en dos semanas es un kilo por semana.
    func testElHuecoRepartenLaBajadaEntreLasSemanasQuePasaron() {
        let tendencia = ServicioPeso.tendencia(
            [pesaje(5, 108), pesaje(19, 106)],
            hasta: fecha(19)
        )
        XCTAssertEqual(tendencia.cambioPorSemana!, -1, accuracy: 0.001)
    }

    func testSinSemanaAnteriorNoHayCambio() {
        let tendencia = ServicioPeso.tendencia([pesaje(5, 108)], hasta: fecha(5))
        XCTAssertEqual(tendencia.mediaActual, 108)
        XCTAssertNil(tendencia.mediaAnterior)
        XCTAssertNil(tendencia.cambioPorSemana)
    }

    func testSinPesajesNoDiceNada() {
        let tendencia = ServicioPeso.tendencia([], objetivoKg: 105)
        XCTAssertNil(tendencia.mediaActual)
        XCTAssertNil(tendencia.cambioPorSemana)
        XCTAssertNil(tendencia.faltanAlObjetivo)
    }

    /// Las semanas posteriores a la fecha mirada no entran: si no, pedir la
    /// tendencia de hace un mes contestaría con el peso de hoy.
    func testNoMiraMasAllaDeLaFechaPedida() {
        let tendencia = ServicioPeso.tendencia(
            [pesaje(5, 108), pesaje(12, 107), pesaje(19, 105)],
            hasta: fecha(12)
        )
        XCTAssertEqual(tendencia.mediaActual, 107)
    }

    // MARK: - Objetivo

    func testLoQueFaltaAlObjetivo() {
        let tendencia = ServicioPeso.tendencia(
            [pesaje(5, 108)],
            objetivoKg: 105,
            hasta: fecha(5)
        )
        XCTAssertEqual(tendencia.faltanAlObjetivo!, 3, accuracy: 0.001)
    }

    func testSinObjetivoNoSeHablaDeLoQueFalta() {
        let tendencia = ServicioPeso.tendencia([pesaje(5, 108)], hasta: fecha(5))
        XCTAssertNil(tendencia.faltanAlObjetivo)
        XCTAssertNil(tendencia.semanasAlObjetivo)
    }

    func testSemanasAlObjetivoAlRitmoActual() {
        let tendencia = ServicioPeso.tendencia(
            [pesaje(5, 108), pesaje(12, 107.5)],
            objetivoKg: 105,
            hasta: fecha(12)
        )
        // Faltan 2,5 kg bajando medio kilo por semana.
        XCTAssertEqual(tendencia.semanasAlObjetivo!, 5, accuracy: 0.001)
    }

    /// Con el peso subiendo y kilos de sobra, una cuenta de semanas sería
    /// negativa y no significaría nada: mejor callarse.
    func testConElPesoSubiendoNoSeEstimanSemanas() {
        let tendencia = ServicioPeso.tendencia(
            [pesaje(5, 107), pesaje(12, 108)],
            objetivoKg: 105,
            hasta: fecha(12)
        )
        XCTAssertEqual(tendencia.cambioPorSemana!, 1, accuracy: 0.001)
        XCTAssertNil(tendencia.semanasAlObjetivo)
    }

    /// Ya por debajo del objetivo y bajando: tampoco hay nada que estimar.
    func testYaPorDebajoDelObjetivoNoEstimaSemanas() {
        let tendencia = ServicioPeso.tendencia(
            [pesaje(5, 104), pesaje(12, 103)],
            objetivoKg: 105,
            hasta: fecha(12)
        )
        XCTAssertEqual(tendencia.faltanAlObjetivo!, -2, accuracy: 0.001)
        XCTAssertNil(tendencia.semanasAlObjetivo)
    }

    func testPesoPlanoNoEstimaSemanas() {
        let tendencia = ServicioPeso.tendencia(
            [pesaje(5, 108), pesaje(12, 108)],
            objetivoKg: 105,
            hasta: fecha(12)
        )
        XCTAssertEqual(tendencia.cambioPorSemana!, 0, accuracy: 0.001)
        XCTAssertNil(tendencia.semanasAlObjetivo)
    }

    // MARK: - Último pesaje

    func testUltimoPesajeEsElMasRecienteNoElUltimoDeLaLista() {
        let ultimo = ServicioPeso.ultimo([
            pesaje(12, 107),
            pesaje(19, 105),
            pesaje(5, 108),
        ], hasta: fecha(19))
        XCTAssertEqual(ultimo?.kg, 105)
    }

    func testUltimoPesajeNoMiraElFuturo() {
        let ultimo = ServicioPeso.ultimo([
            pesaje(5, 108),
            pesaje(19, 105),
        ], hasta: fecha(12))
        XCTAssertEqual(ultimo?.kg, 108)
    }

    func testSinPesajesNoHayUltimo() {
        XCTAssertNil(ServicioPeso.ultimo([]))
    }

    /// Dos pesajes el mismo día tienen que seguir siendo dos filas: la fecha no
    /// es la identidad.
    func testDosPesajesDelMismoDiaSonDosFilas() {
        let a = pesaje(5, 108)
        let b = pesaje(5, 107)
        XCTAssertNotEqual(a.id, b.id)
        XCTAssertEqual(ServicioPeso.mediasPorSemana([a, b])[0].pesajes, 2)
    }
}
