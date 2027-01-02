import SwiftUI
import SwiftData

/// Carpetas y rutinas.
struct VistaRutinas: View {
    /// Carpeta a la que hay que llevar al usuario nada más abrir la pantalla.
    ///
    /// La pone «Verlas» del aviso de importación. Antes ese botón solo
    /// cambiaba de pestaña, así que con varias carpetas cargadas la recién
    /// llegada podía quedar fuera de pantalla, y con la pestaña ya abierta no
    /// hacía absolutamente nada. Un botón que promete enseñarte algo tiene
    /// que enseñártelo.
    ///
    /// Se vacía al usarla, porque es una orden de una vez y no un estado.
    @Binding var carpetaARevelar: String?

    init(carpetaARevelar: Binding<String?> = .constant(nil)) {
        self._carpetaARevelar = carpetaARevelar
    }

    @Environment(\.modelContext) private var contexto
    @Environment(ControladorEntreno.self) private var controlador

    @Query(sort: \CarpetaRutinas.orden) private var carpetas: [CarpetaRutinas]
    @Query(sort: \Rutina.orden) private var todasLasRutinas: [Rutina]

    @State private var mostrarNuevaCarpeta = false
    @State private var nombreNuevaCarpeta = ""
    @State private var rutinaAEditar: Rutina?
    @State private var carpetaDestino: CarpetaRutinas?
    @State private var rutinaABorrar: Rutina?
    /// Nombre de la rutina que el plan pone para hoy, si hay plan y la nombra.
    ///
    /// Se guarda el nombre y no la rutina: el plan se escribe fuera de la app
    /// y solo conoce nombres, igual que en `DiaPlanValor.nombreRutina`.
    @State private var rutinaDeHoy: Rutina?
    /// Carpeta de la que la pantalla de inicio saca «Hoy toca».
    ///
    /// Con dos planes cargados a la vez, las carpetas se ven iguales y nada
    /// decía de cuál sale lo que se propone. Marcarla evita la pregunta de
    /// por qué propone de una y no de la otra.
    @State private var nombreCarpetaActiva: String?

