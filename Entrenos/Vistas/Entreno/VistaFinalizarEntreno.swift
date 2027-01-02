import SwiftUI
import SwiftData

/// Pantalla de cierre del entreno: resumen, molestia articular y notas.
struct VistaFinalizarEntreno: View {
    let entreno: Entreno
    let ajustes: Ajustes

    @Environment(ControladorEntreno.self) private var controlador
    @Environment(\.dismiss) private var cerrar

    @State private var anotarHombro = false
    @State private var anotarRodilla = false
    @State private var molestiaHombro: Double = 0
    @State private var molestiaRodilla: Double = 0
    @State private var notas = ""
    @State private var recordsVolumen: [RecordDeEjercicio] = []
    @State private var comparacion: ComparacionSesion?

    var body: some View {
        NavigationStack {
            Form {
                // Es la última pantalla del entreno, y la última impresión es
                // la que queda. Las cuatro cifras van grandes y juntas, como un
                // marcador, en vez de cuatro filas de etiqueta y valor donde la
                // etiqueta pesaba más que el número.
                Section {
                    VStack(spacing: 14) {
                        Text(entreno.sinNadaRegistrado ? "Sin series anotadas" : "Entreno terminado")
                            .font(.headline)
                        HStack(spacing: 0) {
                            CifraDestacada(
                                valor: Formato.duracionLarga(entreno.duracion),
                                etiqueta: "Duración"
                            )
                            Divider().frame(height: 28)
                            CifraDestacada(
                                valor: "\(entreno.seriesCompletadas)",
                                etiqueta: Formato.palabra(entreno.seriesCompletadas, "Serie", "Series"),
                                color: Paleta.logrado
                            )
                        }
                        HStack(spacing: 0) {
                            CifraDestacada(
                                valor: Formato.volumen(entreno.volumenTotal),
                                etiqueta: "Volumen"
                            )
                            Divider().frame(height: 28)
                            CifraDestacada(
                                valor: "\(entreno.ejerciciosConSeries)",
                                etiqueta: Formato.palabra(entreno.ejerciciosConSeries, "Ejercicio", "Ejercicios")
                            )
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .listRowBackground(
                        LinearGradient(
                            colors: [
                                colorDelCierre.opacity(0.18),
                                colorDelCierre.opacity(0.05),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .background(Color(.secondarySystemGroupedBackground))
                    )
                }

                // Antes que nada lo que se va a perder, porque es lo único
                // de esta pantalla que aún se puede arreglar: basta con
                // cerrarla y escribir las cifras.
                if entreno.seriesMarcadasSinDatos > 0 {
                    Section {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.title3)
                                .foregroundStyle(Paleta.aviso)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(textoSeriesEnBlanco)
                                    .font(.subheadline.weight(.semibold))
                                Text("Una serie sin cifras no se guarda, porque sumaría al recuento de la semana sin haber movido un kilo. Cierra esto y escríbelas si aún te acuerdas.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                        .listRowBackground(Paleta.aviso.opacity(0.12))
                    }
                }

                if let comparacion {
                    Section {
                        FilaComparacion(comparacion: comparacion)
                    }
                }

                if !todosLosRecords.isEmpty {
                    Section {
                        ForEach(todosLosRecords) { entrada in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "trophy.fill")
                                    .font(.title3)
                                    .foregroundStyle(Paleta.record)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entrada.nombreEjercicio)
                                        .font(.subheadline.weight(.semibold))
                                    Text(textoRecord(entrada.batido))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .listRowBackground(Paleta.record.opacity(0.12))
                    } header: {
                        Label(
                            todosLosRecords.count == 1 ? "Récord batido" : "Récords batidos",
                            systemImage: "sparkles"
                        )
                        .foregroundStyle(Paleta.record)
                        .textCase(nil)
                        .font(.subheadline.weight(.semibold))
                    }
                }

                Section {
                    Toggle("Anotar molestia de hombro", isOn: $anotarHombro)
                    if anotarHombro {
                        deslizadorMolestia(valor: $molestiaHombro, etiqueta: "Hombro")
                    }
                    Toggle("Anotar molestia de rodilla", isOn: $anotarRodilla)
                    if anotarRodilla {
                        deslizadorMolestia(valor: $molestiaRodilla, etiqueta: "Rodilla")
                    }
                } header: {
                    Text("Molestia articular")
                } footer: {
                    Text("De 0 (nada) a 10 (muy fuerte). Opcional: si no la anotas, no se guarda nada.")
                }

                Section("Notas del entreno") {
                    TextField("Cómo ha ido, sensaciones, lo que sea", text: $notas, axis: .vertical)
                        .lineLimit(3...8)
                }

                Section {
                    Button(role: entreno.sinNadaRegistrado ? .destructive : nil) {
                        controlador.finalizar(
                            molestiaHombro: anotarHombro ? Int(molestiaHombro) : nil,
                            molestiaRodilla: anotarRodilla ? Int(molestiaRodilla) : nil,
                            notas: notas,
                            ajustes: ajustes
                        )
                        cerrar()
                    } label: {
                        // El botón dice lo que va a pasar. Sin ninguna serie
                        // anotada el entreno no se guarda, y un botón que
                        // dijese «Guardar» para luego no dejar nada en el
                        // historial se leería como que se ha perdido.
                        Text(entreno.sinNadaRegistrado ? "Descartar entreno" : "Guardar entreno")
                    }
                    // El color dice lo mismo que el texto: rojo cuando lo que
                    // va a pasar es que el entreno no se guarde.
                    .buttonStyle(BotonPrincipal(
                        color: entreno.sinNadaRegistrado ? Paleta.insuficiente : Paleta.acento
                    ))
                } footer: {
                    if entreno.sinNadaRegistrado {
                        Text("No hay ninguna serie con repeticiones anotadas, así que no se guarda en el historial.")
                    }
                }
            }
            .navigationTitle("Terminar entreno")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancelar") { cerrar() }
                }
            }
            .onAppear {
                notas = entreno.notas
                recordsVolumen = controlador.recordsDeVolumen()
                comparacion = controlador.comparacionConLaUltimaVez()
            }
        }
    }

    /// Verde si hubo récord o si mejoró lo de la última vez; si no, el acento.
    /// El rojo no entra aquí: un entreno peor que el anterior sigue siendo un
    /// entreno hecho, y teñirlo de alarma es lo que hace que no se abra la app
    /// al día siguiente.
    private var colorDelCierre: Color {
        if !todosLosRecords.isEmpty { return Paleta.record }
        if comparacion?.esMejora == true { return Paleta.logrado }
        return Paleta.acento
    }

    /// Los de serie, detectados durante el entreno, más los de volumen, que
    /// solo se pueden saber ahora.
    private var todosLosRecords: [RecordDeEjercicio] {
        controlador.resumenRecords + recordsVolumen
    }

    private var textoSeriesEnBlanco: String {
        let cuantas = entreno.seriesMarcadasSinDatos
        return cuantas == 1
            ? "Una serie marcada se queda en blanco"
            : "\(cuantas) series marcadas se quedan en blanco"
    }

    private func textoRecord(_ batido: RecordBatido) -> String {
        let valor: String
        switch batido.tipo {
        case .peso, .unRM: valor = Formato.peso(batido.valor)
        case .volumenSesion: valor = Formato.volumen(batido.valor)
        case .tiempo: valor = TextoDuracion.sola(LimitesEntrada.entero(batido.valor))
        }
        guard let anterior = batido.anterior else {
            return "\(batido.tipo.nombre): \(valor) — el primero"
        }
        let textoAnterior: String
        switch batido.tipo {
        case .peso, .unRM: textoAnterior = Formato.peso(anterior)
        case .volumenSesion: textoAnterior = Formato.volumen(anterior)
        case .tiempo: textoAnterior = TextoDuracion.sola(LimitesEntrada.entero(anterior))
        }
        return "\(batido.tipo.nombre): \(valor), antes \(textoAnterior)"
    }

    private func deslizadorMolestia(valor: Binding<Double>, etiqueta: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(etiqueta)
                Spacer()
                Text("\(Int(valor.wrappedValue))")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(colorMolestia(valor.wrappedValue))
                    .monospacedDigit()
            }
            Slider(value: valor, in: 0...10, step: 1)
                .tint(colorMolestia(valor.wrappedValue))
        }
    }

    private func colorMolestia(_ valor: Double) -> Color {
        switch valor {
        case 0..<3: return .green
        case 3..<6: return .yellow
        case 6..<8: return .orange
        default: return .red
        }
    }
}

