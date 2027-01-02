import XCTest
@testable import NucleoEntrenos

final class ServicioRotacionTests: XCTestCase {

    private let calendario = CalendarioEntrenos.es

    private func fecha(_ dia: Int, _ mes: Int = 10, _ año: Int = 2026) -> Date {
        var componentes = DateComponents()
        componentes.year = año
        componentes.month = mes
        componentes.day = dia
        componentes.hour = 18
        return calendario.date(from: componentes)!
    }

    private let plan105 = [
        "Cuerpo completo A",
        "Cuerpo completo B",
        "Torso A – empuje",
        "Pierna A",
        "Torso B – tirón",
        "Pierna B",
    ]

    private func hecho(_ nombre: String, _ dia: Int) -> EntrenoEnRotacion {
        EntrenoEnRotacion(nombreRutina: nombre, fecha: fecha(dia))
    }

    // MARK: - Arranque

    func testSinHistorialTocaLaPrimera() {
        let toque = ServicioRotacion.siguiente(rutinas: plan105, historial: [])
        XCTAssertEqual(toque?.toca, "Cuerpo completo A")
        XCTAssertEqual(toque?.despues, "Cuerpo completo B")
        XCTAssertEqual(toque?.esElPrimero, true)
        XCTAssertNil(toque?.ultima)
    }

    func testUnaCarpetaVaciaNoContestaNada() {
        XCTAssertNil(ServicioRotacion.siguiente(rutinas: [], historial: []))
        XCTAssertNil(ServicioRotacion.siguiente(rutinas: ["   "], historial: []))
    }

    func testConUnaSolaRutinaSiempreTocaEsa() {
        let toque = ServicioRotacion.siguiente(
            rutinas: ["Cuerpo completo A"],
            historial: [hecho("Cuerpo completo A", 5)],
            hoy: fecha(7)
        )
        XCTAssertEqual(toque?.toca, "Cuerpo completo A")
        XCTAssertNil(toque?.despues)
    }

    // MARK: - Avance