    private var rutinasSueltas: [Rutina] {
        todasLasRutinas.filter { $0.carpeta == nil }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { desplazador in
            List {
                // Con un entreno abierto todos los «Empezar» se apagan. Antes
                // la única pista era la pastilla «En curso» de otra fila, que
                // puede estar fuera de pantalla: lo que se veía eran cuatro
                // botones grises y ninguna razón.
                if controlador.hayEntrenoActivo {
                    Section {
                        Label(
                            "Tienes un entreno a medias. Termínalo o descártalo para empezar otro.",
                            systemImage: "figure.strengthtraining.traditional"
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                }

                ForEach(carpetas) { carpeta in
                    Section {
                        ForEach(carpeta.rutinasOrdenadas) { rutina in
                            filaRutina(rutina)
                        }
                        Button {
                            crearRutina(en: carpeta)
                        } label: {
                            Label("Nueva rutina aquí", systemImage: "plus")
                                .font(.subheadline)
                        }
                    } header: {
                        HStack {
                            Label(carpeta.nombre, systemImage: "folder")
                            if esLaCarpetaActiva(carpeta) {
                                Text("Hoy toca de aquí")
                                    .font(.caption2)
                                    .foregroundStyle(Paleta.acento)
                                    .textCase(nil)
                            }
                            Spacer()
                            Text("\(carpeta.rutinas.count)")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .id(carpeta.nombre)
                }

                if !rutinasSueltas.isEmpty {
                    Section("Sin carpeta") {
                        ForEach(rutinasSueltas) { rutina in
                            filaRutina(rutina)
                        }
                    }
                }

                Section {
                    Button {
                        crearRutina(en: nil)
                    } label: {
                        Label("Nueva rutina", systemImage: "plus.circle.fill")
                    }
                    Button {
                        mostrarNuevaCarpeta = true
                    } label: {
                        Label("Nueva carpeta", systemImage: "folder.badge.plus")
                    }
                    NavigationLink {
                        VistaBibliotecaEjercicios()
                    } label: {
                        Label("Biblioteca de ejercicios", systemImage: "dumbbell")
                    }
                }

                if carpetas.isEmpty && rutinasSueltas.isEmpty {
                    ContentUnavailableView(
                        "Sin rutinas",
                        systemImage: "list.bullet.rectangle",
                        description: Text("Crea una rutina para empezar a entrenar con ella.")
                    )
                }
            }
            .navigationTitle("Rutinas")
            .onAppear {
                buscarLaDeHoy()
                buscarLaCarpetaActiva()
                revelarCarpeta(con: desplazador)
            }
            // También con la pantalla ya abierta: si ya estás en Rutinas,
            // «Verlas» no provoca ningún `onAppear`, y era justo el caso en
            // que el botón no hacía nada.
            .onChange(of: carpetaARevelar) { _, _ in
                revelarCarpeta(con: desplazador)
            }
            // Y al cambiar los datos: `onAppear` no vuelve a dispararse al
            // cerrar una hoja, así que crear una carpeta o mover una rutina
            // dejaba la marca donde estaba.
            .onChange(of: carpetas.count) { _, _ in buscarLaCarpetaActiva() }
            .onChange(of: todasLasRutinas.count) { _, _ in
                buscarLaDeHoy()
                buscarLaCarpetaActiva()
            }
            .sheet(item: $rutinaAEditar) { rutina in
                VistaEditorRutina(rutina: rutina)
            }
            .alert("Nueva carpeta", isPresented: $mostrarNuevaCarpeta) {
                TextField("Bloque otoño", text: $nombreNuevaCarpeta)
                Button("Crear") { crearCarpeta() }
                Button("Cancelar", role: .cancel) { nombreNuevaCarpeta = "" }
            }
            // Con confirmación, como el borrado de un entreno y el de un
            // ejercicio. La fila ya tiene un toque que abre el editor y un
            // botón de "Empezar", así que es un sitio donde se desliza sin
            // querer, y "Borrar" está justo al lado de "Duplicar". El borrado
            // va en cascada a los elementos de la rutina: se lleva objetivos,
            // rangos de RIR, descansos, notas y superseries, sin deshacer.
            //
            // Es un `confirmationDialog` y no un `.alert` para no apilar dos
            // modificadores del mismo tipo de presentación en la misma vista,
            // que es la clase de cosa que SwiftUI resuelve de formas poco
            // obvias. Y para un borrado destructivo desde un deslizamiento, la
            // hoja de abajo es además lo idiomático en iOS.
            .confirmationDialog(
                "¿Borrar la rutina?",
                isPresented: Binding(
                    get: { rutinaABorrar != nil },
                    set: { presentado in if !presentado { rutinaABorrar = nil } }
                ),
                titleVisibility: .visible,
                presenting: rutinaABorrar
            ) { rutina in
                Button("Borrar", role: .destructive) { borrar(rutina) }
                Button("Cancelar", role: .cancel) { rutinaABorrar = nil }
            } message: { rutina in
                Text("«\(rutina.nombre)» y sus \(rutina.elementos.count) ejercicios planificados. El historial de lo que ya entrenaste no se toca.")
            }
            }
        }
    }

    // MARK: - Filas

    private func filaRutina(_ rutina: Rutina) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(rutina.nombre)
                        .font(.body.weight(.medium))
                    // El relleno del botón distingue la de hoy de un vistazo,
                    // pero el color solo nunca es la única pista: la palabra
                    // lo dice, y es lo que lee VoiceOver.
                    if esLaDeHoy(rutina) {
                        Pastilla(texto: "Hoy")
                    }
                }
                Text(rutina.resumen)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            // Con un entreno abierto no se puede empezar otro, pero cinco
            // botones grises sin decir por qué no explican nada: parecen la
            // app rota. El de la rutina en curso pasa a «En curso», que es
            // la razón de que los demás estén apagados.
            if esLaDelEntrenoActivo(rutina) {
                Pastilla(texto: "En curso")
            } else {
                Button {
                    controlador.empezar(desde: rutina)
                } label: {
                    Text("Empezar")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                }
                .botonEmpezar(destacado: esLaDeHoy(rutina))
                .disabled(controlador.hayEntrenoActivo)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
        .onTapGesture { rutinaAEditar = rutina }
        // El toque de la fila abre el editor, pero sin esto VoiceOver leía el
        // nombre como texto suelto y no había forma de llegar al editor: un
        // `onTapGesture` no añade ni el rasgo de botón ni la acción.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Abre la rutina para editarla")
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                rutinaABorrar = rutina
            } label: {
                Label("Borrar", systemImage: "trash")
            }
            Button {
                duplicar(rutina)
            } label: {
                Label("Duplicar", systemImage: "doc.on.doc")
            }
            .tint(Paleta.carpeta)
        }
    }

    // MARK: - Acciones

    private func borrar(_ rutina: Rutina) {
        rutinaABorrar = nil
        contexto.delete(rutina)
        try? contexto.save()
    }

    /// La rutina que el plan pone para hoy.
    private func esLaDeHoy(_ rutina: Rutina) -> Bool {
        rutinaDeHoy?.idPublico == rutina.idPublico
    }

    /// Busca la rutina que el plan nombra para hoy, si hay plan.
    ///
    /// Sin plan, o si el día de hoy no nombra ninguna, no hay rutina de hoy y
    /// la lista se queda como estaba: ninguna destacada es mejor que destacar
    /// una al azar.
    private func buscarLaDeHoy() {
        guard let dia = RepositorioPlan(contexto: contexto).hoy(),
              let nombre = dia.nombreRutina else {
            rutinaDeHoy = nil
            return
        }
        rutinaDeHoy = Rutina.buscar(nombre: nombre, en: todasLasRutinas)
    }