/// Cómo ha ido comparado con la última vez que se hizo esta rutina.
///
/// Dos cifras y una frase, no una tabla: lo que se quiere saber al terminar es
/// si se ha movido más peso que la vez anterior.
struct FilaComparacion: View {
    let comparacion: ComparacionSesion

    private var color: Color {
        if comparacion.esMejora { return Paleta.logrado }
        if comparacion.esIgual { return .secondary }
        return Paleta.aviso
    }

    private var icono: String {
        if comparacion.esMejora { return "arrow.up.right.circle.fill" }
        if comparacion.esIgual { return "equal.circle.fill" }
        return "arrow.down.right.circle"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icono)
                .font(.title3)
                .foregroundStyle(color)

            VStack(alignment: .leading, spacing: 3) {
                Text(titulo)
                    .font(.subheadline.weight(.semibold))
                Text(detalle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var titulo: String {
        if comparacion.esIgual { return "Igual que la última vez" }
        let volumen = Formato.volumen(abs(comparacion.diferenciaVolumen))
        return comparacion.esMejora
            ? "\(volumen) más que la última vez"
            : "\(volumen) menos que la última vez"
    }

    private var detalle: String {
        let antes = Formato.cuenta(comparacion.seriesAntes, "serie", "series")
        var partes = ["Entonces: \(antes) y \(Formato.volumen(comparacion.volumenAntes))"]
        if comparacion.diferenciaSeries != 0 {
            let diferencia = Formato.cuenta(abs(comparacion.diferenciaSeries), "serie", "series")
            partes.append(
                comparacion.diferenciaSeries > 0
                    ? "hoy \(diferencia) más"
                    : "hoy \(diferencia) menos"
            )
        }
        // El porcentaje solo si significa algo: a peso corporal el volumen es
        // 0 y no hay nada que dividir.
        if let porcentaje = comparacion.porcentajeVolumen, abs(porcentaje) >= 1 {
            partes.append("\(porcentaje > 0 ? "+" : "")\(Formato.numeroCorto(porcentaje)) %")
        }
        partes.append(Formato.fechaRelativa(comparacion.fechaAnterior))
        return partes.joined(separator: " · ")
    }
}
