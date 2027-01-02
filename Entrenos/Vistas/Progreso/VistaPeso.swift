import SwiftUI
import SwiftData
import Charts

/// Peso corporal: anotarlo, verlo y saber hacia dónde va.
///
/// La cifra que manda es la **media de la semana**, no el pesaje de hoy. El
/// peso de un día se mueve más de un kilo por el agua y la sal, así que
/// comparar hoy con ayer habla del desayuno y no de la grasa. El pesaje suelto
/// sale igual, pequeño y al lado: es el dato que acabas de escribir y tiene que
/// verse, pero no es el que decide si vas bien.
struct VistaPeso: View {
    @Environment(\.modelContext) private var contexto

    @State private var ajustes: Ajustes?
    @State private var pesajes: [Pesaje] = []
    @State private var semanas: [PesoDeSemana] = []
    @State private var tendencia = TendenciaPeso()
    @State private var kgEscrito: Double = 0

    @FocusState private var campoEnfocado: Bool
    @Environment(\.dynamicTypeSize) private var tamañoTexto

    @ScaledMetric(relativeTo: .caption) private var altoGrafica: CGFloat = 170

    var body: some View {
        List {
            seccionAnotar

            if tendencia.mediaActual != nil {
                seccionResumen
            }

            if semanas.count >= 2 {
                seccionGrafica
            }

            seccionObjetivo

            seccionHistorial
        }
        .navigationTitle("Peso")
        .navigationBarTitleDisplayMode(.inline)
        // El teclado decimal no trae tecla de retorno, y el campo de objetivo
        // no tiene botón propio que lo cierre: sin esto se quedaba tapando
        // media pantalla sin salida visible.
        .conBotonHecho()
        .scrollDismissesKeyboard(.interactively)
        .onAppear(perform: recargar)
    }

    // MARK: - Anotar

