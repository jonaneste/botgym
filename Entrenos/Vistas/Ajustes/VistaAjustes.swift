import SwiftUI
import SwiftData

/// Ajustes de la app.
struct VistaAjustes: View {
    @Environment(\.modelContext) private var contexto
    @State private var ajustes: Ajustes?
    @State private var mostrarMancuernas = false
    @State private var mostrarDiscos = false
    /// `nil` mientras no se ha preguntado al sistema.
    @State private var elSistemaDejaAvisar: Bool?
    @Environment(\.openURL) private var abrirURL
    @Environment(\.scenePhase) private var fase

    var body: some View {
        NavigationStack {
            Form {
                if let ajustes {
                    seccionNombre(ajustes)
                    seccionApariencia(ajustes)
                    seccionDescanso(ajustes)
                    seccionProgresion(ajustes)
                    seccionObjetivos(ajustes)
                    seccionConstancia(ajustes)
                    seccionDatos()
                    seccionAcerca()
                }
            }
            .navigationTitle("Ajustes")
            .onAppear {
                if ajustes == nil { ajustes = Ajustes.cargar(en: contexto) }
            }
            .task { await mirarSiElSistemaDejaAvisar() }
            // Al volver de los Ajustes de iOS, donde se acaba de conceder o
            // quitar el permiso. Sin esto la fila seguía diciendo lo de antes.
            .onChange(of: fase) { _, nueva in
                guard nueva == .active else { return }
                Task { await mirarSiElSistemaDejaAvisar() }
            }
            .onDisappear { try? contexto.save() }
            .sheet(isPresented: $mostrarDiscos) {
                if let ajustes {
                    VistaDiscos(ajustes: ajustes)
                }
            }
            .sheet(isPresented: $mostrarMancuernas) {
                if let ajustes {
                    VistaMancuernas(ajustes: ajustes)
                }
            }
        }
    }

    private func mirarSiElSistemaDejaAvisar() async {
        elSistemaDejaAvisar = await GestorNotificaciones.shared.puedeAvisar()
    }

    // MARK: - Secciones

    private func seccionNombre(_ ajustes: Ajustes) -> some View {
        Section {
            TextField("Tu nombre", text: Binding(
                get: { ajustes.nombre },
                set: { ajustes.nombre = $0 }
            ))
            .textInputAutocapitalization(.words)
        } footer: {
            Text("Sale en el saludo de la pantalla de entrenar. Déjalo vacío si no lo quieres.")
        }
    }

