import Foundation

/// Un pesaje, como tipo valor, para poder calcular fuera de SwiftData.
public struct PesajeValor: Equatable, Sendable, Identifiable {
    /// La fecha **no** vale como identidad: dos pesajes del mismo día son
    /// posibles y dos filas con la misma identidad desaparecen de un `ForEach`
    /// o de un `Chart` sin decir nada.
    public var id: UUID
    public var fecha: Date
    /// Kilos. Siempre mayor que cero: un pesaje de 0 no es «no me he pesado».
    public var kg: Double

    public init(id: UUID = UUID(), fecha: Date, kg: Double) {
        self.id = id
        self.fecha = fecha
        self.kg = kg
    }
}

/// La media de una semana de pesajes.
public struct PesoDeSemana: Equatable, Sendable, Identifiable {
    public var id: Date { inicioSemana }
    public var inicioSemana: Date
    public var media: Double
    /// Cuántos pesajes entraron en la media. Una semana con uno solo no se
    /// oculta, pero sí se puede avisar de que pesa menos que una con cinco.
    public var pesajes: Int

    public init(inicioSemana: Date, media: Double, pesajes: Int) {
        self.inicioSemana = inicioSemana
        self.media = media
        self.pesajes = pesajes
    }
}

/// Lo que se puede decir del peso sin inventar nada.
public struct TendenciaPeso: Equatable, Sendable {
    /// Media de la semana en curso, si hay algún pesaje en ella.
    public var mediaActual: Double?
    /// Media de la última semana anterior **que tuviera pesajes**, no la de
    /// hace siete días: con un hueco de dos semanas, comparar contra una
    /// semana vacía daría una bajada falsa.
    public var mediaAnterior: Double?
    /// Kilos por semana, negativo si baja. `nil` si falta alguna de las dos
    /// medias o si están en la misma semana.
    public var cambioPorSemana: Double?
    /// Kilos que faltan para el objetivo. Negativo si ya se pasó por debajo.
    public var faltanAlObjetivo: Double?
    /// Semanas que faltarían al ritmo actual. Solo se calcula cuando el ritmo
    /// de verdad acerca al objetivo: con el peso subiendo, esto sería una
    /// cuenta sin sentido y vale más no decir nada.
    public var semanasAlObjetivo: Double?

    public init(
        mediaActual: Double? = nil,
        mediaAnterior: Double? = nil,
        cambioPorSemana: Double? = nil,
        faltanAlObjetivo: Double? = nil,
        semanasAlObjetivo: Double? = nil
    ) {
        self.mediaActual = mediaActual
        self.mediaAnterior = mediaAnterior
        self.cambioPorSemana = cambioPorSemana
        self.faltanAlObjetivo = faltanAlObjetivo
        self.semanasAlObjetivo = semanasAlObjetivo
    }
}

/// Cuentas sobre el peso corporal.
///
/// Se trabaja con **medias semanales** y no con el último pesaje. El peso de un
/// día se mueve un kilo largo por el agua, la sal y lo que haya cenado, así que
/// comparar el de hoy con el de ayer dice más del desayuno que de la grasa. La
/// media de la semana es lo que sí se mueve en una dirección.
///
/// Nada de aquí estima grasa ni dice qué comer: son los números que el usuario
/// ha escrito, agrupados.
public enum ServicioPeso {

    /// Tope de cordura, en kg. Por encima es un dedazo, no una persona.
    public static let kgMaximo: Double = 400

    /// Recorta un peso escrito a mano al rango válido. Como en el resto de la
    /// app, en el campo y no al guardar, para que no llegue un disparate al
    /// resto de las cuentas.
    public static func kgValido(_ valor: Double) -> Double {
        guard valor.isFinite, valor > 0 else { return 0 }
        return min(valor, kgMaximo)
    }

    /// Medias por semana, de la más antigua a la más reciente.
    ///
    /// Las semanas sin ningún pesaje **no salen**. Antes salían con media 0 y
    /// la gráfica caía a cero en cada semana que no te pesaste, que se lee como
    /// haber adelgazado 108 kg.
    public static func mediasPorSemana(
        _ pesajes: [PesajeValor],
        calendario: Calendar = CalendarioEntrenos.es
    ) -> [PesoDeSemana] {
        var porSemana: [Date: [Double]] = [:]
        for pesaje in pesajes where pesaje.kg > 0 {
            let inicio = CalendarioEntrenos.inicioDeSemana(de: pesaje.fecha, calendario: calendario)
            porSemana[inicio, default: []].append(pesaje.kg)
        }
        return porSemana
            .map { inicio, kilos in
                PesoDeSemana(
                    inicioSemana: inicio,
                    media: kilos.reduce(0, +) / Double(kilos.count),
                    pesajes: kilos.count
                )
            }
            .sorted { $0.inicioSemana < $1.inicioSemana }
    }

    /// Qué se puede decir del peso a día `fecha`, apuntando a `objetivoKg`.
    ///
    /// `objetivoKg` a 0 significa «sin objetivo»: entonces no se habla de lo
    /// que falta ni de cuándo se llega.
    public static func tendencia(
        _ pesajes: [PesajeValor],
        objetivoKg: Double = 0,
        hasta fecha: Date = Date(),
        calendario: Calendar = CalendarioEntrenos.es
    ) -> TendenciaPeso {
        let semanas = mediasPorSemana(pesajes, calendario: calendario)
            .filter { $0.inicioSemana <= CalendarioEntrenos.inicioDeSemana(de: fecha, calendario: calendario) }
        guard let ultima = semanas.last else { return TendenciaPeso() }

        let anterior = semanas.dropLast().last

        var cambio: Double?
        if let anterior {
            let dias = calendario.dateComponents(
                [.day], from: anterior.inicioSemana, to: ultima.inicioSemana
            ).day ?? 0
            // Se divide por las semanas de distancia de verdad: con un hueco de
            // tres semanas, la bajada entera no ocurrió en siete días.
            let distancia = Double(dias) / 7
            if distancia > 0 {
                cambio = (ultima.media - anterior.media) / distancia
            }
        }

        var faltan: Double?
        var semanasRestantes: Double?
        if objetivoKg > 0 {
            let diferencia = ultima.media - objetivoKg
            faltan = diferencia
            // Solo cuando el ritmo acerca de verdad: `diferencia` y `cambio`
            // con el mismo signo. Si sobran kilos y el peso sube, decir
            // «faltan -14 semanas» sería ruido.
            if let cambio, diferencia != 0, cambio != 0,
               (diferencia > 0) == (cambio < 0) {
                semanasRestantes = abs(diferencia / cambio)
            }
        }

        return TendenciaPeso(
            mediaActual: ultima.media,
            mediaAnterior: anterior?.media,
            cambioPorSemana: cambio,
            faltanAlObjetivo: faltan,
            semanasAlObjetivo: semanasRestantes
        )
    }

    /// El pesaje más reciente que no sea posterior a `fecha`.
    ///
    /// Es lo que alimenta la fórmula MET y lo que se enseña como «peso de hoy»:
    /// para eso sí vale el dato suelto, porque es un dato y no una tendencia.
    public static func ultimo(
        _ pesajes: [PesajeValor],
        hasta fecha: Date = Date()
    ) -> PesajeValor? {
        pesajes
            .filter { $0.kg > 0 && $0.fecha <= fecha }
            .max { $0.fecha < $1.fecha }
    }
}
