import SwiftUI

/// Las últimas semanas como puntos, cumplida o no, y la racha.
///
/// Una fila por semana sería ocho filas para decir «fui o no fui», que es un
/// sí o un no. Como puntos se lee de un vistazo, que es justo lo que hace falta
/// en una pantalla a la que se entra entre serie y serie.
struct TarjetaConstancia: View {
    @Environment(\.dynamicTypeSize) private var tamañoTexto

    let semanas: [SemanaDeConstancia]

    /// El punto crece con el tamaño de texto del sistema: a 10 puntos fijos,
    /// con cuerpos de accesibilidad quedaba una mota al lado de la cifra.
    @ScaledMetric(relativeTo: .caption) private var ladoDelPunto: CGFloat = 14

    private var racha: Int { ServicioConstancia.racha(semanas) }
    private var actual: SemanaDeConstancia? { semanas.last }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // A tamaños de accesibilidad las dos cifras no caben en fila, igual
            // que en la cabecera de inicio: los números crecen y las etiquetas
            // de dos palabras se quedarían encogidas o cortadas.
            if tamañoTexto.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    cifraSesiones
                    cifraRacha
                }
            } else {
                HStack(spacing: 0) {
                    cifraSesiones
                    Divider().frame(height: 28)
                    cifraRacha
                }
            }

            if let textoDeSemana {
                Text(textoDeSemana)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 6) {
                // Por la fecha de inicio de semana no: es única aquí, pero el
                // `id` del propio tipo ya es esa fecha y así la fila no depende
                // de cómo se construyó la lista.
                ForEach(semanas) { semana in
                    puntoDe(semana)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Últimas \(semanas.count) semanas")
            .accessibilityValue(resumenParaVoiceOver)
        }
        .padding(.vertical, 6)
    }

    private var cifraSesiones: some View {
        CifraDestacada(
            valor: "\(actual?.sesiones ?? 0)/\(actual?.suelo ?? 0)",
            etiqueta: "Sesiones esta semana",
            color: colorDeSemana(actual)
        )
    }

    private var textoDeSemana: String? {
        actual.flatMap(ServicioConstancia.textoDeSemana)
    }

    private var cifraRacha: some View {
        CifraDestacada(
            valor: "\(racha)",
            etiqueta: Formato.palabra(racha, "semana cumplida", "semanas seguidas"),
            color: racha > 0 ? Paleta.logrado : .primary
        )
    }

    /// El color por sí solo no vale —rojo y verde son justo el par que peor se
    /// distingue—, así que la semana cumplida va rellena y la que no, hueca.
    private func puntoDe(_ semana: SemanaDeConstancia) -> some View {
        Group {
            if semana.completa {
                Circle().fill(Paleta.logrado)
            } else if semana.cumplida {
                // Cumplida pero no completa: relleno más claro, no hueco. El
                // hueco es la semana que falló, y una semana al mínimo no
                // falló nada.
                Circle().fill(Paleta.logrado.opacity(0.45))
            } else if semana.enCurso {
                Circle().strokeBorder(Paleta.acento, lineWidth: 2)
            } else if semana.sinDatos {
                // Antes del primer entreno no hay nada que incumplir. En rojo,
                // la tira salía llena de fallos el día de instalar la app.
                Circle().strokeBorder(Color.secondary.opacity(0.35), lineWidth: 2)
            } else {
                Circle().strokeBorder(Paleta.insuficiente, lineWidth: 2)
            }
        }
        // Un máximo, no un tamaño fijo: con el cuerpo de accesibilidad más
        // grande el punto crecía hasta que los ocho no cabían en la tarjeta y
        // el primero y el último salían cortados. Así crecen con el texto
        // mientras quepan, y se reparten el ancho cuando no.
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: ladoDelPunto, maxHeight: ladoDelPunto)
    }

    private func colorDeSemana(_ semana: SemanaDeConstancia?) -> Color {
        guard let semana else { return .primary }
        if semana.cumplida { return Paleta.logrado }
        // En curso y todavía corta no es un fallo: es que es martes.
        if semana.enCurso { return Paleta.acento }
        return semana.sinDatos ? .secondary : Paleta.insuficiente
    }

    private var resumenParaVoiceOver: String {
        // Se cuenta sobre las semanas que de verdad se podían cumplir: «0 de
        // 8» el primer día sería contar como fallos semanas sin app.
        let contables = semanas.filter { !$0.sinDatos }
        guard !contables.isEmpty else { return "Aún no hay semanas que contar" }
        let cumplidas = contables.filter(\.cumplida).count
        return "\(cumplidas) de \(contables.count) cumplidas, racha de \(Formato.cuenta(racha, "semana", "semanas"))"
    }
}

/// El peso en una línea, para entrar a la pantalla completa.
///
/// Enseña la **media de la semana** y no el último pesaje, por lo mismo que la
/// pantalla de peso: el número de un día dice más de la cena que de la grasa.
struct TarjetaPeso: View {
    let tendencia: TendenciaPeso
    var objetivoKg: Double = 0

    var body: some View {
        if let media = tendencia.mediaActual {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Formato.peso(media))
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .monospacedDigit()
                    if let cambio = tendencia.cambioPorSemana, cambio != 0 {
                        Label(
                            Formato.peso(abs(cambio)) + "/semana",
                            systemImage: cambio < 0 ? "arrow.down" : "arrow.up"
                        )
                        .font(.caption.weight(.medium))
                        .foregroundStyle(color(para: cambio, media: media))
                    }
                }
                Text(subtitulo(media: media))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        } else {
            Label("Anota tu peso para seguir el plan", systemImage: "scalemass")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.vertical, 2)
        }
    }

    private func subtitulo(media: Double) -> String {
        guard objetivoKg > 0 else { return "Media de la semana" }
        let faltan = media - objetivoKg
        if faltan > 0 {
            return "Faltan \(Formato.peso(faltan)) para los \(Formato.peso(objetivoKg))"
        }
        return "Ya por debajo de los \(Formato.peso(objetivoKg))"
    }

    /// Igual que en la pantalla de peso: sin objetivo puesto, ninguna dirección
    /// es la buena, así que el cambio va neutro.
    private func color(para cambio: Double, media: Double) -> Color {
        guard objetivoKg > 0 else { return .secondary }
        return (media > objetivoKg) == (cambio < 0) ? Paleta.logrado : Paleta.aviso
    }
}
