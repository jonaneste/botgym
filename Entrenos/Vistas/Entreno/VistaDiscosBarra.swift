import SwiftUI

/// Qué discos poner a cada lado para un peso.
///
/// Se abre desde el ejercicio que se está haciendo, con el peso ya puesto, que
/// es cuando surge la duda: la app sugiere 62,5 y hay que repartirlos delante
/// del rack. El peso se puede cambiar aquí para probar, sin tocar la serie.
struct VistaDiscosBarra: View {
    let calculadora: CalculadoraDiscos
    @State private var peso: Double
    @FocusState private var escribiendo: Bool
    @Environment(\.dismiss) private var cerrar

    init(calculadora: CalculadoraDiscos, pesoInicial: Double) {
        self.calculadora = calculadora
        _peso = State(initialValue: pesoInicial)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        CampoDecimal(marcador: "kg", valor: $peso)
                            .focused($escribiendo)
                            .anchoDeCampoDePeso()
                        Text("kg")
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                } header: {
                    Text("Peso total, barra incluida")
                }

                Section {
                    switch calculadora.repartir(peso) {
                    case .success(let reparto):
                        filasDelReparto(reparto)
                    case .failure(let porque):
                        noSePuede(porque)
                    }
                } footer: {
                    Text("Los discos van de mayor a menor, como se cargan: el grande pegado a la barra. A cada lado lo mismo.")
                }

                Section {
                    if atajos.isEmpty {
                        Text("Ningún peso cercano se puede montar con tus discos.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(atajos, id: \.self) { atajo in
                        Button(Formato.peso(atajo)) {
                            peso = atajo
                            escribiendo = false
                        }
                        .foregroundStyle(atajo == peso ? Paleta.acento : .primary)
                    }
                } header: {
                    Text("Cerca de este peso")
                } footer: {
                    Text("La barra pesa \(Formato.peso(calculadora.barra)). Se cambia en Ajustes, junto con los discos que tengas.")
                }
            }
            .navigationTitle("Discos")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hecho") { cerrar() }
                }
            }
        }
    }

    // MARK: - El reparto

    @ViewBuilder
    private func filasDelReparto(_ reparto: CalculadoraDiscos.Resultado) -> some View {
        if !reparto.esExacto {
            // Antes que la lista: montar 60 creyendo que son 61 es peor que no
            // saberlo, porque el historial guardaría un peso que no se hizo.
            Label(
                "Con tus discos no salen \(Formato.peso(reparto.totalPedido)) exactos. Lo más cerca por debajo son \(Formato.peso(reparto.totalReal)).",
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(.footnote)
            .foregroundStyle(Paleta.aviso)
        }

        ForEach(Array(reparto.agrupadosPorLado.enumerated()), id: \.offset) { _, grupo in
            HStack {
                Text(Formato.peso(grupo.peso))
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                Spacer()
                Text(grupo.cuantos == 1 ? "× 1 por lado" : "× \(grupo.cuantos) por lado")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                grupo.cuantos == 1
                    ? "Un disco de \(Formato.peso(grupo.peso)) por lado"
                    : "\(grupo.cuantos) discos de \(Formato.peso(grupo.peso)) por lado"
            )
        }

        HStack {
            Text("Total montado")
                .font(.subheadline)
            Spacer()
            Text(Formato.peso(reparto.totalReal))
                .font(.system(.body, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(reparto.esExacto ? Paleta.logrado : Paleta.aviso)
        }
    }

    @ViewBuilder
    private func noSePuede(_ porque: CalculadoraDiscos.Imposible) -> some View {
        switch porque {
        case .menosQueLaBarra(let barra):
            Text("La barra sola ya pesa \(Formato.peso(barra)), así que no hay forma de montar menos.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        case .soloLaBarra:
            Text("La barra sola, sin discos.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        case .sinDiscos:
            Text("No tienes ningún disco configurado. Se ponen en Ajustes.")
                .font(.subheadline)
                .foregroundStyle(Paleta.aviso)
        }
    }

    /// Los pesos montables más cercanos, arriba y abajo.
    ///
    /// Se cuentan desde lo que de verdad se puede montar, no desde lo que se
    /// pidió, y a saltos del disco más fino: contarlos desde el peso pedido
    /// dejaba la lista vacía justo cuando ese peso no cuadraba, que es cuando
    /// hace falta. Y se dan dos arriba y dos abajo, no cuatro, para que se
    /// vean sin bajar la pantalla.
    private var atajos: [Double] {
        guard let menor = calculadora.discos.last else { return [] }
        let salto = menor * 2
        let base = (try? calculadora.repartir(peso).get())?.totalReal ?? calculadora.barra
        var vistos: [Double] = []
        for paso in -2...2 {
            let candidato = base + Double(paso) * salto
            guard candidato > calculadora.barra,
                  let reparto = try? calculadora.repartir(candidato).get(),
                  reparto.esExacto,
                  !vistos.contains(reparto.totalReal)
            else { continue }
            vistos.append(reparto.totalReal)
        }
        // Un único atajo que es el peso actual no es un atajo.
        return vistos == [peso] ? [] : vistos.sorted()
    }
}

/// Un peso que `sheet(item:)` pueda identificar.
///
/// La hoja se abre con un número suelto y no con un ejercicio, porque no toca
/// la serie: solo reparte. `Double` no es `Identifiable`, así que hace falta
/// esta envoltura.
struct PesoIdentificable: Identifiable, Equatable {
    let kg: Double
    var id: Double { kg }

    init(_ kg: Double) { self.kg = kg }
}
