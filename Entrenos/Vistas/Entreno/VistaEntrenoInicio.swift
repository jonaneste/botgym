import SwiftUI
import SwiftData

/// Pestaña de entreno: reanuda el abierto, o deja empezar uno nuevo.
struct VistaEntrenoInicio: View {
    @Environment(ControladorEntreno.self) private var controlador
    @Environment(\.modelContext) private var contexto

    @Query(sort: \CarpetaRutinas.orden) private var carpetas: [CarpetaRutinas]
    @Query(sort: \Rutina.orden) private var rutinas: [Rutina]
    @Query(sort: \DiaPlanificado.fecha) private var diasDePlan: [DiaPlanificado]

    @State private var ajustes: Ajustes?
    /// Lo que toca, con su carpeta y su rutina. En estado y no calculado en el
    /// cuerpo de la vista: mirarlo pide consultar el historial, y el cuerpo se
    /// reevalúa en cada redibujado.
    @State private var toque: ToqueDeRotacion?
    @State private var carpetaActiva: String?
    @State private var rutinaDelToque: Rutina?

    var body: some View {
        NavigationStack {
            Group {
                if let entreno = controlador.entreno, let ajustes {
                    VistaEntrenoEnCurso(entreno: entreno, ajustes: ajustes)
                } else {
                    pantallaInicio
                }
            }
        }
        .onAppear {
            if ajustes == nil { ajustes = Ajustes.cargar(en: contexto) }
            controlador.reanudarSiProcede()
            recalcularLoQueToca()
        }
        // Al terminar un entreno, la rotación avanza: sin esto, la tarjeta
        // seguía proponiendo el que acabas de hacer hasta cerrar la app.
        .onChange(of: controlador.hayEntrenoActivo) { _, _ in recalcularLoQueToca() }
    }

