import Foundation
import UserNotifications

/// Notificaciones locales para el fin del descanso.
///
/// Las notificaciones **locales** no necesitan ninguna capability de pago:
/// funcionan con un Apple ID gratuito. Solo las remotas (push) requieren
/// el Apple Developer Program.
@MainActor
final class GestorNotificaciones {
    static let shared = GestorNotificaciones()

    private let identificadorDescanso = "fin-descanso"

    private init() {}

    /// Pide permiso la primera vez. Da igual llamarlo varias veces.
    @discardableResult
    func solicitarPermiso() async -> Bool {
        let centro = UNUserNotificationCenter.current()
        do {
            return try await centro.requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    /// Si el sistema deja avisar ahora mismo.
    ///
    /// Se pregunta al sistema y no se guarda una copia: el permiso se quita
    /// desde los Ajustes de iOS sin que la app se entere, así que una copia
    /// envejece y hace decir que todo va bien cuando ya no avisa.
    func puedeAvisar() async -> Bool {
        let estado = await UNUserNotificationCenter.current().notificationSettings()
        switch estado.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    /// Programa el aviso de fin de descanso.
    func programarFinDescanso(en fecha: Date, nombreEjercicio: String) async {
        let centro = UNUserNotificationCenter.current()
        await cancelarFinDescanso()

        let segundos = fecha.timeIntervalSinceNow
        guard segundos > 0.5 else { return }

        let contenido = UNMutableNotificationContent()
        contenido.title = "Descanso terminado"
        contenido.body = nombreEjercicio.isEmpty
            ? "Toca la siguiente serie."
            : "Toca la siguiente serie de \(nombreEjercicio)."
        contenido.sound = .default
        contenido.interruptionLevel = .timeSensitive

        let disparador = UNTimeIntervalNotificationTrigger(timeInterval: segundos, repeats: false)
        let peticion = UNNotificationRequest(
            identifier: identificadorDescanso,
            content: contenido,
            trigger: disparador
        )
        try? await centro.add(peticion)
    }

    /// Como `programarFinDescanso`, pero dice si el sistema la aceptará.
    ///
    /// El alta fallaba en silencio con el permiso denegado: el interruptor
    /// seguía encendido y el aviso no llegaba nunca. Quien lo llama tiene que
    /// poder enterarse.
    @discardableResult
    func programarFinDescansoSiSePuede(en fecha: Date, nombreEjercicio: String) async -> Bool {
        guard await puedeAvisar() else { return false }
        await programarFinDescanso(en: fecha, nombreEjercicio: nombreEjercicio)
        return true
    }

    func cancelarFinDescanso() async {
        let centro = UNUserNotificationCenter.current()
        centro.removePendingNotificationRequests(withIdentifiers: [identificadorDescanso])
        centro.removeDeliveredNotifications(withIdentifiers: [identificadorDescanso])
    }
}
