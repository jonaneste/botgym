import SwiftUI
import AVFoundation
import UIKit

/// Vídeo en bucle de la figura 3D haciendo el ejercicio.
///
/// Sin sonido y sin controles: es una ilustración que se mueve, no un
/// reproductor. El bucle se hace con `AVPlayerLooper`, que encadena la copia
/// siguiente antes de que acabe la actual; rebobinar al terminar deja un
/// parpadón en cada vuelta.
struct FiguraEjercicio: View {
    let nombreEjercicio: String
    var alto: CGFloat = 220

    var body: some View {
        if let url = FigurasEjercicio.video(para: nombreEjercicio) {
            BucleDeVideo(url: url)
                .frame(height: alto)
                .frame(maxWidth: .infinity)
                .background(Color.black.opacity(0.9))
                .clipShape(.rect(cornerRadius: 16))
                .accessibilityLabel("Animación de \(nombreEjercicio)")
        }
    }
}

/// Icono cuadrado del ejercicio para las listas, con el color de su grupo
/// detrás. Si no hay figura devuelve `nil` y la fila usa su símbolo de antes.
struct IconoFiguraEjercicio: View {
    let nombreEjercicio: String
    let color: Color
    var lado: CGFloat = 34

    var body: some View {
        if let url = FigurasEjercicio.icono(para: nombreEjercicio),
           let imagen = UIImage(contentsOfFile: url.path) {
            Image(uiImage: imagen)
                .resizable()
                .scaledToFill()
                .frame(width: lado, height: lado)
                .background(color.opacity(0.16))
                .clipShape(.rect(cornerRadius: 10))
        }
    }
}

private struct BucleDeVideo: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> VistaBucle {
        let vista = VistaBucle()
        vista.reproducir(url: url)
        return vista
    }

    func updateUIView(_ vista: VistaBucle, context: Context) {
        vista.reproducir(url: url)
    }

    static func dismantleUIView(_ vista: VistaBucle, coordinator: ()) {
        vista.parar()
    }
}

final class VistaBucle: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var capa: AVPlayerLayer { layer as! AVPlayerLayer }
    private var reproductor: AVQueuePlayer?
    private var bucle: AVPlayerLooper?
    private var urlActual: URL?

    func reproducir(url: URL) {
        guard urlActual != url else {
            reproductor?.play()
            return
        }
        urlActual = url
        let elemento = AVPlayerItem(url: url)
        let cola = AVQueuePlayer()
        cola.isMuted = true
        bucle = AVPlayerLooper(player: cola, templateItem: elemento)
        capa.player = cola
        capa.videoGravity = .resizeAspect
        reproductor = cola
        cola.play()
    }

    func parar() {
        reproductor?.pause()
        capa.player = nil
        bucle = nil
        reproductor = nil
        urlActual = nil
    }
}
