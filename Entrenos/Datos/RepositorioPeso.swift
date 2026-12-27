import Foundation
import SwiftData

/// Puente entre los pesajes de SwiftData y las cuentas del núcleo.
struct RepositorioPeso {
    let contexto: ModelContext

    init(contexto: ModelContext) {
        self.contexto = contexto
    }

    // MARK: - Leer

    /// Todos los pesajes, del más reciente al más antiguo.
    func pesajes(limite: Int? = nil) -> [Pesaje] {
        var descriptor = FetchDescriptor<Pesaje>(
            sortBy: [SortDescriptor(\.fecha, order: .reverse)]
        )
        if let limite { descriptor.fetchLimit = limite }
        return (try? contexto.fetch(descriptor)) ?? []
    }

    /// Los pesajes como valores puros, para pasárselos al núcleo.
    func valores(limite: Int? = nil) -> [PesajeValor] {
        pesajes(limite: limite).map(\.valor)
    }

    func tendencia(objetivoKg: Double, hasta fecha: Date = Date()) -> TendenciaPeso {
        ServicioPeso.tendencia(valores(), objetivoKg: objetivoKg, hasta: fecha)
    }

    func mediasPorSemana() -> [PesoDeSemana] {
        ServicioPeso.mediasPorSemana(valores())
    }

    /// El pesaje de hoy, si ya lo hay. Sirve para que pesarse dos veces el
    /// mismo día corrija en lugar de duplicar la fila.
    func deHoy(_ fecha: Date = Date()) -> Pesaje? {
        let calendario = CalendarioEntrenos.es
        return pesajes().first { calendario.isDate($0.fecha, inSameDayAs: fecha) }
    }

    // MARK: - Escribir

    /// Anota un pesaje y deja `Ajustes.pesoCorporal` apuntando al último.
    ///
    /// Un segundo pesaje del mismo día **reescribe** el primero en lugar de
    /// añadirse: pesarse, ver un número raro y volver a pesarse es corregir, no
    /// pesarse dos veces, y dos filas del mismo día torcían la media de la
    /// semana hacia ese día.
    @discardableResult
    func anotar(kg: Double, fecha: Date = Date(), notas: String = "") -> Pesaje? {
        let valido = ServicioPeso.kgValido(kg)
        guard valido > 0 else { return nil }

        let pesaje: Pesaje
        if let existente = deHoy(fecha) {
            existente.kg = valido
            existente.fecha = fecha
            if !notas.isEmpty { existente.notas = notas }
            pesaje = existente
        } else {
            pesaje = Pesaje(fecha: fecha, kg: valido, notas: notas)
            contexto.insert(pesaje)
        }

        // Se guarda ANTES de sincronizar: `sincronizarAjustes` vuelve a
        // consultar, y con la inserción o el borrado todavía pendientes lo que
        // devuelve la consulta no es lo que hay.
        try? contexto.save()
        sincronizarAjustes()
        try? contexto.save()
        return pesaje
    }

    func borrar(_ pesaje: Pesaje) {
        contexto.delete(pesaje)
        try? contexto.save()
        sincronizarAjustes()
        try? contexto.save()
    }

    /// Copia el último pesaje a `Ajustes.pesoCorporal`, que es lo que lee la
    /// fórmula MET y el volcado para Claude. Sin esto, borrar el último pesaje
    /// dejaba la app estimando calorías con un peso que ya no existe.
    private func sincronizarAjustes() {
        let ajustes = Ajustes.cargar(en: contexto)
        ajustes.pesoCorporal = ServicioPeso.ultimo(valores())?.kg ?? 0
    }
}