    /// Con una sola carpeta no hay nada que distinguir, y marcarla sería
    /// ruido: la marca solo existe para desempatar.
    private func esLaCarpetaActiva(_ carpeta: CarpetaRutinas) -> Bool {
        guard carpetas.filter({ !$0.rutinas.isEmpty }).count > 1 else { return false }
        return carpeta.nombre == nombreCarpetaActiva
    }

    /// Lleva la lista hasta la carpeta que acaba de llegar, y borra la orden.
    ///
    /// Con animación y no de golpe: así se ve el recorrido y queda claro que
    /// la pantalla se ha movido a otro sitio de la misma lista, en vez de
    /// parecer que la lista ha cambiado de contenido.
    private func revelarCarpeta(con desplazador: ScrollViewProxy) {
        guard let nombre = carpetaARevelar else { return }
        carpetaARevelar = nil
        guard carpetas.contains(where: { $0.nombre == nombre }) else { return }
        withAnimation {
            desplazador.scrollTo(nombre, anchor: .top)
        }
    }

    /// El mismo cálculo que hace la pantalla de inicio, para que las dos
    /// pantallas no puedan decir cosas distintas.
    private func buscarLaCarpetaActiva() {
        let repositorio = RepositorioEntrenos(contexto: contexto)
        nombreCarpetaActiva = ServicioRotacion.carpetaActiva(
            carpetas: carpetas.map {
                (nombre: $0.nombre, rutinas: $0.rutinasEntrenables.map(\.nombre))
            },
            historial: repositorio.entrenosParaRotacion(),
            creadas: repositorio.fechasDeCarpetas()
        )
    }

    /// La rutina de la que salió el entreno que está abierto ahora mismo.
    ///
    /// Por identificador y no por nombre: dos rutinas pueden llamarse igual, y
    /// renombrar una no debe desvincularla del entreno que salió de ella.
    private func esLaDelEntrenoActivo(_ rutina: Rutina) -> Bool {
        guard let entreno = controlador.entreno else { return false }
        return entreno.idRutinaOrigen == rutina.idPublico
    }

    private func crearCarpeta() {
        let nombre = nombreNuevaCarpeta.trimmingCharacters(in: .whitespacesAndNewlines)
        nombreNuevaCarpeta = ""
        guard !nombre.isEmpty else { return }
        let orden = (carpetas.map(\.orden).max() ?? -1) + 1
        let carpeta = CarpetaRutinas(nombre: nombre, orden: orden)
        contexto.insert(carpeta)
        try? contexto.save()
    }

    private func crearRutina(en carpeta: CarpetaRutinas?) {
        let hermanas = carpeta?.rutinas ?? rutinasSueltas
        let orden = (hermanas.map(\.orden).max() ?? -1) + 1
        let rutina = Rutina(nombre: "Rutina nueva", orden: orden)
        contexto.insert(rutina)
        rutina.carpeta = carpeta
        try? contexto.save()
        rutinaAEditar = rutina
    }

    private func duplicar(_ rutina: Rutina) {
        let copia = Rutina(
            nombre: "\(rutina.nombre) (copia)",
            notas: rutina.notas,
            orden: rutina.orden + 1
        )
        contexto.insert(copia)
        copia.carpeta = rutina.carpeta

        // Las superseries se renumeran: los identificadores no se comparten
        // entre rutinas distintas.
        var mapaSuperseries: [UUID: UUID] = [:]
        for elemento in rutina.elementosOrdenados {
            var nuevoIdSuperserie: UUID?
            if let original = elemento.idSuperserie {
                if let yaMapeado = mapaSuperseries[original] {
                    nuevoIdSuperserie = yaMapeado
                } else {
                    let nuevo = UUID()
                    mapaSuperseries[original] = nuevo
                    nuevoIdSuperserie = nuevo
                }
            }
            let copiaElemento = ElementoRutina(
                ejercicio: elemento.ejercicio,
                orden: elemento.orden,
                seriesObjetivo: elemento.seriesObjetivo,
                seriesCalentamiento: elemento.seriesCalentamiento,
                objetivoMin: elemento.objetivoMin,
                objetivoMax: elemento.objetivoMax,
                rirMin: elemento.rirMin,
                rirMax: elemento.rirMax,
                descansoSegundos: elemento.descansoSegundos,
                notas: elemento.notas,
                idSuperserie: nuevoIdSuperserie
            )
            contexto.insert(copiaElemento)
            copiaElemento.rutina = copia
        }
        try? contexto.save()
    }
}