    private var seccionAnotar: some View {
        Section {
            HStack(spacing: 12) {
                CampoDecimal(marcador: "kg", valor: $kgEscrito)
                    .anchoDeCampoDePeso()
                    .padding(.vertical, 8)
                    .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 8))
                    .focused($campoEnfocado)

                Text("kg").foregroundStyle(.secondary)

                Spacer()

                Button {
                    anotar()
                } label: {
                    Text(yaPesadoHoy ? "Corregir" : "Anotar")
                        .frame(minWidth: 88, minHeight: 44)
                }
                // `.borderedProminent` en iOS 26 sale negro sobre claro: el
                // botón que manda se marca con el color de acento a mano.
                .buttonStyle(.bordered)
                .tint(Paleta.acento)
                .disabled(ServicioPeso.kgValido(kgEscrito) <= 0)
            }
            .padding(.vertical, 2)
        } header: {
            Text(yaPesadoHoy ? "Hoy ya te has pesado" : "Pésate")
        } footer: {
            Text(yaPesadoHoy
                 ? "Anotar otra vez hoy corrige el pesaje de hoy en vez de añadir otro, para que la media de la semana no se incline hacia un solo día."
                 : "Lo más limpio es al levantarte, después del baño y antes de desayunar: es el momento que menos depende de lo que hayas comido.")
        }
    }

    // MARK: - Resumen

    /// Una cifra del resumen. Se identifica por su etiqueta, que es única
    /// entre las tres: con un `UUID` nuevo en cada cálculo, el `ForEach` se
    /// reconstruiría entero en cada redibujado.
    private struct CifraResumen: Identifiable {
        var id: String { etiqueta }
        let valor: String
        let etiqueta: String
        var color: Color = .primary
    }

    private var cifrasDelResumen: [CifraResumen] {
        var cifras = [CifraResumen(
            valor: Formato.peso(tendencia.mediaActual ?? 0, conUnidad: false),
            etiqueta: "Media de la semana",
            color: Paleta.acento
        )]
        if let cambio = tendencia.cambioPorSemana {
            cifras.append(CifraResumen(
                valor: textoCambio(cambio),
                etiqueta: "Por semana",
                color: colorCambio(cambio)
            ))
        }
        if let faltan = tendencia.faltanAlObjetivo, faltan > 0 {
            cifras.append(CifraResumen(
                valor: Formato.peso(faltan, conUnidad: false),
                etiqueta: "Para el objetivo"
            ))
        }
        return cifras
    }

    private var seccionResumen: some View {
        Section {
            // Hasta tres cifras en una fila no caben a tamaños de
            // accesibilidad. Ahí se apilan, y entonces las barras separadoras
            // sobran: entre dos filas no separan nada.
            Group {
                if tamañoTexto.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(cifrasDelResumen) { cifra in
                            CifraDestacada(
                                valor: cifra.valor,
                                etiqueta: cifra.etiqueta,
                                color: cifra.color
                            )
                        }
                    }
                } else {
                    HStack(spacing: 0) {
                        ForEach(Array(cifrasDelResumen.enumerated()), id: \.element.id) { indice, cifra in
                            if indice > 0 {
                                Divider().frame(height: 28)
                            }
                            CifraDestacada(
                                valor: cifra.valor,
                                etiqueta: cifra.etiqueta,
                                color: cifra.color
                            )
                        }
                    }
                }
            }
            .padding(.vertical, 6)

            if let semanasRestantes = tendencia.semanasAlObjetivo {
                Label(
                    "A este ritmo llegarías en unas \(Formato.cuenta(LimitesEntrada.entero(semanasRestantes.rounded()), "semana", "semanas"))",
                    systemImage: "calendar"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        } footer: {
            if tendencia.cambioPorSemana == nil {
                Text("Con una sola semana de pesajes todavía no hay ritmo que calcular. Con la siguiente aparece.")
            }
        }
    }

    /// El signo se escribe a mano: `Formato.peso` no lo lleva, y «0,4» sin
    /// signo no dice si subió o bajó.
    private func textoCambio(_ cambio: Double) -> String {
        let signo = cambio < 0 ? "−" : (cambio > 0 ? "+" : "")
        return signo + Formato.peso(abs(cambio), conUnidad: false)
    }

    /// Bajar no es «bueno» por sí solo: lo es contra el objetivo. Sin objetivo
    /// puesto, el cambio se pinta neutro en lugar de aplaudir una dirección que
    /// nadie ha dicho que sea la buena.
    private func colorCambio(_ cambio: Double) -> Color {
        guard let objetivo = ajustes?.objetivoPesoKg, objetivo > 0,
              let media = tendencia.mediaActual else { return .primary }
        if cambio == 0 { return .primary }
        let acerca = (media > objetivo) == (cambio < 0)
        return acerca ? Paleta.logrado : Paleta.aviso
    }

    // MARK: - Gráfica

    private var seccionGrafica: some View {
        Section {
            Chart {
                ForEach(semanas) { semana in
                    LineMark(
                        x: .value("Semana", semana.inicioSemana, unit: .weekOfYear),
                        y: .value("Peso", semana.media)
                    )
                    .foregroundStyle(Paleta.acento)
                    .interpolationMethod(.catmullRom)
                    .symbol(.circle)
                    // Sin esto VoiceOver anuncia «gráfico» y nada más.
                    .accessibilityLabel(Formato.diaYMes(semana.inicioSemana))
                    .accessibilityValue(Formato.peso(semana.media))
                }

                if let objetivo = ajustes?.objetivoPesoKg, objetivo > 0 {
                    RuleMark(y: .value("Objetivo", objetivo))
                        .foregroundStyle(Paleta.logrado)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("Objetivo")
                                .font(.caption2)
                                .foregroundStyle(Paleta.logrado)
                        }
                }
            }
            // El eje NO arranca en cero: entre 105 y 108 kg, una escala desde
            // cero pinta una línea plana y la bajada de tres kilos no se ve.
            .chartYScale(domain: dominioY)
            .chartYAxis {
                AxisMarks { valor in
                    AxisGridLine()
                    AxisValueLabel {
                        if let kg = valor.as(Double.self) {
                            Text(Formato.numeroCorto(kg))
                        }
                    }
                }
            }
            .frame(height: altoGrafica)
            .padding(.vertical, 6)
        } header: {
            Text("Media por semana")
        } footer: {
            Text("Las semanas en las que no te pesaste no salen: pintarlas a cero haría parecer que adelgazaste de golpe.")
        }
    }

    /// Rango vertical con un margen, y el objetivo dentro si lo hay: una línea
    /// de objetivo fuera del dominio no se dibuja y no se entiende por qué.
    private var dominioY: ClosedRange<Double> {
        var valores = semanas.map(\.media)
        if let objetivo = ajustes?.objetivoPesoKg, objetivo > 0 {
            valores.append(objetivo)
        }
        guard let minimo = valores.min(), let maximo = valores.max() else {
            return 0...100
        }
        let margen = max(1, (maximo - minimo) * 0.2)
        return (minimo - margen)...(maximo + margen)
    }

    // MARK: - Objetivo

    private var seccionObjetivo: some View {
        Section {
            if let ajustes {
                HStack {
                    Text("Objetivo")
                    Spacer()
                    CampoDecimal(marcador: "kg", valor: Binding(
                        get: { ajustes.objetivoPesoKg },
                        set: {
                            ajustes.objetivoPesoKg = ServicioPeso.kgValido($0)
                            try? contexto.save()
                            recalcular()
                        }
                    ))
                    .anchoDeCampoDePeso()
                    .padding(.vertical, 6)
                    .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 8))
                    Text("kg").foregroundStyle(.secondary)
                }
            }
        } footer: {
            Text("Déjalo en cero y la app no habla de lo que falta ni de cuándo llegarías: un objetivo que no has puesto tú sería un dato inventado.")
        }
    }

    // MARK: - Historial

    private var seccionHistorial: some View {
        Section("Pesajes") {
            if pesajes.isEmpty {
                Text("Todavía no has anotado ninguno.")
                    .foregroundStyle(.secondary)
            }
            // Por `idPublico` y no por la fecha: dos pesajes pueden compartir
            // día y dos filas con la misma identidad desaparecen sin decirlo.
            ForEach(pesajes, id: \.idPublico) { pesaje in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Formato.peso(pesaje.kg))
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .monospacedDigit()
                        if !pesaje.notas.isEmpty {
                            Text(pesaje.notas)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(Formato.fechaCorta(pesaje.fecha))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .onDelete(perform: borrar)
        }
    }

    // MARK: - Acciones

    private var yaPesadoHoy: Bool {
        RepositorioPeso(contexto: contexto).deHoy() != nil
    }

    private func anotar() {
        RepositorioPeso(contexto: contexto).anotar(kg: kgEscrito)
        campoEnfocado = false
        recargar()
    }

    private func borrar(_ indices: IndexSet) {
        // A un `Array` antes de borrar: mutar mientras se recorre corrompe el
        // recorrido a mitad.
        let aBorrar = indices.compactMap { indice -> Pesaje? in
            pesajes.indices.contains(indice) ? pesajes[indice] : nil
        }
        let repositorio = RepositorioPeso(contexto: contexto)
        for pesaje in aBorrar {
            repositorio.borrar(pesaje)
        }
        recargar()
    }

    private func recargar() {
        let cargados = ajustes ?? Ajustes.cargar(en: contexto)
        ajustes = cargados
        recalcular()
        // El campo arranca con el último peso conocido: pesarse es casi siempre
        // corregir un número parecido, no escribirlo desde cero.
        if kgEscrito == 0 {
            kgEscrito = RepositorioPeso(contexto: contexto).deHoy()?.kg
                ?? cargados.pesoCorporal
        }
    }

    private func recalcular() {
        let repositorio = RepositorioPeso(contexto: contexto)
        pesajes = repositorio.pesajes()
        semanas = repositorio.mediasPorSemana()
        tendencia = repositorio.tendencia(objetivoKg: ajustes?.objetivoPesoKg ?? 0)
    }
}
