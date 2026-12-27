import XCTest
@testable import NucleoEntrenos

final class CalculadoraDiscosTests: XCTestCase {

    private let calculadora = CalculadoraDiscos()

    private func porLado(_ total: Double) throws -> [Double] {
        try XCTUnwrap(try? calculadora.repartir(total).get()).porLado
    }

    // MARK: - Repartos corrientes

    func testSesentaSonVeinteACadaLado() throws {
        XCTAssertEqual(try porLado(60), [20])
    }

    func testCientoCuarentaUsaLosDeVeinticinco() throws {
        // 140 - 20 = 120, o sea 60 por lado: 25 + 25 + 10.
        XCTAssertEqual(try porLado(140), [25, 25, 10])
    }

    func testElPesoIncluyeLaBarra() throws {
        let resultado = try XCTUnwrap(try? calculadora.repartir(100).get())
        XCTAssertEqual(resultado.totalReal, 100)
        XCTAssertEqual(resultado.porLado.reduce(0, +) * 2 + 20, 100)
    }

    func testLosDiscosPequenosLleganAlMedioKiloJusto() throws {
        // 62,5 son 21,25 por lado: 20 + 1,25. Es el caso que más se falla de
        // cabeza, y el que sale de sumar 2,5 a 60.
        let resultado = try XCTUnwrap(try? calculadora.repartir(62.5).get())
        XCTAssertEqual(resultado.porLado, [20, 1.25])
        XCTAssertTrue(resultado.esExacto)
    }

    func testNoSePasaNuncaDelPesoPedido() {
        // Sin disco que cuadre, se queda por debajo. Pasarse es poner más peso
        // del que se quería levantar, y eso no lo puede decidir la app.
        for total in stride(from: 20.0, through: 200.0, by: 0.5) {
            guard let resultado = try? calculadora.repartir(total).get() else { continue }
            XCTAssertLessThanOrEqual(
                resultado.totalReal, total + 0.001,
                "montó \(resultado.totalReal) pidiendo \(total)"
            )
        }
    }

    func testCuandoNoCuadraLoDiceEnVezDeMentir() throws {
        // 61 kg no se puede montar: 20,5 por lado y el disco más fino es 1,25.
        let resultado = try XCTUnwrap(try? calculadora.repartir(61).get())
        XCTAssertFalse(resultado.esExacto)
        XCTAssertEqual(resultado.totalReal, 60)
    }

    // MARK: - Lo que no se puede montar

    func testPorDebajoDeLaBarraNoHayNadaQueMontar() {
        guard case .failure(let porque) = calculadora.repartir(15) else {
            return XCTFail("15 kg no se puede montar con una barra de 20")
        }
        XCTAssertEqual(porque, .menosQueLaBarra(barra: 20))
    }

    func testLaBarraSolaSeDistingueDeUnError() {
        guard case .failure(let porque) = calculadora.repartir(20) else {
            return XCTFail("20 kg es la barra sola")
        }
        XCTAssertEqual(porque, .soloLaBarra)
    }

    func testSinDiscosNoSeInventaNinguno() {
        let vacia = CalculadoraDiscos(barra: 20, discos: [])
        guard case .failure(let porque) = vacia.repartir(100) else {
            return XCTFail("sin discos no hay reparto")
        }
        XCTAssertEqual(porque, .sinDiscos)
    }

    // MARK: - Entradas imposibles

    func testUnInfinitoNoCuelgaNiRevienta() {
        guard case .failure = calculadora.repartir(.infinity) else {
            return XCTFail("un infinito no se puede montar")
        }
        guard case .failure = calculadora.repartir(.nan) else {
            return XCTFail("un NaN no se puede montar")
        }
    }

    func testUnaBarraDeCeroSeCambiaPorLaDeVeinte() {
        XCTAssertEqual(CalculadoraDiscos(barra: 0).barra, 20)
        XCTAssertEqual(CalculadoraDiscos(barra: -5).barra, 20)
        XCTAssertEqual(CalculadoraDiscos(barra: .infinity).barra, 20)
    }

    func testUnDiscoDeCeroSeIgnoraYNoHaceUnBucleInfinito() throws {
        // Sin filtrarlo, el `while` nunca dejaría de caber y colgaría la app.
        let rara = CalculadoraDiscos(barra: 20, discos: [20, 0, -5, .infinity])
        XCTAssertEqual(rara.discos, [20])
        XCTAssertEqual(try XCTUnwrap(try? rara.repartir(60).get()).porLado, [20])
    }

    func testUnPesoAbsurdoNoDaUnaListaInfinita() throws {
        let resultado = try XCTUnwrap(try? calculadora.repartir(100_000).get())
        XCTAssertEqual(resultado.porLado.count, CalculadoraDiscos.maxPorLado)
        XCTAssertFalse(resultado.esExacto)
    }

    // MARK: - Cómo se lee

    func testLosRepetidosSeAgrupanParaLeerlos() throws {
        let resultado = try XCTUnwrap(try? calculadora.repartir(140).get())
        let agrupados = resultado.agrupadosPorLado
        XCTAssertEqual(agrupados.count, 2)
        XCTAssertEqual(agrupados[0].peso, 25)
        XCTAssertEqual(agrupados[0].cuantos, 2)
        XCTAssertEqual(agrupados[1].peso, 10)
        XCTAssertEqual(agrupados[1].cuantos, 1)
    }

    func testVanSiempreDeMayorAMenor() throws {
        // Es el orden en que se cargan de verdad: el grande pegado a la barra.
        let resultado = try XCTUnwrap(try? calculadora.repartir(137.5).get())
        XCTAssertEqual(resultado.porLado, resultado.porLado.sorted(by: >))
    }

    func testUnaBarraDistintaCambiaElReparto() throws {
        // Las barras cortas de 10 kg son habituales, y con ellas 60 kg no son
        // 20 por lado sino 25.
        let corta = CalculadoraDiscos(barra: 10)
        XCTAssertEqual(try XCTUnwrap(try? corta.repartir(60).get()).porLado, [25])
    }
}
