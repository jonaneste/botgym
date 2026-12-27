import Foundation

/// Qué discos poner a cada lado de la barra para llegar a un peso.
///
/// Es la cuenta que se hace de cabeza delante del rack, y la que más se
/// equivoca: la app sugiere 62,5 kg y hay que repartirlos en pares, sin
/// olvidar que la barra ya pesa. Aquí se hace una vez y bien.
///
/// **El peso total incluye la barra**, que es como se habla en el gimnasio y
/// como se anota en la app: «he hecho 60 de banca» son 20 de barra y 20 por
/// lado. Un peso por debajo de la barra no se puede montar.
public struct CalculadoraDiscos: Sendable {

    /// Discos de un gimnasio comercial en kg, de mayor a menor.
    public static let discosHabituales: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    /// Barra olímpica. La corta y la de hex pesan otra cosa, por eso se ajusta.
    public static let barraHabitual: Double = 20

    /// Tope de discos por lado. Más que esto no cabe en la barra, y sobre todo
    /// evita que un peso disparatado dé una lista de cien elementos.
    public static let maxPorLado = 12

    public struct Resultado: Equatable, Sendable {
        /// Los discos de un lado, de mayor a menor. El otro lado es igual.
        public var porLado: [Double]
        /// Lo que pesa de verdad lo montado, barra incluida.
        public var totalReal: Double
        /// Lo que se pidió. Si no coincide con `totalReal`, no se podía montar
        /// exacto con los discos que hay.
        public var totalPedido: Double

        public var esExacto: Bool {
            abs(totalReal - totalPedido) < 0.001
        }

        /// Discos repetidos agrupados: `[(20, 2), (2.5, 1)]`. Es como se lee
        /// de un vistazo, y como se dice en voz alta.
        public var agrupadosPorLado: [(peso: Double, cuantos: Int)] {
            var salida: [(peso: Double, cuantos: Int)] = []
            for disco in porLado {
                if let ultimo = salida.last, ultimo.peso == disco {
                    salida[salida.count - 1].cuantos += 1
                } else {
                    salida.append((disco, 1))
                }
            }
            return salida
        }

        public static func == (izquierda: Resultado, derecha: Resultado) -> Bool {
            izquierda.porLado == derecha.porLado
                && izquierda.totalReal == derecha.totalReal
                && izquierda.totalPedido == derecha.totalPedido
        }
    }

    /// Por qué no hay nada que montar.
    public enum Imposible: Error, Equatable, Sendable {
        /// El peso pedido no llega ni a lo que pesa la barra sola.
        case menosQueLaBarra(barra: Double)
        /// Justo la barra, sin discos. No es un fallo, pero hay que decirlo.
        case soloLaBarra
        /// No hay discos configurados.
        case sinDiscos
    }

    public var barra: Double
    public var discos: [Double]

    public init(barra: Double = CalculadoraDiscos.barraHabitual,
                discos: [Double] = CalculadoraDiscos.discosHabituales) {
        // Se saneca aquí y no en cada llamada: la barra y los discos salen de
        // campos que escribe el usuario, así que pueden llegar a cero, en
        // negativo o infinitos, y un disco de 0 kg haría un bucle infinito al
        // repartir.
        self.barra = barra.isFinite && barra > 0 ? barra : CalculadoraDiscos.barraHabitual
        self.discos = discos
            .filter { $0.isFinite && $0 > 0 }
            .sorted(by: >)
    }

    /// Reparte el peso en pares de discos, del más grande al más pequeño.
    ///
    /// Es el algoritmo voraz, que con los juegos de discos reales da siempre
    /// el reparto con menos discos. No se busca el óptimo exacto a propósito:
    /// con discos de 25, 20, 15, 10, 5, 2.5 y 1.25 coinciden, y lo que sí
    /// importa es que nunca se pase del peso pedido.
    public func repartir(_ total: Double) -> Result<Resultado, Imposible> {
        guard total.isFinite else { return .failure(.menosQueLaBarra(barra: barra)) }
        guard !discos.isEmpty else { return .failure(.sinDiscos) }
        guard total >= barra else { return .failure(.menosQueLaBarra(barra: barra)) }

        let aRepartir = (total - barra) / 2
        guard aRepartir > 0 else { return .failure(.soloLaBarra) }

        var queda = aRepartir
        var puestos: [Double] = []
        for disco in discos {
            // Mientras quepa y no se pase del tope. El margen absorbe el error
            // de coma flotante: sin él, 1.25 restado cuatro veces deja un
            // residuo que cuela un disco de más.
            while queda + 0.0001 >= disco, puestos.count < Self.maxPorLado {
                puestos.append(disco)
                queda -= disco
            }
        }

        guard !puestos.isEmpty else { return .failure(.soloLaBarra) }

        let montado = barra + puestos.reduce(0, +) * 2
        return .success(Resultado(porLado: puestos, totalReal: montado, totalPedido: total))
    }
}