    /// Tema y apariencia.
    ///
    /// El tema cambia solo el acento: lo que se puede tocar. Los colores de
    /// estado no se eligen, porque significan algo —verde hecho, rojo por
    /// debajo— y volverlos una preferencia estética sería poder pintar de
    /// verde una semana que va corta.
    private func seccionApariencia(_ ajustes: Ajustes) -> some View {
        Section {
            HStack(spacing: 12) {
                ForEach(Tema.allCases) { tema in
                    Button {
                        ajustes.tema = tema
                        Paleta.acento = tema.color
                        try? contexto.save()
                    } label: {
                        Circle()
                            .fill(tema.color)
                            .frame(width: 32, height: 32)
                            .overlay {
                                // La marca va dentro del círculo y no es un
                                // borde a secas: con el tema gris, un borde
                                // gris sobre fondo gris no se ve.
                                if ajustes.tema == tema {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .overlay {
                                Circle().strokeBorder(.primary.opacity(0.15), lineWidth: 1)
                            }
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tema.nombre)
                    .accessibilityAddTraits(ajustes.tema == tema ? [.isSelected] : [])
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 2)

            Picker("Apariencia", selection: Binding(
                get: { ajustes.apariencia },
                set: { ajustes.apariencia = $0; try? contexto.save() }
            )) {
                ForEach(AparienciaApp.allCases) { opcion in
                    Text(opcion.nombre).tag(opcion)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Apariencia")
        } footer: {
            Text("El tema cambia el color de los botones y las barras. El verde de serie hecha, el ámbar de aviso y el dorado de récord no se tocan: ahí el color dice algo.")
        }
    }

    private func seccionDescanso(_ ajustes: Ajustes) -> some View {
        Section {
            Toggle("Arrancar el descanso al marcar la serie", isOn: Binding(
                get: { ajustes.descansoAutomatico },
                set: { ajustes.descansoAutomatico = $0 }
            ))
            Toggle("Vibrar", isOn: Binding(
                get: { ajustes.vibrarFinDescanso },
                set: { ajustes.vibrarFinDescanso = $0 }
            ))
            Toggle("Notificación al terminar", isOn: Binding(
                get: { ajustes.notificarFinDescanso },
                set: { nuevo in
                    ajustes.notificarFinDescanso = nuevo
                    if nuevo {
                        Task {
                            await GestorNotificaciones.shared.solicitarPermiso()
                            elSistemaDejaAvisar = await GestorNotificaciones.shared.puedeAvisar()
                        }
                    }
                }
            ))

            // Un interruptor encendido que el sistema ignora es peor que uno
            // apagado: se descansa mirando el techo esperando un aviso que no
            // va a llegar. El permiso se quita desde los Ajustes de iOS sin
            // que la app se entere, así que esto se pregunta cada vez que se
            // vuelve a la pantalla.
            if ajustes.notificarFinDescanso, elSistemaDejaAvisar == false {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        abrirURL(url)
                    }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Paleta.aviso)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("iOS no deja avisar")
                                .font(.subheadline.weight(.medium))
                            Text("El permiso está denegado, así que el aviso no sonará. Toca para abrirlo en los Ajustes de iOS.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Descanso por defecto")
                    .font(.subheadline)
                SelectorDescanso(segundos: Binding(
                    get: { ajustes.descansoPorDefecto },
                    set: { ajustes.descansoPorDefecto = $0 }
                ))
            }
        } header: {
            Text("Descanso")
        } footer: {
            Text("La notificación avisa aunque tengas el móvil bloqueado o la app en segundo plano.")
        }
    }

    private func seccionProgresion(_ ajustes: Ajustes) -> some View {
        Section {
            filaIncremento("Barra", Binding(
                get: { ajustes.incrementoBarra },
                set: { ajustes.incrementoBarra = $0 }
            ))
            filaIncremento("Polea", Binding(
                get: { ajustes.incrementoPolea },
                set: { ajustes.incrementoPolea = $0 }
            ))
            filaIncremento("Máquina", Binding(
                get: { ajustes.incrementoMaquina },
                set: { ajustes.incrementoMaquina = $0 }
            ))

            Stepper(
                "Isométricos: +\(ajustes.incrementoTiempo) s",
                value: Binding(
                    get: { ajustes.incrementoTiempo },
                    set: { ajustes.incrementoTiempo = $0 }
                ),
                in: 1...30
            )

            Button {
                mostrarDiscos = true
            } label: {
                HStack {
                    Text("Barra y discos")
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(Formato.peso(ajustes.pesoBarra))
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            Button {
                mostrarMancuernas = true
            } label: {
                HStack {
                    Text("Mancuernas disponibles")
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("\(ajustes.mancuernasDisponibles.count)")
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        } header: {
            Text("Incrementos de carga")
        } footer: {
            Text("Cuánto sube la sugerencia de peso cuando completas todas las series en el tope del rango. Las mancuernas saltan al siguiente par que tengas en el gimnasio.")
        }
    }

    private func seccionObjetivos(_ ajustes: Ajustes) -> some View {
        Section {
            Stepper(
                "RIR mínimo: \(ajustes.rirPorDefectoMin)",
                value: Binding(
                    get: { ajustes.rirPorDefectoMin },
                    set: { ajustes.rirPorDefectoMin = min($0, ajustes.rirPorDefectoMax) }
                ),
                in: 0...5
            )
            Stepper(
                "RIR máximo: \(ajustes.rirPorDefectoMax)",
                value: Binding(
                    get: { ajustes.rirPorDefectoMax },
                    set: { ajustes.rirPorDefectoMax = max($0, ajustes.rirPorDefectoMin) }
                ),
                in: 0...5
            )
        } header: {
            Text("RIR por defecto")
        } footer: {
            Text("Se aplica a los ejercicios nuevos y a los que la rutina no fija un RIR propio.")
        }
    }

    private func seccionConstancia(_ ajustes: Ajustes) -> some View {
        Section {
            Stepper(
                ajustes.sesionesMinimasSemana > 0
                    ? "Mínimo: \(ajustes.sesionesMinimasSemana) por semana"
                    : "Mínimo: sin seguimiento",
                value: Binding(
                    get: { ajustes.sesionesMinimasSemana },
                    set: { nuevo in
                        ajustes.sesionesMinimasSemana = nuevo
                        // Si el mínimo alcanza a la semana completa, el segundo
                        // número deja de distinguir nada y se apaga. La fila
                        // pasa a decir «igual que el mínimo», que es la verdad.
                        if ajustes.sesionesSemanaCompleta <= nuevo {
                            ajustes.sesionesSemanaCompleta = 0
                        }
                    }
                ),
                in: 0...7
            )
            Stepper(
                ajustes.sesionesSemanaCompleta > 0
                    ? "Semana completa: \(ajustes.sesionesSemanaCompleta)"
                    : "Semana completa: igual que el mínimo",
                value: Binding(
                    get: { ajustes.sesionesSemanaCompleta },
                    set: { nuevo in
                        // Solo hay dos cosas que decir: apagado, o un número
                        // por encima del mínimo. Un valor intermedio no
                        // significaría nada, así que el paso se los salta en
                        // vez de dejar elegir algo que la app luego ignora.
                        let suelo = ajustes.sesionesMinimasSemana
                        if nuevo > ajustes.sesionesSemanaCompleta {
                            ajustes.sesionesSemanaCompleta = max(nuevo, suelo + 1)
                        } else {
                            ajustes.sesionesSemanaCompleta = nuevo <= suelo ? 0 : nuevo
                        }
                    }
                ),
                in: 0...7
            )
        } header: {
            Text("Constancia")
        } footer: {
            Text("El mínimo es lo que no se baja ni en una semana mala, y por eso se pone bajo. La semana completa son los días del plan: sirve para ver la diferencia entre una semana al mínimo y el plan entero, sin que la semana al mínimo cuente como fallada.")
        }
    }

    private func seccionDatos() -> some View {
        Section {
            NavigationLink {
                VistaBibliotecaEjercicios()
            } label: {
                Label("Biblioteca de ejercicios", systemImage: "dumbbell")
            }
            NavigationLink {
                VistaDatos()
            } label: {
                Label("Exportar, importar y Salud", systemImage: "arrow.up.arrow.down.circle")
            }
        } header: {
            Text("Datos")
        } footer: {
            Text("Exportar el historial a JSON o CSV, importar rutinas desde JSON y conectar con Apple Salud.")
        }
    }

    private func seccionAcerca() -> some View {
        Section("Acerca de") {
            HStack {
                Text("Versión")
                Spacer()
                Text(versionApp)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var versionApp: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func filaIncremento(_ titulo: String, _ valor: Binding<Double>) -> some View {
        HStack {
            Text(titulo)
            Spacer()
            CampoDecimal(marcador: "kg", valor: valor)
                .anchoDeCampoDePeso()
                .padding(.vertical, 6)
                .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 8))
            Text("kg")
                .foregroundStyle(.secondary)
        }
    }
}

/// Edita el juego de mancuernas disponible.
struct VistaMancuernas: View {
    let ajustes: Ajustes

    @Environment(\.dismiss) private var cerrar
    @State private var nuevoPeso: Double = 0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        CampoDecimal(marcador: "kg", valor: $nuevoPeso)
                            .anchoDeCampoDePeso(80)
                            .padding(.vertical, 8)
                            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 8))
                        Spacer()
                        Button("Añadir") { añadir() }
                            .buttonStyle(.borderedProminent)
                            .disabled(nuevoPeso <= 0)
                    }
                } footer: {
                    Text("La progresión en mancuernas salta al siguiente peso de esta lista.")
                }

                Section("Disponibles") {
                    ForEach(ajustes.mancuernasDisponibles, id: \.self) { peso in
                        Text(Formato.peso(peso))
                            .font(.system(.body, design: .rounded))
                    }
                    .onDelete(perform: borrar)
                }
            }
            .navigationTitle("Mancuernas")
            .navigationBarTitleDisplayMode(.inline)
            .conBotonHecho()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Hecho") { cerrar() }.fontWeight(.semibold)
                }
            }
        }
    }

    private func añadir() {
        guard nuevoPeso > 0, !ajustes.mancuernasDisponibles.contains(nuevoPeso) else { return }
        ajustes.mancuernasDisponibles = (ajustes.mancuernasDisponibles + [nuevoPeso]).sorted()
        nuevoPeso = 0
    }

    private func borrar(_ indices: IndexSet) {
        var lista = ajustes.mancuernasDisponibles
        lista.remove(atOffsets: indices)
        ajustes.mancuernasDisponibles = lista
    }
}

