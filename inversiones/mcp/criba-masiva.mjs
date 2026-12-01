/**
 * Criba de todo el mercado de EE. UU. con el método de Buffett.
 *
 * En vez de descargar las cuentas de cada empresa (2-5 MB cada una), pide a
 * la SEC cada dato contable para todas las empresas a la vez y por año
 * («frames»). Con unas doscientas peticiones salen cinco ejercicios de varios
 * miles de empresas. Después solo se pide el precio de las que pasan el
 * filtro de calidad, que son pocas.
 *
 * Limitación que hay que decir al usar el resultado: sin últimos doce
 * meses, el año más reciente es el último ejercicio cerrado. Las candidatas
 * se confirman después con el análisis completo (cribar_mercado lo hace).
 */

import { cotizacion, esFinanciera, fichaSEC, frameSEC, mapaTickers } from './fuentes.mjs'
import { analizar, filaResumen, valorBuffett } from './valoracion.mjs'
import { CONCEPTOS_BALANCE, CONCEPTOS_FLUJO, ajustarSplits } from './xbrl.mjs'

const FLUJOS = ['ingresos', 'beneficioNeto', 'fco', 'capex', 'amortizacion', 'sbc', 'ebit', 'beneficioBruto', 'costeVentas', 'preImpuestos', 'intereses']
const BALANCE = ['activos', 'activoCorriente', 'pasivoCorriente', 'patrimonio', 'caja', 'inversionesCP', 'deudaLP', 'deudaLPNoCorriente', 'deudaLPCorriente', 'deudaCorriente', 'papelComercial', 'prestamosCP']

/** Valor de un dato con etiquetas alternativas: la primera que tenga la empresa. */
function primero(mapas, cik) {
  for (const m of mapas) if (m && m[cik]) return m[cik]
  return null
}

/**
 * Periodos a pedir. Los flujos van por año natural (la SEC asigna cada
 * ejercicio al año que mejor encaja) y el balance, al último trimestre con
 * datos de cada empresa.
 */
export function periodos(anioFinal) {
  const anios = [anioFinal - 4, anioFinal - 3, anioFinal - 2, anioFinal - 1, anioFinal]
  const siguiente = anioFinal + 1
  return {
    anios,
    balance: [`CY${siguiente}Q3I`, `CY${siguiente}Q2I`, `CY${siguiente}Q1I`, `CY${anioFinal}Q4I`],
    cierres: anios.map((a) => `CY${a}Q4I`),
  }
}

/**
 * Todas las peticiones a la SEC (unas 230), cacheadas una semana. Con
 * `hastaMs` se corta al llegar a esa hora y devuelve `completo: false`: lo ya
 * descargado queda en caché y la siguiente llamada sigue por ahí. Así cabe
 * en el tiempo de una llamada a una herramienta.
 */
export async function descargarFrames(anioFinal, { hastaMs = Infinity, pedir = frameSEC } = {}) {
  const { anios, balance, cierres } = periodos(anioFinal)
  const tareas = []
  for (const clave of FLUJOS) for (const c of CONCEPTOS_FLUJO[clave]) for (const a of anios) tareas.push(['flujo', clave, c, 'USD', `CY${a}`])
  for (const clave of BALANCE) for (const c of CONCEPTOS_BALANCE[clave]) for (const p of balance) tareas.push(['balance', clave, c, 'USD', p])
  for (const clave of ['patrimonio', 'activos']) for (const c of CONCEPTOS_BALANCE[clave]) for (const p of cierres) tareas.push(['cierre', clave, c, 'USD', p])
  for (const a of anios) tareas.push(['flujo', 'accionesDiluidas', 'WeightedAverageNumberOfDilutedSharesOutstanding', 'shares', `CY${a}`])
  for (const p of balance.slice(0, 3)) tareas.push(['dei', 'acciones', 'EntityCommonStockSharesOutstanding', 'shares', p])

  const frames = { flujo: {}, balance: {}, cierre: {}, dei: {} }
  let hechas = 0
  for (const [tipo, clave, concepto, unidad, periodo] of tareas) {
    if (Date.now() > hastaMs) break
    const mapa = await pedir(tipo === 'dei' ? 'dei' : 'us-gaap', concepto, unidad, periodo)
    frames[tipo][clave] ??= {}
    frames[tipo][clave][periodo] ??= []
    frames[tipo][clave][periodo].push(mapa)
    hechas++
  }
  return { frames, completo: hechas === tareas.length, hechas, total: tareas.length }
}

/** Deuda total en el balance, con el mismo criterio que deudaEn de xbrl.mjs. */
function deudaDe(v) {
  const corriente = v.deudaLPCorriente !== null ? v.deudaLPCorriente + (v.papelComercial ?? 0) + (v.prestamosCP ?? 0) : v.deudaCorriente ?? (v.papelComercial ?? 0) + (v.prestamosCP ?? 0)
  if (v.deudaLPNoCorriente !== null) return { total: v.deudaLPNoCorriente + corriente, criterio: 'no corriente + corriente' }
  if (v.deudaLP !== null) return { total: v.deudaLP + corriente, criterio: 'LongTermDebt + corriente (conservador)' }
  return { total: corriente, criterio: 'solo deuda corriente' }
}

