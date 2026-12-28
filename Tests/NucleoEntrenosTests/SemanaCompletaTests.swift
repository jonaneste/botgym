import XCTest
@testable import NucleoEntrenos

/// El suelo y la semana completa son dos listones distintos.
///
/// El suelo se pone bajo a propósito, para que una semana mala no rompa el
/// plan. Con un solo número hay que elegir entre tener ese colchón y poder ver
/// si se hizo el plan entero; con dos se puede lo uno y lo otro, y sobre todo
/// se puede decir «mínimo cumplido» sin que parezca un reproche.
final class SemanaCompletaTests: XCTestCase {

    private func semana(
        sesiones: Int,
        suelo: Int = 2,
        objetivo: Int? = nil,
        enCurso: Bool = false
    ) -> SemanaDeConstancia {
        SemanaDeConstancia(
            inicioSemana: Date(timeIntervalSince1970: 0),
            sesiones: sesiones,
            suelo: suelo,
            enCurso: enCurso,
            objetivo: objetivo
        )
    }

    // MARK: - Los dos listones

    func testElCasoDeJon() {
        // Plan push/pull/legs: tres días, con un suelo de dos.
        XCTAssertFalse(semana(sesiones: 1, objetivo: 3).cumplida)
        XCTAssertTrue(semana(sesiones: 2, objetivo: 3).cumplida)
        XCTAssertFalse(semana(sesiones: 2, objetivo: 3).completa)
        XCTAssertTrue(semana(sesiones: 3, objetivo: 3).completa)
    }

    /// Sin objetivo puesto no hay un segundo listón que se pueda estar
    /// fallando: cumplir es completar, y nada cambia respecto a antes.
    func testSinObjetivoCumplirEsCompletar() {
        XCTAssertTrue(semana(sesiones: 2).completa)
        XCTAssertFalse(semana(sesiones: 1).completa)
        XCTAssertNil(ServicioConstancia.textoDeSemana(semana(sesiones: 2)))
    }

    /// Un objetivo que no supere al suelo no añade nada que pintar, así que se
    /// descarta al construir la semana en vez de arrastrarlo.
    func testUnObjetivoQueNoSuperaAlSueloSeIgnora() {
        XCTAssertNil(semana(sesiones: 2, suelo: 3, objetivo: 3).objetivo)
        XCTAssertNil(semana(sesiones: 2, suelo: 3, objetivo: 2).objetivo)
        XCTAssertNil(semana(sesiones: 0, objetivo: 0).objetivo)
    }

    /// Pasarse del plan sigue siendo semana completa, no un estado raro.
    func testPasarseCuentaComoCompleta() {
        XCTAssertTrue(semana(sesiones: 5, objetivo: 3).completa)
    }

    // MARK: - Lo que se lee en la tarjeta

    func testLaSemanaAlMinimoNoSeLeeComoUnFallo() {
        XCTAssertEqual(
            ServicioConstancia.textoDeSemana(semana(sesiones: 2, objetivo: 3)),
            "Mínimo cumplido. La semana completa son 3."
        )
    }

    func testLaSemanaEnteraSeDiceEnteraYSinNumeros() {
        XCTAssertEqual(
            ServicioConstancia.textoDeSemana(semana(sesiones: 3, objetivo: 3)),
            "Semana completa"
        )
    }

    func testPorDebajoDelMinimoSeDanLosDosNumerosSinReproche() {
        XCTAssertEqual(
            ServicioConstancia.textoDeSemana(semana(sesiones: 0, objetivo: 3, enCurso: true)),
            "El mínimo son 2 y la semana completa, 3."
        )
    }

    // MARK: - Que llegue desde el servicio

    func testElObjetivoLlegaACadaSemana() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [],
            semanas: 4,
            suelo: 2,
            objetivo: 3,
            hasta: Date(timeIntervalSince1970: 1_700_000_000)
        )
        XCTAssertEqual(semanas.count, 4)
        XCTAssertTrue(semanas.allSatisfy { $0.objetivo == 3 })
    }

    /// Lo de siempre sigue igual cuando no se pasa objetivo.
    func testSinObjetivoLasSemanasNoLoLlevan() {
        let semanas = ServicioConstancia.ultimasSemanas(
            [],
            semanas: 4,
            suelo: 2,
            hasta: Date(timeIntervalSince1970: 1_700_000_000)
        )
        XCTAssertTrue(semanas.allSatisfy { $0.objetivo == nil })
    }
}
