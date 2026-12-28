import XCTest
@testable import NucleoEntrenos

/// El objetivo de constancia se pone una vez y se queda. Al cargar un plan con
/// más días, la pantalla daba por cumplida una semana a la que le faltaban dos
/// entrenos.
final class AvisoObjetivoCortoTests: XCTestCase {

    func testElCasoDeJonAlCargarElPushPullLegs() {
        XCTAssertEqual(
            ServicioConstancia.avisoDeObjetivoCorto(rutinasDelPlan: 4, sueloSemanal: 2),
            "Tu plan tiene 4 rutinas y el objetivo está en 2 sesiones por semana. "
                + "Si quieres que la constancia cuente el plan entero, súbelo en Ajustes."
        )
    }

    func testNoAvisaCuandoCuadran() {
        XCTAssertNil(ServicioConstancia.avisoDeObjetivoCorto(rutinasDelPlan: 4, sueloSemanal: 4))
    }

    /// Menos rutinas que el suelo no es un desajuste: se repiten en la semana.
    func testNoAvisaCuandoElPlanTieneMenosRutinas() {
        XCTAssertNil(ServicioConstancia.avisoDeObjetivoCorto(rutinasDelPlan: 2, sueloSemanal: 4))
    }

    /// Con la constancia apagada no hay nada que avisar.
    func testNoAvisaConElObjetivoApagado() {
        XCTAssertNil(ServicioConstancia.avisoDeObjetivoCorto(rutinasDelPlan: 4, sueloSemanal: 0))
    }

    func testSinPlanCargadoNoAvisa() {
        XCTAssertNil(ServicioConstancia.avisoDeObjetivoCorto(rutinasDelPlan: 0, sueloSemanal: 2))
    }

    func testElSingularSeEscribeBien() {
        let aviso = ServicioConstancia.avisoDeObjetivoCorto(rutinasDelPlan: 2, sueloSemanal: 1)
        XCTAssertEqual(
            aviso,
            "Tu plan tiene 2 rutinas y el objetivo está en 1 sesión por semana. "
                + "Si quieres que la constancia cuente el plan entero, súbelo en Ajustes."
        )
    }
}