    private var pantallaInicio: some View {
        List {
            Section {
                CabeceraInicio()
                    .filaDesnuda(arriba: 8, abajo: 4)
            }

            // El día del plan manda sobre la rotación cuando lo hay: si has
            // cargado un calendario, lo que dice para hoy es más concreto que
            // «la siguiente de la carpeta». La rotación es para cuando no hay
            // calendario, que es casi siempre.
            if let hoy = diaDeHoy {
                Section {
                    TarjetaHoy(dia: hoy, rutina: rutinaDelDia(hoy)) { rutina in
                        controlador.empezar(desde: rutina)
                    }
                    .filaDesnuda(arriba: 8, abajo: 4)
                }

            } else if let toque, let rutina = rutinaDelToque {
                Section {
                    TarjetaLoQueToca(
                        toque: toque,
                        carpeta: carpetaActiva ?? "",
                        rutina: rutina,
                        color: colorDe(rutina)
                    ) {
                        controlador.empezar(desde: rutina)
                    }
                    .filaDesnuda(arriba: 8, abajo: 4)
                }
            }

            // Fuera del `if` de arriba: antes el enlace solo salía si hoy era
            // un día del plan, así que al acabarse el plan la pantalla se
            // volvía inalcanzable con el calendario todavía cargado dentro.
            if !diasDePlan.isEmpty {
                Section {
                    NavigationLink {
                        VistaPlan()
                    } label: {
                        HStack {
                            Label(
                                planTerminado ? "Ver el plan terminado" : "Ver el plan completo",
                                systemImage: "calendar"
                            )
                            .font(.subheadline.weight(.medium))
                            Spacer()
                            // La cuenta atrás, aquí y no solo dentro del plan:
                            // es el número que mueve todo lo demás, y escondido
                            // tras un toque no mueve nada.
                            if let faltan = diasHastaLaCompeticion, faltan >= 0 {
                                Text(faltan == 0 ? "¡Hoy!" : "faltan \(faltan) días")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Paleta.carrera)
                            }
                        }
                    }
                    .filaDesnuda(arriba: 0, abajo: 8)
                }
            }

            // Secundario a propósito: empezar un entreno vacío es lo que se
            // hace de vez en cuando, y en azul gigante era lo más llamativo de
            // la pantalla por delante de las rutinas, que es lo que se usa.
            Section {
                Button {
                    controlador.empezarVacio()
                } label: {
                    Label("Entreno vacío", systemImage: "plus")
                }
                .buttonStyle(.secundario)
                .filaDesnuda(arriba: 6, abajo: 6)
            }

            ForEach(carpetas) { carpeta in
                if !carpeta.rutinas.isEmpty {
                    Section(carpeta.nombre) {
                        ForEach(carpeta.rutinasOrdenadas) { rutina in
                            filaRutina(rutina)
                        }
                    }
                }
            }

            let sueltas = rutinas.filter { $0.carpeta == nil }
            if !sueltas.isEmpty {
                Section("Sin carpeta") {
                    ForEach(sueltas) { rutina in
                        filaRutina(rutina)
                    }
                }
            }

            if carpetas.isEmpty && rutinas.isEmpty {
                ContentUnavailableView(
                    "Sin rutinas",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Ve a la pestaña Rutinas para crear la primera, o empieza un entreno vacío.")
                )
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Entrenar")
    }

    /// Días hasta la competición del plan, si hay una y no ha pasado ya.
    /// Color de la rutina: el de la región que más series se lleva. Sin
    /// ejercicios reconocibles queda el acento, que no dice nada pero tampoco
    /// miente.
    private func colorDe(_ rutina: Rutina) -> Color {
        var porRegion: [RegionCorporal: Int] = [:]
        for elemento in rutina.elementos {
            guard let ejercicio = elemento.ejercicio else { continue }
            porRegion[ejercicio.grupoPrincipal.region, default: 0] += elemento.seriesObjetivo
        }
        guard let mayor = RegionCorporal.dominante(porSeries: porRegion) else {
            return Paleta.acento
        }
        return Paleta.region(mayor)
    }

    private var diasHastaLaCompeticion: Int? {
        guard let dia = diasDePlan.last(where: { $0.tipo == .competicion }) else { return nil }
        let faltan = ResumenPlan.diasHasta(dia.fecha)
        return faltan >= 0 ? faltan : nil
    }

    // MARK: - Lo que toca

    /// Entrenos terminados recientes, como valores, para la rotación.
    ///
    /// Con límite: la rotación solo necesita el último de la carpeta, y traer
    /// dos años de historial para mirar el último sería recorrer la base
    /// entera en cada aparición de la pantalla. Treinta cubre de sobra varias
    /// rotaciones completas, incluso alternando dos carpetas.
    private func recalcularLoQueToca() {
        let historial = RepositorioEntrenos(contexto: contexto)
            .entrenosFinalizados(limite: 30)
            .compactMap { entreno -> EntrenoEnRotacion? in
                guard let nombre = entreno.nombreRutinaOrigen, !nombre.isEmpty else { return nil }
                return EntrenoEnRotacion(nombreRutina: nombre, fecha: entreno.fechaInicio)
            }

        let activa = ServicioRotacion.carpetaActiva(
            carpetas: carpetas.map {
                (nombre: $0.nombre, rutinas: $0.rutinasOrdenadas.map(\.nombre))
            },
            historial: historial
        )
        carpetaActiva = activa

        guard let activa, let carpeta = carpetas.first(where: { $0.nombre == activa }) else {
            toque = nil
            rutinaDelToque = nil
            return
        }

        let siguiente = ServicioRotacion.siguiente(
            rutinas: carpeta.rutinasOrdenadas.map(\.nombre),
            historial: historial
        )
        toque = siguiente
        rutinaDelToque = siguiente.flatMap { Rutina.buscar(nombre: $0.toca, en: rutinas) }
    }

    /// Un plan cuyo último día ya pasó. Sigue cargado y se puede consultar,
    /// pero ya no manda sobre lo que toca hoy.
    private var planTerminado: Bool {
        guard let ultimo = diasDePlan.last?.fecha else { return false }
        return ultimo < CalendarioEntrenos.es.startOfDay(for: Date())
    }

    private var diaDeHoy: DiaPlanificado? {
        diasDePlan.first { CalendarioEntrenos.es.isDate($0.fecha, inSameDayAs: Date()) }
    }

    /// La rutina que cubre la parte de gimnasio del día, buscada por nombre:
    /// el plan se escribe fuera de la app, donde no se conocen los UUID.
    private func rutinaDelDia(_ dia: DiaPlanificado) -> Rutina? {
        guard dia.tipo.tieneGimnasio, let nombre = dia.nombreRutina else { return nil }
        return Rutina.buscar(nombre: nombre, en: rutinas)
    }

    /// Una rutina, como tarjeta con su botón de empezar.
    ///
    /// Era una fila de lista con una flecha pequeña a la derecha: lo mismo que
    /// un ajuste cualquiera, cuando es la acción con la que arranca todo lo
    /// que hace la app. El disco de play va a la derecha y grande porque es
    /// donde cae el pulgar sosteniendo el móvil con una mano.
    private func filaRutina(_ rutina: Rutina) -> some View {
        Button {
            controlador.empezar(desde: rutina)
        } label: {
            HStack(spacing: 12) {
                // El filo dice de qué es la rutina sin tener que leerla: el
                // color de la región que más series se lleva.
                Capsule()
                    .fill(colorDe(rutina))
                    .frame(width: 4)

                VStack(alignment: .leading, spacing: 3) {
                    Text(rutina.nombre)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Text(rutina.resumen)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                // El disco va en el acento y no en el color de la región: es
                // un control, y la propia `Paleta` dice que el color de una
                // región no puede confundirse con algo que se toca. Con el
                // rosa del torso, además, el botón de empezar parecía el de
                // grabar.
                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Paleta.acento, in: .circle)
            }
            .frame(minHeight: 44)
            .tarjeta(relleno: 12)
            .contentShape(.rect)
        }
        .buttonStyle(BotonPulsable())
        .filaDesnuda(arriba: 3, abajo: 3)
    }
}
