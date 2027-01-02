import SwiftUI

/// El aspecto de tarjeta que comparten las pantallas de entreno.
///
/// La app era cinco pestañas de `List` agrupada: la apariencia por defecto de
/// una pantalla de ajustes. Funcionaba, pero todo pesaba visualmente lo mismo
/// y nada decía qué mirar primero. Esto no cambia la estructura —las filas
/// siguen siendo filas de `List`, porque de ahí salen los gestos de deslizar—
/// sino el revestimiento: fondo propio, aire dentro y una sombra tenue que
/// separa la tarjeta del fondo sin ensuciarla.
///
/// La sombra es negra al 8 %, no gris: una sombra gris sobre fondo de color se
/// ve sucia, y sobre el fondo oscuro del sistema no se ve en absoluto.
struct FondoTarjeta: ViewModifier {
    var relleno: CGFloat = 16
    var radio: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(relleno)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: radio))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

extension View {
    func tarjeta(relleno: CGFloat = 16, radio: CGFloat = 16) -> some View {
        modifier(FondoTarjeta(relleno: relleno, radio: radio))
    }

    /// Deja una fila de `List` sin fondo ni separador para poder vestirla
    /// como tarjeta, conservando `swipeActions`, que solo existen dentro de
    /// una `List`.
    func filaDesnuda(arriba: CGFloat = 6, abajo: CGFloat = 6) -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: arriba, leading: 16, bottom: abajo, trailing: 16))
    }
}

/// Una cifra grande con su etiqueta debajo.
///
/// El orden importa: antes la etiqueta iba arriba a cuerpo `caption2` y el
/// número debajo a `headline`, que es casi el mismo tamaño. Leer «Volumen» más
/// fuerte que «4.250 kg» es justo lo que no se quiere: el dato es el valor, no
/// cómo se llama.
struct CifraDestacada: View {
    let valor: String
    let etiqueta: String
    var color: Color = .primary

    var body: some View {
        VStack(spacing: 2) {
            Text(valor)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .monospacedDigit()
                // Los dígitos ruedan al cambiar en vez de saltar. Es lo que
                // hace que marcar una serie se sienta como que la app
                // responde, y no como un redibujado.
                .contentTransition(.numericText())
                .animacion(Muelles.cifra, value: valor)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(etiqueta)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                // El límite de líneas depende de si la etiqueta tiene un
                // espacio por donde partir.
                //
                // Con el texto de accesibilidad, «VOLUMEN» no cabe en un
                // tercio de pantalla, y dejándole dos líneas el sistema parte
                // antes de encoger: sale «VOLU-MEN». Una palabra sola solo se
                // puede romper con guion, así que se la obliga a una línea y
                // que encoja. «SERIES ESTA SEMANA», en cambio, parte por el
                // espacio y en una sola línea se quedaba en «SERIES ESTA SE…».
                .lineLimit(etiqueta.contains(" ") ? 2 : 1)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                // Sin esto, una etiqueta que ni partida ni encogida al 60 %
                // cabe —«SEMANAS SEGUIDAS» con el cuerpo de accesibilidad más
                // grande— no se recorta: se sale de la tarjeta por los dos
                // lados. Así acepta el ancho que le dan y crece hacia abajo.
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(etiqueta)
        .accessibilityValue(valor)
    }
}

/// Etiqueta pequeña de categoría: grupo muscular, material, número de serie.
struct Pastilla: View {
    let texto: String
    var color: Color = Paleta.acento

    var body: some View {
        Text(texto)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: .capsule)
    }
}

/// Tarjeta con un degradado del color que se le pase.
///
/// Se usa en las dos pantallas que marcan el ritmo de la app —el entreno en
/// curso y su cierre— y en ningún otro sitio a propósito: un degradado en cada
/// tarjeta deja de destacar nada y además pelea con el texto. Aquí el fondo
/// liso del sistema sigue siendo la norma y esto es la excepción.
///
/// El degradado va de un 18 % del color a un 6 %, no del color al blanco: con
/// el modo oscuro, un degradado hacia el blanco deja la mitad de la tarjeta
/// gris sucio.
struct FondoDestacado: ViewModifier {
    var color: Color
    var relleno: CGFloat = 16
    var radio: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(relleno)
            .background {
                RoundedRectangle(cornerRadius: radio)
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.18), color.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .background(
                        Color(.secondarySystemGroupedBackground),
                        in: .rect(cornerRadius: radio)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: radio)
                    .strokeBorder(color.opacity(0.25), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

extension View {
    func tarjetaDestacada(_ color: Color, relleno: CGFloat = 16, radio: CGFloat = 18) -> some View {
        modifier(FondoDestacado(color: color, relleno: relleno, radio: radio))
    }
}

/// Barra de progreso gorda y redondeada.
///
/// `ProgressView` lineal mide dos puntos de alto y con el móvil a un brazo de
/// distancia, sudando, no se ve. Esta es la que marca cuánto queda de la
/// sesión, así que se ve.
struct BarraProgreso: View {
    /// De 0 a 1. Se recorta: una serie de más dejaba la barra saliéndose.
    let fraccion: Double
    var color: Color = Paleta.logrado
    var alto: CGFloat = 10

    var body: some View {
        GeometryReader { geometria in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(.tertiarySystemFill))
                Capsule()
                    .fill(color.gradient)
                    .frame(width: geometria.size.width * min(max(fraccion, 0), 1))
            }
        }
        .frame(height: alto)
        .animacion(Muelles.firme, value: fraccion)
        .accessibilityHidden(true)
    }
}

/// Relleno para la acción destacada, borde para las demás.
///
/// Cinco botones rellenos del color de acento en una misma lista no destacan
/// nada: `.borderedProminent` marca **la** acción de la pantalla, y si todas
/// lo llevan la jerarquía desaparece. Con el móvil en el banco y una mano, el
/// botón que importa es el de la rutina que toca hoy.
struct BotonEmpezar: ViewModifier {
    var destacado: Bool

    func body(content: Content) -> some View {
        if destacado {
            content.buttonStyle(.borderedProminent)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

extension View {
    func botonEmpezar(destacado: Bool) -> some View {
        modifier(BotonEmpezar(destacado: destacado))
    }
}