/// La barra y los discos del gimnasio.
///
/// Hermana de `VistaMancuernas`, y por el mismo motivo: la progresión y el
/// reparto de discos no pueden inventarse qué material hay. Un disco de 1,25
/// que el gimnasio no tiene convierte un peso montable en uno imposible.
struct VistaDiscos: View {
    let ajustes: Ajustes

    @Environment(\.dismiss) private var cerrar
    @State private var nuevoPeso: Double = 0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        CampoDecimal(marcador: "kg", valor: Binding(
                            get: { ajustes.pesoBarra },
                            set: { ajustes.pesoBarra = LimitesEntrada.peso($0) }
                        ))
                        .anchoDeCampoDePeso(80)
                        .padding(.vertical, 8)
                        .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 8))
                        Spacer()
                        ForEach([20.0, 15.0, 10.0], id: \.self) { atajo in
                            Button(Formato.peso(atajo, conUnidad: false)) {
                                ajustes.pesoBarra = atajo
                            }
                            .font(.subheadline.weight(ajustes.pesoBarra == atajo ? .semibold : .regular))
                            .buttonStyle(.bordered)
                        }
                    }
                } header: {
                    Text("Lo que pesa la barra")
                } footer: {
                    Text("La olímpica son 20 kg. Las cortas y las de hex pesan menos, y eso cambia todos los repartos.")
                }

                Section {
                    HStack {
                        CampoDecimal(marcador: "kg", valor: $nuevoPeso)
                            .anchoDeCampoDePeso(80)
                            .padding(.vertical, 8)
                            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 8))
                        Spacer()
                        Button("Añadir") { añadir() }
                            .buttonStyle(.borderedProminent)
                            .disabled(nuevoPeso <= 0)
                    }
                } footer: {
                    Text("Un disco por tamaño, no por unidad: de cada uno se da por hecho que hay un par.")
                }

                Section("Discos") {
                    if ajustes.discosDisponibles.isEmpty {
                        Text("Sin discos no se puede repartir ningún peso.")
                            .font(.subheadline)
                            .foregroundStyle(Paleta.aviso)
                    }
                    ForEach(ajustes.discosDisponibles, id: \.self) { peso in
                        Text(Formato.peso(peso))
                            .font(.system(.body, design: .rounded))
                    }
                    .onDelete(perform: borrar)
                }
            }
            .navigationTitle("Barra y discos")
            .navigationBarTitleDisplayMode(.inline)
            .conBotonHecho()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Hecho") { cerrar() }.fontWeight(.semibold)
                }
            }
        }
    }

    private func añadir() {
        let limpio = LimitesEntrada.peso(nuevoPeso)
        guard limpio > 0, !ajustes.discosDisponibles.contains(limpio) else { return }
        // De mayor a menor, que es el orden en que se cargan y en que los
        // recorre la calculadora.
        ajustes.discosDisponibles = (ajustes.discosDisponibles + [limpio]).sorted(by: >)
        nuevoPeso = 0
    }

    private func borrar(_ indices: IndexSet) {
        var lista = ajustes.discosDisponibles
        lista.remove(atOffsets: indices)
        ajustes.discosDisponibles = lista
    }
}