/**
 * El objeto `datos` de una empresa a partir de los frames, con el mismo
 * formato que extraerDatosSEC para que analizar() no note la diferencia.
 */
export function datosDesdeFrames(frames, cik, anioFinal, { ticker, nombre } = {}) {
  const { anios, balance, cierres } = periodos(anioFinal)
  const serie = (clave) => anios.map((a) => primero(frames.flujo[clave]?.[`CY${a}`] || [], cik)?.[0] ?? null)
  const anual = { fines: anios.map((a) => `${a}-12-31`) }
  for (const clave of [...FLUJOS, 'accionesDiluidas']) anual[clave] = serie(clave)
  anual.accionesDiluidas = ajustarSplits(anual.accionesDiluidas)
  for (const clave of ['patrimonio', 'activos']) anual[clave] = cierres.map((p) => primero(frames.cierre[clave]?.[p] || [], cik)?.[0] ?? null)

  // Balance: el trimestre más reciente en el que la empresa tiene activos.
  const periodoBalance = balance.find((p) => primero(frames.balance.activos?.[p] || [], cik))
  const valores = {}
  let fechaBalance = null
  for (const clave of BALANCE) {
    const x = periodoBalance ? primero(frames.balance[clave]?.[periodoBalance] || [], cik) : null
    valores[clave] = x?.[0] ?? null
    if (clave === 'activos') fechaBalance = x?.[1] ?? null
  }
  const deuda = deudaDe(valores)

  const portada = balance.slice(0, 3).map((p) => primero(frames.dei.acciones?.[p] || [], cik)).find(Boolean)
  const ultimaDiluida = anual.accionesDiluidas[anual.accionesDiluidas.length - 1]
  let acciones = portada?.[0] ?? null
  let accionesFuente = portada ? `portada del informe (${portada[1]})` : null
  if (ultimaDiluida && (!acciones || acciones < 0.5 * ultimaDiluida)) {
    acciones = ultimaDiluida
    accionesFuente = `media diluida de ${anioFinal}`
  }

  const ultimo = anios.length - 1
  const ttm = {}
  for (const clave of FLUJOS) if (anual[clave][ultimo] !== null) ttm[clave] = anual[clave][ultimo]
  const finIngresos = primero(frames.flujo.ingresos?.[`CY${anioFinal}`] || [], cik)?.[1] ?? null

  return {
    nombre: nombre ?? null,
    ticker: ticker ?? null,
    moneda: 'USD',
    fuente: `SEC EDGAR (frames, ejercicios ${anios[0]}-${anioFinal})`,
    fechaBalance,
    ttm,
    ttmDetalle: { ingresos: { fin: finIngresos } },
    ttmEsUltimoAnual: true,
    balance: {
      activos: valores.activos,
      activoCorriente: valores.activoCorriente,
      pasivoCorriente: valores.pasivoCorriente,
      patrimonio: valores.patrimonio,
      caja: valores.caja,
      inversionesCP: valores.inversionesCP,
      deuda: deuda.total,
      deudaCriterio: deuda.criterio,
    },
    acciones,
    accionesFuente,
    accionesFecha: portada?.[1] ?? null,
    anual,
  }
}

/**
 * ¿Pasa el filtro de calidad sin mirar el precio? La calidad no depende de
 * la cotización, así que se puede cribar a miles sin pedir un solo precio.
 */
export function pasaCalidad(datos, financiera = false) {
  const b = valorBuffett(datos, null, { financiera })
  return b.esNegocioBuffett && b.veredicto !== 'no genera caja' && b.motivo !== 'Menos de dos años de beneficio del propietario'
}

/**
 * Lo que hace dudar de una valoración hecha con datos agregados: no se
 * vende como oportunidad hasta que alguien lo mire.
 */
export function dudasDeDatos({ analisis, anioFinal, precio = {}, ficha = null }) {
  const dudas = []
  if (['20-F', '40-F'].includes(ficha?.informeAnual)) {
    dudas.push(`Presenta ${ficha.informeAnual}: si cotiza como ADR, acciones y precio no son la misma unidad, y a veces las cifras no están en dólares`)
  }
  for (const s of precio.splits || []) {
    if (s.fecha > `${anioFinal}-12-31`) {
      dudas.push(`Yahoo marca un split ${s.factor}:1 el ${s.fecha}, posterior a las cuentas usadas: si fue una escisión, las cuentas son de la empresa de antes`)
    }
  }
  const per = analisis.multiplos?.per
  if (per !== null && per !== undefined && per > 0 && per < 3) {
    dudas.push(`PER de ${per}: o los datos están mal, o hay un beneficio extraordinario, o el precio se ha hundido por algo que las cuentas aún no recogen`)
  }
  return dudas
}