    func testDespuesDeLaPrimeraTocaLaSegunda() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [hecho("Cuerpo completo A", 5)],
            hoy: fecha(7)
        )
        XCTAssertEqual(toque?.toca, "Cuerpo completo B")
        XCTAssertEqual(toque?.ultima, "Cuerpo completo A")
        XCTAssertEqual(toque?.ultimaFecha, fecha(5))
        XCTAssertEqual(toque?.esElPrimero, false)
    }

    /// Manda el último por fecha, no el último de la lista.
    func testMandaElMasRecienteYNoElOrdenDeLaLista() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [
                hecho("Pierna A", 12),
                hecho("Cuerpo completo A", 5),
                hecho("Cuerpo completo B", 7),
            ],
            hoy: fecha(14)
        )
        XCTAssertEqual(toque?.toca, "Torso B – tirón")
    }

    /// «Sin reiniciarla nunca»: después de la última viene la primera, y la
    /// rotación sigue aunque cambie la semana.
    func testDespuesDeLaUltimaDaLaVuelta() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [hecho("Pierna B", 12)],
            hoy: fecha(14)
        )
        XCTAssertEqual(toque?.toca, "Cuerpo completo A")
    }

    /// Saltarse dos semanas no descoloca nada: al volver toca la siguiente,
    /// no se vuelve a empezar.
    func testSaltarseDosSemanasNoReiniciaLaRotacion() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [hecho("Torso A – empuje", 5)],
            hoy: fecha(26)
        )
        XCTAssertEqual(toque?.toca, "Pierna A")
    }

    // MARK: - Nombres

    /// Quien escribe el JSON no tiene por qué acertar con la tilde, las
    /// mayúsculas ni el guion largo. Si no casara, la rotación se reiniciaría
    /// sola y en silencio, que es el fallo que no se ve.
    func testElNombreCasaSinTildesNiMayusculasNiGuionLargo() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [hecho("TORSO B - tiron", 5)],
            hoy: fecha(7)
        )
        XCTAssertEqual(toque?.toca, "Pierna B")
    }

    /// El nombre que se devuelve es el de la carpeta, con sus tildes, y no el
    /// normalizado: es el que ve el usuario.
    func testDevuelveElNombreTalComoEstaEscritoEnLaCarpeta() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [hecho("pierna a", 5)],
            hoy: fecha(7)
        )
        XCTAssertEqual(toque?.toca, "Torso B – tirón")
    }

    /// Un entreno vacío o de otra carpeta no mueve esta rotación.
    func testUnEntrenoDeFueraNoMueveLaRotacion() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [
                hecho("Cuerpo completo A", 5),
                hecho("Entreno libre", 9),
                hecho("Lunes – Pierna y core", 10),
            ],
            hoy: fecha(12)
        )
        XCTAssertEqual(toque?.toca, "Cuerpo completo B")
    }

    /// Con un nombre repetido en la carpeta manda el primero: con el último,
    /// la rotación se quedaría clavada al llegar al repetido.
    func testUnNombreRepetidoNoClavaLaRotacion() {
        let toque = ServicioRotacion.siguiente(
            rutinas: ["A", "B", "A"],
            historial: [hecho("A", 5)],
            hoy: fecha(7)
        )
        XCTAssertEqual(toque?.toca, "B")
    }

    // MARK: - Ya entrenado hoy

    func testAvisaDeQueYaSeHaEntrenadoHoy() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [hecho("Cuerpo completo A", 7)],
            hoy: fecha(7)
        )
        XCTAssertEqual(toque?.yaEntrenadoHoy, true)
        // Lo que toca no cambia: sigue siendo la siguiente.
        XCTAssertEqual(toque?.toca, "Cuerpo completo B")
    }

    func testAyerNoCuentaComoHoy() {
        let toque = ServicioRotacion.siguiente(
            rutinas: plan105,
            historial: [hecho("Cuerpo completo A", 6)],
            hoy: fecha(7)
        )
        XCTAssertEqual(toque?.yaEntrenadoHoy, false)
    }

    // MARK: - Carpeta activa

    func testLaCarpetaActivaEsLaDelUltimoEntreno() {
        let carpetas = [
            (nombre: "Plan viejo", rutinas: ["Lunes – Pierna y core"]),
            (nombre: "Plan 105", rutinas: plan105),
        ]
        let activa = ServicioRotacion.carpetaActiva(
            carpetas: carpetas,
            historial: [
                hecho("Lunes – Pierna y core", 5),
                hecho("Cuerpo completo A", 12),
            ]
        )
        XCTAssertEqual(activa, "Plan 105")
    }

    func testLasCarpetasSinRutinasNoCuentanParaLaActiva() {
        let carpetas = [
            (nombre: "Vacía", rutinas: [String]()),
            (nombre: "Plan 105", rutinas: plan105),
        ]
        XCTAssertEqual(
            ServicioRotacion.carpetaActiva(carpetas: carpetas, historial: []),
            "Plan 105"
        )
    }

    /// Sin historial que case, gana la última carpeta, que llega ordenada por
    /// `orden` y es por tanto la que se añadió después.
    func testSinHistorialQueCaseGanaLaUltimaCarpeta() {
        let carpetas = [
            (nombre: "Plan 105", rutinas: plan105),
            (nombre: "Plan 105 PPL", rutinas: ["1 · Empuje", "2 · Tirón"]),
        ]
        XCTAssertEqual(
            ServicioRotacion.carpetaActiva(carpetas: carpetas, historial: []),
            "Plan 105 PPL"
        )
    }

    /// El caso de Jon: entrenó con nombres de un plan que ya no existe, y al
    /// cargar el plan nuevo junto al anterior la rotación se quedaba clavada
    /// en el viejo. Para salir había que terminar un entreno del nuevo, y el
    /// nuevo no se proponía nunca.
    func testUnHistorialQueNoCasaConNadaNoAnclaEnLaCarpetaVieja() {
        let carpetas = [
            (nombre: "Plan 105", rutinas: plan105),
            (nombre: "Plan 105 PPL", rutinas: ["1 · Empuje", "2 · Tirón"]),
        ]
        let activa = ServicioRotacion.carpetaActiva(
            carpetas: carpetas,
            historial: [
                hecho("Viernes – Hombros y brazos", 70),
                hecho("Martes – Pecho y tríceps", 75),
            ]
        )
        XCTAssertEqual(activa, "Plan 105 PPL")
    }

    /// Un entreno que no es de ninguna carpeta no decide cuál está activa: se
    /// sigue mirando hacia atrás hasta encontrar uno que sí.
    func testUnEntrenoSueltoNoDecideLaCarpetaActiva() {
        let carpetas = [
            (nombre: "Plan viejo", rutinas: ["Lunes – Pierna y core"]),
            (nombre: "Plan 105", rutinas: plan105),
        ]
        let activa = ServicioRotacion.carpetaActiva(
            carpetas: carpetas,
            historial: [
                hecho("Cuerpo completo A", 12),
                hecho("Entreno libre", 20),
            ]
        )
        XCTAssertEqual(activa, "Plan 105")
    }

    /// El caso concreto que lo destapó: el nombre de la carpeta lleva guion
    /// largo y el del plan, el corto del teclado.
    func testElGuionLargoYElCortoSonElMismoNombre() {
        XCTAssertEqual(
            NombreNormalizado.de("Torso B – tirón"),
            NombreNormalizado.de("torso b - tiron")
        )
    }

    // MARK: - Un plan recién cargado

    /// El día que se cambia de plan. El historial entero es del plan viejo, y
    /// sin esto la pantalla de inicio sigue empujándolo hasta que se termina
    /// un entreno del nuevo, que es justo lo que no se encuentra cómo hacer.
    func testUnPlanCargadoDespuesDelUltimoEntrenoManda() {
        let carpetas = [
            (nombre: "Plan 105", rutinas: plan105),
            (nombre: "Plan 105 PPL", rutinas: ["1 · Empuje", "2 · Tirón"]),
        ]
        XCTAssertEqual(
            ServicioRotacion.carpetaActiva(
                carpetas: carpetas,
                historial: [hecho("Cuerpo completo A", 12)],
                creadas: ["Plan 105": fecha(1), "Plan 105 PPL": fecha(14)]
            ),
            "Plan 105 PPL"
        )
    }

    /// Cargarlo antes del último entreno no dice nada: si se cargó y luego se
    /// siguió entrenando el viejo, el viejo es el de ahora.
    func testUnPlanCargadoAntesDelUltimoEntrenoNoManda() {
        let carpetas = [
            (nombre: "Plan 105", rutinas: plan105),
            (nombre: "Plan 105 PPL", rutinas: ["1 · Empuje"]),
        ]
        XCTAssertEqual(
            ServicioRotacion.carpetaActiva(
                carpetas: carpetas,
                historial: [hecho("Cuerpo completo A", 20)],
                creadas: ["Plan 105": fecha(1), "Plan 105 PPL": fecha(14)]
            ),
            "Plan 105"
        )
    }

    func testEntreDosPlanesNuevosGanaElUltimoCargado() {
        let carpetas = [
            (nombre: "Plan 105", rutinas: plan105),
            (nombre: "Prueba", rutinas: ["Full body"]),
            (nombre: "Plan 105 PPL", rutinas: ["1 · Empuje"]),
        ]
        XCTAssertEqual(
            ServicioRotacion.carpetaActiva(
                carpetas: carpetas,
                historial: [hecho("Cuerpo completo A", 10)],
                creadas: ["Prueba": fecha(12), "Plan 105 PPL": fecha(18)]
            ),
            "Plan 105 PPL"
        )
    }

    /// Una carpeta nueva pero vacía no puede mandar: no hay nada que proponer.
    func testUnaCarpetaNuevaSinRutinasNoManda() {
        let carpetas = [
            (nombre: "Plan 105", rutinas: plan105),
            (nombre: "Recién creada", rutinas: [String]()),
        ]
        XCTAssertEqual(
            ServicioRotacion.carpetaActiva(
                carpetas: carpetas,
                historial: [hecho("Cuerpo completo A", 10)],
                creadas: ["Recién creada": fecha(20)]
            ),
            "Plan 105"
        )
    }

    /// Sin fechas, todo sigue como antes.
    func testSinFechasDecideElHistorialComoSiempre() {
        let carpetas = [
            (nombre: "Plan 105", rutinas: plan105),
            (nombre: "Plan 105 PPL", rutinas: ["1 · Empuje"]),
        ]
        XCTAssertEqual(
            ServicioRotacion.carpetaActiva(
                carpetas: carpetas,
                historial: [hecho("Cuerpo completo A", 10)]
            ),
            "Plan 105"
        )
    }

    func testSinCarpetasConRutinasNoHayActiva() {
        XCTAssertNil(ServicioRotacion.carpetaActiva(carpetas: [], historial: []))
        XCTAssertNil(
            ServicioRotacion.carpetaActiva(
                carpetas: [(nombre: "Vacía", rutinas: [])],
                historial: []
            )
        )
    }
}
