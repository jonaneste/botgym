import SwiftUI

/// La acción principal de una pantalla: relleno sólido y texto blanco.
///
/// Hacía falta porque `.bordered` con `.tint(Paleta.acento)` pinta una cápsula
/// azul claro, y eso es exactamente lo mismo que sale en cualquier botón
/// secundario de la app. En la pantalla de entrenar, «Empezar» y «Entreno
/// vacío» quedaban uno encima del otro con el mismo peso, así que la pantalla
/// no contestaba a la única pregunta que se le hace al abrirla.
///
/// No se usa `.borderedProminent`: dentro de la barra de navegación de iOS 26
/// pinta la cápsula en claro y el texto en negro, y además su relleno depende
/// del contexto. Aquí el color se da a mano y no cambia según dónde esté.
struct BotonPrincipal: ButtonStyle {
    var color: Color = Paleta.acento
    var alto: CGFloat = 50

    func makeBody(configuration: Configuration) -> some View {
        Cuerpo(configuration: configuration, color: color, alto: alto)
    }

    /// Una vista aparte porque `@Environment` no se actualiza dentro de un
    /// `ButtonStyle`, que no es una vista. Hace falta para saber si el botón
    /// está habilitado: dar el color a mano pisa el apagado del sistema, y un
    /// botón deshabilitado que se pinta igual que uno pulsable es un toque que
    /// no hace nada sin decir por qué. Ya pasó con el «Terminar» de la barra.
    private struct Cuerpo: View {
        @Environment(\.isEnabled) private var habilitado

        let configuration: Configuration
        let color: Color
        let alto: CGFloat

        var body: some View {
            configuration.label
                .font(.body.weight(.semibold))
                .foregroundStyle(habilitado ? Color.white : Color.white.opacity(0.6))
                .frame(maxWidth: .infinity, minHeight: alto)
                .background(habilitado ? color : Color.secondary.opacity(0.3), in: .capsule)
                // Al pulsar se oscurece y encoge un pelo. Con el móvil apoyado
                // en el banco y el pulgar tapando el botón, el cambio de tamaño
                // se ve por el borde aunque el dedo esconda el color.
                .opacity(configuration.isPressed ? 0.85 : 1)
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        }
    }
}

/// La acción de al lado: se lee, pero no compite.
///
/// Sin cápsula ni fondo, solo el texto en el color de acento. Es lo que
/// permite que la principal se note sin tener que gritar más.
struct BotonSecundario: ButtonStyle {
    var alto: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        Cuerpo(configuration: configuration, alto: alto)
    }

    /// Mismo motivo que en `BotonPrincipal`: el acento dado a mano taparía el
    /// apagado del sistema cuando el botón no se puede pulsar.
    private struct Cuerpo: View {
        @Environment(\.isEnabled) private var habilitado

        let configuration: Configuration
        let alto: CGFloat

        var body: some View {
            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(habilitado ? Paleta.acento : Color.secondary)
                .frame(maxWidth: .infinity, minHeight: alto)
                .opacity(configuration.isPressed ? 0.6 : 1)
        }
    }
}

extension ButtonStyle where Self == BotonPrincipal {
    static var principal: BotonPrincipal { BotonPrincipal() }
}

extension ButtonStyle where Self == BotonSecundario {
    static var secundario: BotonSecundario { BotonSecundario() }
}
