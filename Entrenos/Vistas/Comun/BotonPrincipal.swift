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
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: alto)
            .background(color, in: .capsule)
            // Al pulsar se oscurece y encoge un pelo. Con el móvil apoyado en
            // el banco y el pulgar tapando el botón, el cambio de tamaño se ve
            // por el borde aunque el dedo esconda el color.
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// La acción de al lado: se lee, pero no compite.
///
/// Sin cápsula ni fondo, solo el texto en el color de acento. Es lo que
/// permite que la principal se note sin tener que gritar más.
struct BotonSecundario: ButtonStyle {
    var alto: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Paleta.acento)
            .frame(maxWidth: .infinity, minHeight: alto)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == BotonPrincipal {
    static var principal: BotonPrincipal { BotonPrincipal() }
}

extension ButtonStyle where Self == BotonSecundario {
    static var secundario: BotonSecundario { BotonSecundario() }
}
