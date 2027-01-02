import SwiftUI

/// La rutina que toca ahora, grande y con su botón de empezar.
///
/// Es la respuesta a la única pregunta que se le hace a la app nada más
/// abrirla. Antes solo se contestaba si había un plan con calendario cargado,
/// y un calendario se queda viejo en cuanto entrenas el martes en vez del
/// lunes. Esto sale de la rotación de la carpeta y de lo último que hiciste,
/// así que saltarse una semana no lo descoloca.
struct TarjetaLoQueToca: View {
    @Environment(\.dynamicTypeSize) private var tamañoTexto

    let toque: ToqueDeRotacion
    let carpeta: String
    let rutina: Rutina
    /// Color de la región que más series se lleva, para el filo.
    let color: Color
    let alEmpezar: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // A tamaños de accesibilidad los dos textos no caben en una fila:
            // «Hoy toca» partía en dos líneas y el nombre de la carpeta se
            // cortaba a «Rutina 5 d…». Ahí se apilan, igual que hace la
            // cabecera de inicio.
            if tamañoTexto.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    encabezado
                    nombreDeCarpeta
                }
            } else {
                HStack(spacing: 8) {
                    encabezado
                    Spacer(minLength: 0)
                    nombreDeCarpeta
                        .lineLimit(1)
                }
            }

            HStack(spacing: 12) {
                Capsule()
                    .fill(color)
                    .frame(width: 5)

                VStack(alignment: .leading, spacing: 4) {
                    Text(rutina.nombre)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Text(rutina.resumen)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)

            Button(action: alEmpezar) {
                Label("Empezar", systemImage: "play.fill")
            }
            // En acento y no en el color de la región: la `Paleta` reserva los
            // colores de región para informar, nunca para algo que se toca.
            .buttonStyle(.principal)

            Text(pie)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .tarjeta(relleno: 14)
    }

    private var encabezado: some View {
        Text(titulo)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
    }

    private var nombreDeCarpeta: some View {
        Text(carpeta)
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
    }

    /// «Hoy toca» mientras no hayas entrenado. Después, decirlo otra vez sería
    /// empujar a entrenar dos veces el mismo día, que no es lo que dice el
    /// plan; se pasa a nombrar lo que viene sin apremiar.
    private var titulo: String {
        toque.yaEntrenadoHoy ? "La siguiente" : "Hoy toca"
    }

    private var pie: String {
        var trozos: [String] = []
        if toque.yaEntrenadoHoy {
            trozos.append("Hoy ya has entrenado")
        } else if toque.esElPrimero {
            trozos.append("Es la primera de la rotación")
        } else if let ultima = toque.ultima, let fecha = toque.ultimaFecha {
            trozos.append("La última fue \(ultima), \(Formato.fechaRelativa(fecha))")
        }
        if let despues = toque.despues, despues != rutina.nombre {
            trozos.append("después toca \(despues)")
        }
        return trozos.joined(separator: " · ")
    }
}