/**
 * La criba completa. Devuelve las empresas que pasan el filtro de calidad de
 * Buffett, ordenadas de más barata a más cara respecto a su valor.
 *
 * Por pasos, de lo barato a lo caro: frames (unas 230 peticiones para todas
 * las empresas), filtro de calidad sin red, y solo para las que lo pasan,
 * ficha de la SEC (sector, tipo de informe) y precio. Si se acaba el tiempo
 * devuelve `pendientes` y la siguiente llamada sigue desde la caché.
 *
 * @param opciones.anioFinal          último ejercicio cerrado (por defecto, el año pasado)
 * @param opciones.ingresosMinimosM   descarta empresas más pequeñas (millones de USD)
 * @param opciones.capitalizacionMinimaM  descarta las de menos capitalización
 * @param opciones.presupuestoMs      tiempo total de la llamada
 */
export async function cribarMercado({ anioFinal, ingresosMinimosM = 200, capitalizacionMinimaM = 300, presupuestoMs = 50000, hoy } = {}) {
  const inicio = Date.now()
  const anio = anioFinal ?? new Date().getUTCFullYear() - 1
  const descarga = await descargarFrames(anio, { hastaMs: inicio + presupuestoMs })
  if (!descarga.completo) {
    return {
      ejercicio: anio,
      completo: false,
      progreso: `${descarga.hechas} de ${descarga.total} datos de la SEC descargados`,
      siguientePaso: 'Vuelve a llamar a cribar_mercado: lo descargado está en caché y sigue por donde se quedó.',
    }
  }
  const { frames } = descarga
  const tickers = await mapaTickers()
  const porCik = {}
  for (const [t, v] of Object.entries(tickers)) if (!porCik[v.cik]) porCik[v.cik] = { ticker: t, nombre: v.nombre }

  // Universo: toda empresa con ticker, beneficio declarado e ingresos mínimos.
  const ciks = new Set()
  for (const mapa of frames.flujo.beneficioNeto[`CY${anio}`] || []) for (const cik of Object.keys(mapa)) ciks.add(Number(cik))
  let universo = 0
  const candidatas = []
  for (const cik of ciks) {
    const id = porCik[cik]
    if (!id) continue
    const datos = datosDesdeFrames(frames, cik, anio, id)
    if (!(datos.ttm.ingresos >= ingresosMinimosM * 1e6)) continue
    universo++
    // Sin código SIC (una petición por empresa) no se sabe si es un banco o
    // una aseguradora, y se juzgan distinto: como industriales, su flujo
    // operativo incluye depósitos y primas y salen baratísimas; como
    // financieras, a una industrial no se le mira la deuda. Entra si pasa de
    // cualquiera de las dos maneras y la ficha decide después.
    if (pasaCalidad(datos) || pasaCalidad(datos, true)) candidatas.push(datos)
  }

  const filas = []
  const pendientes = []
  const errores = []
  let descartadasAlConfirmarSector = 0
  for (const datos of candidatas) {
    if (Date.now() - inicio > presupuestoMs) {
      pendientes.push(datos.ticker)
      continue
    }
    try {
      const ficha = await fichaSEC(datos.ticker).catch(() => null)
      const financiera = esFinanciera(ficha?.sic ?? null)
      // Entró como industrial o como posible financiera; con el sector ya
      // confirmado, tiene que pasar con el tratamiento que le toca.
      if (!pasaCalidad(datos, financiera)) {
        descartadasAlConfirmarSector++
        continue
      }
      const precio = await cotizacion(datos.ticker, { vigencia: 12 * 3600000 })
      if (precio.moneda !== 'USD') continue
      for (const s of precio.splits || []) {
        if (datos.acciones && datos.accionesFecha && s.fecha > datos.accionesFecha) datos.acciones *= s.factor
      }
      const a = analizar(datos, precio, { hoy, financiera })
      if (a.tamano.capitalizacionM !== null && a.tamano.capitalizacionM < capitalizacionMinimaM) continue
      const fila = { ...filaResumen(a), capitalizacionM: a.tamano.capitalizacionM, sector: ficha?.sector ?? null, financiera }
      const dudas = dudasDeDatos({ analisis: a, anioFinal: anio, precio, ficha })
      if (dudas.length) {
        fila.dudas = dudas
        if (fila.buffettVeredicto === 'comprar' || fila.buffettVeredicto === 'vigilar') fila.buffettVeredicto = 'revisar datos'
      }
      filas.push(fila)
    } catch (error) {
      errores.push({ ticker: datos.ticker, error: error.message })
    }
  }
  const orden = { comprar: 0, vigilar: 1, 'revisar datos': 2, 'cíclica en pico': 3, caro: 4 }
  filas.sort((x, y) => (orden[x.buffettVeredicto] ?? 9) - (orden[y.buffettVeredicto] ?? 9) || (x.buffettPrecioSobreValorPct ?? 1e9) - (y.buffettPrecioSobreValorPct ?? 1e9))
  return {
    ejercicio: anio,
    completo: pendientes.length === 0,
    empresasConCuentas: ciks.size,
    universo,
    pasanCalidad: candidatas.length - descartadasAlConfirmarSector - pendientes.length,
    valoradas: filas.length,
    filas,
    pendientes,
    errores,
  }
}
