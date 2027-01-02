import XCTest
@testable import NucleoEntrenos

/// La región que da color a una rutina.
final class RegionDominanteTests: XCTestCase {
    func testGanaLaRegionConMasSeries() {
        let dominante = RegionCorporal.dominante(porSeries: [.torso: 12, .brazo: 6, .pierna: 3])
        XCTAssertEqual(dominante, .torso)
    }

    /// El empate tiene que dar siempre la misma región. Con `max(by:)` sobre
    /// el diccionario dependía del recorrido, que Swift aleatoriza en cada
    /// instancia, y la misma rutina salía de un color en la tarjeta de «hoy
    /// toca» y de otro en la lista de abajo.
    func testElEmpateSiempreDaLaMismaRegion() {
        let series: [RegionCorporal: Int] = [.pierna: 9, .torso: 9, .brazo: 9]
        for _ in 0..<200 {
            XCTAssertEqual(RegionCorporal.dominante(porSeries: series), .torso)
        }
    }

    func testSinClasificarNoDaColorAunqueGane() {
        let dominante = RegionCorporal.dominante(porSeries: [.sinClasificar: 30, .pierna: 2])
        XCTAssertEqual(dominante, .pierna)
    }

    func testSinSeriesNoHayRegion() {
        XCTAssertNil(RegionCorporal.dominante(porSeries: [:]))
        XCTAssertNil(RegionCorporal.dominante(porSeries: [.torso: 0]))
        XCTAssertNil(RegionCorporal.dominante(porSeries: [.sinClasificar: 20]))
    }
}
