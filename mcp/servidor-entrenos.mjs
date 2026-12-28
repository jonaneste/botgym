#!/usr/bin/env node
/**
 * Servidor MCP que expone tu historial de entrenamiento a Claude.
 *
 * Lee el `entrenos.json` que escribe la app Entrenos en la carpeta que le
 * indicaste, y lo sirve en consultas estructuradas en lugar de obligar a
 * tragarse el archivo entero: así Claude puede preguntar "¿cómo va mi press
 * banca?" sin cargar dos años de series.
 *
 * Sin dependencias a propósito. Solo hace falta `node`, nada de `npm install`.
 *
 * Uso:
 *   ENTRENOS_JSON=/ruta/a/entrenos.json node servidor-entrenos.mjs
 *   node servidor-entrenos.mjs /ruta/a/entrenos.json
 */

import { readFileSync, statSync, mkdirSync, writeFileSync, readdirSync } from 'node:fs'
import { homedir } from 'node:os'
import { dirname, join } from 'node:path'

const VERSION = '1.0.0'
const PESO_SECUNDARIO = 0.5

// Grupos que la app exporta pero que no son un músculo, así que no pueden
// sumar series: un bucket «sinClasificar» en el recuento se leería como un
// grupo más y falsearía el reparto que esta herramienta sirve a Claude.
const GRUPOS_QUE_NO_CUENTAN = new Set(['sinClasificar'])

// ─── Localizar el archivo ────────────────────────────────────────────────────

function rutasCandidatas() {
  const explicita = process.env.ENTRENOS_JSON || process.argv[2]
  if (explicita) return [explicita]
  const icloud = join(homedir(), 'Library', 'Mobile Documents', 'com~apple~CloudDocs')
  return [
    join(icloud, 'Entrenos', 'entrenos.json'),
    join(icloud, 'entrenos.json'),
    join(homedir(), 'Entrenos', 'entrenos.json'),
    'entrenos.json',
  ]
}

let cache = { ruta: null, mtime: 0, datos: null }

/// La ruta del archivo que se acabó leyendo. Las propuestas se escriben en
/// esa misma carpeta: es la que el usuario eligió en la app, y la única que
/// la app sabe mirar.
let rutaEnUso = null

function cargarDatos() {
  for (const ruta of rutasCandidatas()) {
    let info
    try {
      info = statSync(ruta)
    } catch {
      continue
    }
    const mtime = info.mtimeMs
    if (cache.ruta === ruta && cache.mtime === mtime && cache.datos) {
      return cache.datos
    }
    const datos = JSON.parse(readFileSync(ruta, 'utf8'))
    cache = { ruta, mtime, datos }
    rutaEnUso = ruta
    return datos
  }
  throw new Error(
    'No encuentro entrenos.json. Pásame la ruta con la variable de entorno ' +
      'ENTRENOS_JSON o como primer argumento. Busqué en: ' +
      rutasCandidatas().join(', ')
  )
}

// ─── Utilidades ──────────────────────────────────────────────────────────────

/** Lunes a las 00:00 de la semana en que cae la fecha. */
function inicioSemana(fecha) {
  const d = new Date(fecha)
  d.setHours(0, 0, 0, 0)
  // getDay(): 0 = domingo. Se desplaza para que el lunes sea el día 0.
  const desplazamiento = (d.getDay() + 6) % 7
  d.setDate(d.getDate() - desplazamiento)
  return d
}

/** YYYY-MM-DD de una fecha en hora LOCAL. */
function fechaLocalISO(d) {
  // No se usa toISOString(): convierte a UTC, y en zonas al este de Greenwich
  // el lunes 00:00 local es el domingo en UTC, con lo que todas las semanas
  // saldrían empezando en domingo.
  const año = d.getFullYear()
  const mes = String(d.getMonth() + 1).padStart(2, '0')
  const dia = String(d.getDate()).padStart(2, '0')
  return `${año}-${mes}-${dia}`
}

function claveSemana(fecha) {
  return fechaLocalISO(inicioSemana(fecha))
}

/** 1RM estimado por Epley. */
function epley(peso, reps) {
  if (!(peso > 0) || !(reps >= 1)) return null
  if (reps === 1) return peso
  return peso * (1 + reps / 30)
}

function redondear(valor, decimales = 1) {
  if (valor === null || valor === undefined || !isFinite(valor)) return null
  const factor = 10 ** decimales
  return Math.round(valor * factor) / factor
}

/** Series que cuentan: completadas y no de calentamiento. */
function seriesEfectivas(ejercicio) {
  return (ejercicio.series || []).filter((s) => !s.calentamiento)
}

function volumenDeEjercicio(ejercicio) {
  return seriesEfectivas(ejercicio).reduce((suma, s) => suma + s.peso * s.repeticiones, 0)
}

function volumenDeEntreno(entreno) {
  return (entreno.ejercicios || []).reduce((suma, e) => suma + volumenDeEjercicio(e), 0)
}

function contarSeries(entreno) {
  return (entreno.ejercicios || []).reduce((suma, e) => suma + seriesEfectivas(e).length, 0)
}

/**
 * Series hechas que no se pueden repartir por músculo.
 *
 * Existe para que `series` y `seriesPorGrupo` cuadren. Sin esto, un ejercicio
 * sin clasificar sumaba al total y no a ningún grupo, y la diferencia no se
 * explicaba en ningún sitio: quien leyera los dos números a la vez concluiría
 * que falta volumen donde no falta, o se inventaría a qué grupo asignarlo.
 */
function contarSeriesSinClasificar(entrenos) {
  let total = 0
  for (const entreno of entrenos) {
    for (const ejercicio of entreno.ejercicios || []) {
      if (!GRUPOS_QUE_NO_CUENTAN.has(ejercicio.grupoPrincipal)) continue
      total += seriesEfectivas(ejercicio).length
    }
  }
  return total
}

/** Nombres de los ejercicios sin clasificar que aparecen en estos entrenos. */
function ejerciciosSinClasificar(entrenos) {
  const nombres = new Set()
  for (const entreno of entrenos) {
    for (const ejercicio of entreno.ejercicios || []) {
      if (!GRUPOS_QUE_NO_CUENTAN.has(ejercicio.grupoPrincipal)) continue
      if (seriesEfectivas(ejercicio).length > 0) nombres.add(ejercicio.nombre)
    }
  }
  return [...nombres].sort()
}

/**
 * Series por grupo muscular: el principal suma 1 y cada secundario 0,5.
 *
 * Los grupos de `GRUPOS_QUE_NO_CUENTAN` se omiten, igual que hace
 * `ServicioVolumen` en la app.
 */
function seriesPorGrupo(entrenos) {
  const cuenta = {}
  for (const entreno of entrenos) {
    for (const ejercicio of entreno.ejercicios || []) {
      const n = seriesEfectivas(ejercicio).length
      if (n === 0) continue
      const principal = ejercicio.grupoPrincipal
      if (principal && !GRUPOS_QUE_NO_CUENTAN.has(principal)) {
        cuenta[principal] = (cuenta[principal] || 0) + n
      }
      const secundarios = new Set(ejercicio.gruposSecundarios || [])
      secundarios.delete(principal)
      for (const grupo of secundarios) {
        if (GRUPOS_QUE_NO_CUENTAN.has(grupo)) continue
        cuenta[grupo] = (cuenta[grupo] || 0) + n * PESO_SECUNDARIO
      }
    }
  }
  return Object.fromEntries(
    Object.entries(cuenta)
      .map(([g, v]) => [g, redondear(v)])
      .sort((a, b) => b[1] - a[1])
  )
}

function normalizar(texto) {
  return (texto || '')
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .trim()
}

function duracionMin(entreno) {
  if (!entreno.fechaFin) return null
  const ms = new Date(entreno.fechaFin) - new Date(entreno.fechaInicio)
  return redondear(ms / 60000, 0)
}

/** Ritmo como "5:00 /km". Se redondea el total ANTES de dividir, o 359,6
 *  s/km saldría como "5:60". */
function textoRitmo(segundosPorKm) {
  if (!(segundosPorKm > 0) || !isFinite(segundosPorKm)) return null
  const total = Math.round(segundosPorKm)
  return `${Math.floor(total / 60)}:${String(total % 60).padStart(2, '0')} /km`
}

function textoSerie(serie, tipo) {
  if (tipo === 'tiempo') {
    const t = `${serie.segundos ?? 0} s`
    return serie.peso > 0 ? `${serie.peso} kg × ${t}` : t
  }
  const base = serie.peso > 0 ? `${serie.peso} kg × ${serie.repeticiones}` : `× ${serie.repeticiones}`
  return serie.rir !== null && serie.rir !== undefined ? `${base} (RIR ${serie.rir})` : base
}

// ─── Herramientas ────────────────────────────────────────────────────────────

const HERRAMIENTAS = [
  {
    name: 'resumen_general',
    description:
      'Visión de conjunto de todo el historial: cuántos entrenos, desde cuándo, ' +
      'volumen total, ejercicios distintos y carreras. Empieza por aquí para ' +
      'situarte antes de pedir detalle. Si «ejerciciosSinClasificar» no está ' +
      'vacío, esos ejercicios no tienen grupo muscular asignado y sus series no ' +
      'entran en ningún reparto por músculo: dilo antes de juzgar el equilibrio ' +
      'entre grupos, y no adivines a qué grupo pertenecen.',
    inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  },
  {
    name: 'resumen_semanal',
    description:
      'Semana a semana: entrenos, series, volumen, series por grupo muscular y ' +
      'kilómetros corridos. Es la vista para juzgar si el volumen sube, baja o ' +
      'está desequilibrado entre grupos. «series» es el total de la semana y ' +
      '«seriesPorGrupo» lo reparte por músculo, contando 1 el grupo principal y ' +
      '0,5 cada secundario; por eso el reparto no suma el total. Lo que falta ' +
      'por no tener grupo asignado va aparte, en «seriesSinClasificar».',
    inputSchema: {
      type: 'object',
      properties: {
        semanas: {
          type: 'integer',
          description: 'Cuántas semanas hacia atrás, incluida la actual. Por defecto 8.',
          minimum: 1,
          maximum: 104,
        },
      },
      additionalProperties: false,
    },
  },
  {
    name: 'historial_ejercicio',
    description:
      'Todas las sesiones de un ejercicio, con sus series y el 1RM estimado de ' +
      'cada sesión. El nombre se busca ignorando mayúsculas y acentos, y por ' +
      'coincidencia parcial: "press banca" encuentra "Press banca con barra".',
    inputSchema: {
      type: 'object',
      properties: {
        nombre: { type: 'string', description: 'Nombre o parte del nombre del ejercicio.' },
        limite: {
          type: 'integer',
          description: 'Cuántas sesiones devolver, de más reciente a más antigua. Por defecto 20.',
          minimum: 1,
          maximum: 200,
        },
      },
      required: ['nombre'],
      additionalProperties: false,
    },
  },
  {
    name: 'records',
    description:
      'Récords personales por ejercicio: peso máximo, mejor 1RM estimado y mejor ' +
      'volumen en una sesión, cada uno con su fecha. Sin nombre, devuelve todos.',
    inputSchema: {
      type: 'object',
      properties: {
        nombre: { type: 'string', description: 'Opcional. Filtra a un ejercicio.' },
      },
      additionalProperties: false,
    },
  },
  {
    name: 'ultimos_entrenos',
    description:
      'Los últimos entrenos con todo el detalle: ejercicios, series, RIR, notas y ' +
      'la molestia de hombro y rodilla si se anotó. Es lo que hay que leer para ' +
      'comentar una sesión concreta.',
    inputSchema: {
      type: 'object',
      properties: {
        limite: { type: 'integer', description: 'Cuántos. Por defecto 3.', minimum: 1, maximum: 50 },
      },
      additionalProperties: false,
    },
  },
  {
    name: 'rutinas',
    description:
      'Las rutinas configuradas con sus objetivos: series, rango de repeticiones, ' +
      'RIR y descanso de cada ejercicio. Sirve para comparar lo planificado con lo ' +
      'que de verdad se hizo.',
    inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  },
  {
    name: 'ejercicios_disponibles',
    description:
      'El catálogo entero de ejercicios de la app, con grupo muscular, material ' +
      'y tipo de registro. Es lo que hay que mirar ANTES de proponer una rutina: ' +
      'un ejercicio que no esté aquí no existe en la app. Incluye los que todavía ' +
      'no se han hecho nunca, que `historial_ejercicio` no puede encontrar.',
    inputSchema: {
      type: 'object',
      properties: {
        grupo: {
          type: 'string',
          description: 'Opcional. Filtra por grupo muscular, principal o secundario.',
        },
        material: {
          type: 'string',
          description: 'Opcional. Filtra por material: barra, mancuerna, polea, maquina…',
        },
      },
      additionalProperties: false,
    },
  },
  {
    name: 'proponer_rutina',
    description:
      'Escribe una rutina en la carpeta de la app para que la importes con un ' +
      'toque. NO la añade a la app por su cuenta: la deja propuesta y tú la ' +
      'revisas y la aceptas en Ajustes → Importar rutinas. Valida antes de ' +
      'escribir, contra tu catálogo real y contra los límites del importador, ' +
      'así que si un ejercicio no existe o un rango es imposible te lo dice ' +
      'aquí y no después de pegarla. Mira `ejercicios_disponibles` primero.',
    inputSchema: {
      type: 'object',
      properties: {
        carpeta: {
          type: 'string',
          description: 'Carpeta donde caen las rutinas. Si se omite, van sueltas.',
        },
        rutinas: {
          type: 'array',
          minItems: 1,
          description: 'Las rutinas, en el formato de docs/ESQUEMA-RUTINA-JSON.md.',
          items: {
            type: 'object',
            properties: {
              nombre: { type: 'string' },
              notas: { type: 'string' },
              ejercicios: {
                type: 'array',
                minItems: 1,
                items: {
                  type: 'object',
                  properties: {
                    nombre: { type: 'string', description: 'Tiene que existir en tu biblioteca.' },
                    series: { type: 'integer', minimum: 1, maximum: 20 },
                    reps: { type: 'string', description: 'Rango objetivo: "8-10", "15", "30-45s".' },
                    rir: { type: 'string', description: 'Repeticiones en reserva: "2" o "2-3".' },
                    descanso: { type: 'integer', minimum: 0, maximum: 1800 },
                    notas: { type: 'string' },
                    superserie: { type: 'string', description: 'Etiqueta: "A", "B"…' },
                    grupo: {
                      type: 'string',
                      description:
                        'Grupo muscular, SOLO para un ejercicio que no exista todavía. Sin ' +
                        'esto nace sin clasificar y no cuenta para las series semanales. ' +
                        'Valores: pecho, espalda, dorsal, trapecio, hombroAnterior, ' +
                        'hombroLateral, hombroPosterior, biceps, triceps, antebrazo, ' +
                        'cuadriceps, isquios, gluteo, gemelo, core, lumbar.',
                    },
                    gruposSecundarios: {
                      type: 'array',
                      items: { type: 'string' },
                      description: 'Los que trabaja de forma secundaria. Cuentan media serie.',
                    },
                    material: {
                      type: 'string',
                      enum: ['barra', 'mancuerna', 'polea', 'maquina', 'peso', 'otro'],
                    },
                  },
                  required: ['nombre', 'series'],
                  additionalProperties: false,
                },
              },
            },
            required: ['nombre', 'ejercicios'],
            additionalProperties: false,
          },
        },
      },
      required: ['rutinas'],
      additionalProperties: false,
    },
  },
  {
    name: 'propuestas_pendientes',
    description:
      'Las rutinas que ya has propuesto y todavía no se han importado en la app, ' +
      'con su fecha. Sirve para no proponer dos veces lo mismo.',
    inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  },
  {
    name: 'ajustes',
    description:
      'Los objetivos de series por semana de cada grupo, los saltos de carga de ' +
      'cada material, qué mancuernas hay en el gimnasio y el peso corporal. Hace ' +
      'falta para aconsejar una carga concreta: entre la mancuerna de 20 y la de ' +
      '22,5 no hay nada, y el salto depende de si es barra, polea o máquina.',
    inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  },
  {
    name: 'peso_corporal',
    description:
      'Los pesajes corporales con su media por semana, el ritmo de kilos por ' +
      'semana y lo que falta para el objetivo. Se responde con medias semanales ' +
      'y no con el pesaje de hoy a proposito: el peso de un dia se mueve mas de ' +
      'un kilo por el agua y la sal, asi que comparar dos dias habla de la cena ' +
      'y no de la grasa.',
    inputSchema: {
      type: 'object',
      properties: {
        semanas: {
          type: 'integer',
          description: 'Cuantas semanas devolver. Por defecto 12.',
          minimum: 1,
          maximum: 200,
        },
      },
      additionalProperties: false,
    },
  },
  {
    name: 'plan',
    description:
      'El plan de entrenamiento cargado en la app: qué toca cada día hasta la ' +
      'fecha objetivo, qué días se han cumplido y los kilómetros previstos ' +
      'frente a los corridos de verdad. Es lo que hace falta para saber si va ' +
      'adelantado o atrasado: los entrenos sueltos no lo dicen.',
    inputSchema: {
      type: 'object',
      properties: {
        dias: {
          type: 'integer',
          description: 'Cuántos días devolver desde hoy. Por defecto 14.',
          minimum: 1,
          maximum: 400,
        },
      },
      additionalProperties: false,
    },
  },
  {
    name: 'carreras',
    description:
      'Carreras registradas, que llegan desde Zepp a través de Apple Salud: ' +
      'distancia, duración, ritmo y pulso medio, con resumen por semana.',
    inputSchema: {
      type: 'object',
      properties: {
        semanas: { type: 'integer', description: 'Por defecto 8.', minimum: 1, maximum: 104 },
      },
      additionalProperties: false,
    },
  },
]

function entrenosOrdenados(datos) {
  return [...(datos.entrenos || [])].sort(
    (a, b) => new Date(b.fechaInicio) - new Date(a.fechaInicio)
  )
}

function buscarEjercicios(datos, nombre) {
  const buscado = normalizar(nombre)
  const encontrados = new Map()
  for (const entreno of datos.entrenos || []) {
    for (const ejercicio of entreno.ejercicios || []) {
      if (!normalizar(ejercicio.nombre).includes(buscado)) continue
      if (!encontrados.has(ejercicio.nombre)) encontrados.set(ejercicio.nombre, [])
      encontrados.get(ejercicio.nombre).push({ entreno, ejercicio })
    }
  }
  return encontrados
}

const EJECUTORES = {
  resumen_general() {
    const datos = cargarDatos()
    const entrenos = entrenosOrdenados(datos)
    const nombres = new Set()
    for (const e of entrenos) for (const ej of e.ejercicios || []) nombres.add(ej.nombre)
    const carreras = datos.carreras || []

    return {
      generado: datos.generado,
      entrenos: entrenos.length,
      primerEntreno: entrenos.at(-1)?.fechaInicio ?? null,
      ultimoEntreno: entrenos[0]?.fechaInicio ?? null,
      seriesTotales: entrenos.reduce((s, e) => s + contarSeries(e), 0),
      volumenTotalKg: redondear(entrenos.reduce((s, e) => s + volumenDeEntreno(e), 0), 0),
      ejerciciosDistintos: nombres.size,
      ejerciciosEnBiblioteca: (datos.ejercicios || []).length,
      // Un aviso, no una estadística: mientras haya ejercicios sin grupo, el
      // reparto por músculo está incompleto y conviene decirlo antes de
      // sacar conclusiones de él.
      seriesSinClasificar: contarSeriesSinClasificar(entrenos),
      ejerciciosSinClasificar: ejerciciosSinClasificar(entrenos),
      rutinas: (datos.carpetas || []).reduce((s, c) => s + (c.rutinas || []).length, 0),
      carreras: carreras.length,
      kilometrosTotales: redondear(carreras.reduce((s, c) => s + c.distanciaKm, 0)),
    }
  },

  ejercicios_disponibles({ grupo, material } = {}) {
    const datos = cargarDatos()
    const g = grupo ? normalizar(grupo) : null
    const m = material ? normalizar(material) : null

    // Qué se ha hecho ya y cuándo, para distinguir el catálogo muerto del
    // que se usa: proponer un ejercicio que lleva seis meses sin tocarse no
    // es lo mismo que proponer uno que nunca se ha hecho.
    const ultimaVez = new Map()
    for (const entreno of datos.entrenos || []) {
      for (const ej of entreno.ejercicios || []) {
        const previa = ultimaVez.get(ej.nombre)
        if (!previa || entreno.fechaInicio > previa) ultimaVez.set(ej.nombre, entreno.fechaInicio)
      }
    }

    const lista = (datos.ejercicios || [])
      .filter((e) => {
        if (m && normalizar(e.material || '') !== m) return false
        if (!g) return true
        const grupos = [e.grupoPrincipal, ...(e.gruposSecundarios || [])]
        return grupos.some((x) => normalizar(x || '').includes(g))
      })
      .map((e) => ({
        nombre: e.nombre,
        grupoPrincipal: e.grupoPrincipal,
        gruposSecundarios: e.gruposSecundarios || [],
        material: e.material,
        tipoRegistro: e.tipoRegistro,
        esPersonalizado: e.esPersonalizado === true,
        ultimaVez: ultimaVez.get(e.nombre) ?? null,
      }))
      .sort((a, b) => a.nombre.localeCompare(b.nombre, 'es'))

    return {
      total: lista.length,
      // Decirlo explícitamente evita el error de proponer algo que no existe
      // cuando un filtro no ha encontrado nada.
      nota: lista.length === 0
        ? 'Ningún ejercicio cumple el filtro. No inventes uno: créalo en la app primero.'
        : undefined,
      ejercicios: lista,
    }
  },

  proponer_rutina({ carpeta, rutinas } = {}) {
    const datos = cargarDatos()
    if (!Array.isArray(rutinas) || rutinas.length === 0) {
      throw new Error('Hace falta al menos una rutina.')
    }

    // Se valida contra el catálogo de verdad ANTES de escribir. El importador
    // de la app también lo hace, pero allí el error llega cuando el usuario ya
    // ha abierto la pantalla; aquí llega mientras se está redactando, que es
    // donde se puede corregir.
    const porNombre = new Map()
    for (const e of datos.ejercicios || []) porNombre.set(normalizar(e.nombre), e.nombre)

    const problemas = []
    const desconocidos = new Set()
    let totalEjercicios = 0

    rutinas.forEach((rutina, i) => {
      const donde = `rutinas[${i}]`
      if (!rutina?.nombre) problemas.push(`${donde}.nombre: falta el nombre de la rutina.`)
      const ejercicios = rutina?.ejercicios
      if (!Array.isArray(ejercicios) || ejercicios.length === 0) {
        problemas.push(`${donde}.ejercicios: la rutina no tiene ningún ejercicio.`)
        return
      }
      ejercicios.forEach((ej, j) => {
        totalEjercicios++
        const sitio = `${donde}.ejercicios[${j}]`
        const canonico = porNombre.get(normalizar(ej?.nombre || ''))
        if (!canonico && !ej?.grupo) {
          // Se puede proponer un ejercicio que no exista, pero entonces hay
          // que decir de qué grupo es: creado sin grupo no suma a las series
          // semanales de nada, y el recuento sale mal en silencio.
          desconocidos.add(ej?.nombre ?? '(sin nombre)')
          problemas.push(
            `${sitio}.nombre: «${ej?.nombre}» no está en tu biblioteca. Si es ` +
              'a propósito, añade "grupo" (y "material") para que se cree bien.'
          )
        } else if (canonico && canonico !== ej.nombre) {
          // Se corrige en silencio a la grafía de la app: el importador busca
          // ignorando acentos, pero el archivo queda más claro con el nombre
          // tal y como está guardado.
          ej.nombre = canonico
        }
        if (!Number.isInteger(ej?.series) || ej.series < 1 || ej.series > 20) {
          problemas.push(`${sitio}.series: ${ej?.series} está fuera de 1 a 20.`)
        }
        if (ej?.descanso !== undefined && (!Number.isInteger(ej.descanso) || ej.descanso < 0 || ej.descanso > 1800)) {
          problemas.push(`${sitio}.descanso: ${ej.descanso} está fuera de 0 a 1800 segundos.`)
        }
        if (ej?.reps !== undefined && !/^\s*\d{1,4}\s*(?:[-–a]\s*\d{1,4}\s*)?s?\s*$/i.test(String(ej.reps))) {
          problemas.push(`${sitio}.reps: «${ej.reps}» no es un rango válido. Usa "8-10", "15" o "30-45s".`)
        }
        if (ej?.rir !== undefined && !/^\s*\d{1,2}\s*(?:[-–]\s*\d{1,2}\s*)?$/.test(String(ej.rir))) {
          problemas.push(`${sitio}.rir: «${ej.rir}» no es válido. Usa "2" o "2-3".`)
        }
      })
    })

    if (problemas.length > 0) {
      const aviso = desconocidos.size > 0
        ? ' Mira `ejercicios_disponibles` para ver los nombres que sí existen; no inventes uno nuevo.'
        : ''
      throw new Error(`No la he escrito, hay ${problemas.length} problema(s):\n` +
        problemas.map((x) => `  ${x}`).join('\n') + aviso)
    }

    const documento = { version: 1, ...(carpeta ? { carpeta } : {}), rutinas }
    const carpetaPropuestas = join(dirname(rutaEnUso), 'propuestas')
    mkdirSync(carpetaPropuestas, { recursive: true })

    const marca = new Date().toISOString().slice(0, 19).replace(/[:T]/g, '-')
    const apodo = (rutinas[0].nombre || 'rutina')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-zA-Z0-9]+/g, '-')
      .replace(/^-|-$/g, '')
      .toLowerCase()
      .slice(0, 40)
    const destino = join(carpetaPropuestas, `${marca}-${apodo}.json`)
    writeFileSync(destino, JSON.stringify(documento, null, 2) + '\n', 'utf8')

    return {
      escrita: true,
      archivo: destino,
      rutinas: rutinas.length,
      ejercicios: totalEjercicios,
      siguientePaso:
        'En la app: Ajustes → Exportar, importar y Salud → Importar rutinas. ' +
        'Aparecerá ahí para revisarla y aceptarla. Hasta que no la aceptes, no ' +
        'toca tus datos.',
    }
  },

  propuestas_pendientes() {
    cargarDatos()
    const carpetaPropuestas = join(dirname(rutaEnUso), 'propuestas')
    let archivos = []
    try {
      archivos = readdirSync(carpetaPropuestas).filter((n) => n.endsWith('.json'))
    } catch {
      return { pendientes: 0, propuestas: [] }
    }

    const propuestas = archivos
      .map((nombre) => {
        try {
          const doc = JSON.parse(readFileSync(join(carpetaPropuestas, nombre), 'utf8'))
          return {
            archivo: nombre,
            carpeta: doc.carpeta ?? null,
            rutinas: (doc.rutinas || []).map((r) => ({
              nombre: r.nombre,
              ejercicios: (r.ejercicios || []).length,
            })),
          }
        } catch {
          // Un archivo corrupto se nombra en lugar de tumbar la respuesta:
          // saber que está ahí es parte de la respuesta.
          return { archivo: nombre, error: 'no se puede leer' }
        }
      })
      .sort((a, b) => a.archivo.localeCompare(b.archivo))

    return { pendientes: propuestas.length, propuestas }
  },

  peso_corporal({ semanas = 12 } = {}) {
    const datos = cargarDatos()
    const pesajes = (datos.pesajes || []).filter((p) => p && p.kg > 0)
    const objetivo = datos.ajustes?.objetivoPesoKg ?? null

    if (pesajes.length === 0) {
      return {
        pesajes: 0,
        objetivoKg: objetivo,
        nota:
          'No hay ningun pesaje. O no se ha anotado ninguno, o este entrenos.json ' +
          'es de una version anterior a que la app los guardara: vuelve a volcarlo ' +
          'desde Ajustes -> Datos -> Volcar ahora.',
      }
    }

    // Medias por semana. Una semana sin pesajes NO sale: darla por cero haria
    // parecer una bajada enorme que no ocurrio.
    const porSemana = new Map()
    for (const pesaje of pesajes) {
      const clave = claveSemana(pesaje.fecha)
      if (!porSemana.has(clave)) porSemana.set(clave, [])
      porSemana.get(clave).push(pesaje.kg)
    }

    const todas = [...porSemana.entries()]
      .map(([semana, kilos]) => ({
        semana,
        mediaKg: redondear(kilos.reduce((a, b) => a + b, 0) / kilos.length, 1),
        pesajes: kilos.length,
      }))
      .sort((a, b) => (a.semana < b.semana ? -1 : 1))

    const recortadas = todas.slice(-semanas)
    const ultima = todas[todas.length - 1]
    const anterior = todas[todas.length - 2]

    // El ritmo se reparte entre las semanas que de verdad pasaron: con un hueco
    // de tres semanas, la bajada entera no ocurrio en siete dias.
    let cambioPorSemanaKg = null
    if (ultima && anterior) {
      const dias =
        (new Date(ultima.semana) - new Date(anterior.semana)) / 86400000
      const distancia = dias / 7
      if (distancia > 0) {
        cambioPorSemanaKg = redondear(
          (ultima.mediaKg - anterior.mediaKg) / distancia,
          2
        )
      }
    }

    let faltanKg = null
    let semanasAlObjetivo = null
    if (objetivo > 0 && ultima) {
      faltanKg = redondear(ultima.mediaKg - objetivo, 1)
      // Solo cuando el ritmo acerca de verdad al objetivo. Con el peso subiendo
      // y kilos de sobra, una cuenta de semanas seria negativa y no diria nada.
      if (
        cambioPorSemanaKg &&
        faltanKg !== 0 &&
        faltanKg > 0 === cambioPorSemanaKg < 0
      ) {
        semanasAlObjetivo = redondear(Math.abs(faltanKg / cambioPorSemanaKg), 1)
      }
    }

    const claveDeHoy = claveSemana(new Date())

    return {
      pesajes: pesajes.length,
      objetivoKg: objetivo,
      // La ultima semana que tiene pesajes, que no tiene por que ser esta:
      // puede llevar dos semanas sin pesarse.
      ultimaSemanaConPesajes: ultima ?? null,
      // Solo si esa ultima semana ES la de hoy. Llamar «actual» a la media de
      // hace tres semanas haria creer que el dato esta fresco cuando no lo
      // esta, y sobre eso se aconseja.
      mediaSemanaActualKg:
        ultima && ultima.semana === claveDeHoy ? ultima.mediaKg : null,
      cambioPorSemanaKg,
      faltanKg,
      semanasAlObjetivo,
      semanas: recortadas,
      ultimos: pesajes
        .slice(-10)
        .map((p) => ({ fecha: fechaLocalISO(new Date(p.fecha)), kg: p.kg })),
    }
  },

  ajustes() {
    const datos = cargarDatos()
    const a = datos.ajustes
    if (!a) {
      return {
        disponible: false,
        nota:
          'Este entrenos.json es de una versión anterior y no lleva los ajustes. ' +
          'Vuelve a volcarlo desde la app (Ajustes → Datos → Volcar ahora) para ' +
          'tener objetivos semanales e incrementos de carga.',
      }
    }
    return {
      disponible: true,
      objetivosSemanales: a.objetivosSemanales || {},
      incrementos: {
        barraKg: a.incrementoBarra,
        poleaKg: a.incrementoPolea,
        maquinaKg: a.incrementoMaquina,
        tiempoSegundos: a.incrementoTiempo,
      },
      mancuernasDisponiblesKg: a.mancuernasDisponibles || [],
      // La barra y los discos, para no aconsejar un peso que no se puede
      // montar: entre 60 y 62,5 no hay nada si el disco mas fino es de 1,25.
      pesoBarraKg: a.pesoBarra ?? null,
      discosDisponiblesKg: a.discosDisponibles || [],
      rirPorDefecto: { min: a.rirPorDefectoMin, max: a.rirPorDefectoMax },
      descansoPorDefectoSegundos: a.descansoPorDefectoSegundos,
      pesoCorporalKg: a.pesoCorporal ?? null,
      objetivoPesoKg: a.objetivoPesoKg ?? null,
      sesionesMinimasSemana: a.sesionesMinimasSemana ?? null,
    }
  },

  plan({ dias = 14 } = {}) {
    const datos = cargarDatos()
    const todos = datos.plan || []
    if (todos.length === 0) {
      return {
        disponible: false,
        nota:
          'No hay plan cargado, o el entrenos.json es de una versión anterior. ' +
          'Un plan se deja en la carpeta de propuestas igual que una rutina, con ' +
          'la clave «plan» en vez de «rutinas».',
      }
    }

    const hoy = new Date()
    hoy.setHours(0, 0, 0, 0)
    const ordenados = [...todos].sort((a, b) => new Date(a.fecha) - new Date(b.fecha))
    const dia = (d) => {
      const f = new Date(d.fecha)
      f.setHours(0, 0, 0, 0)
      return f
    }

    const pendientes = ordenados.filter((d) => dia(d) >= hoy).slice(0, dias)
    const pasados = ordenados.filter((d) => dia(d) < hoy)
    // Descansar y pasear no se cumplen, así que no entran en el denominador:
    // con ellos dentro el cumplimiento salía siempre bajo sin que signifique
    // que se haya saltado nada.
    const exigibles = pasados.filter((d) => d.tipo !== 'descanso' && d.tipo !== 'turismo')
    const competicion = ordenados.find((d) => d.tipo === 'competicion')

    return {
      disponible: true,
      hoy: ordenados.find((d) => dia(d).getTime() === hoy.getTime()) || null,
      objetivo: competicion
        ? {
            fecha: competicion.fecha,
            titulo: competicion.titulo,
            diasQueFaltan: Math.round((dia(competicion) - hoy) / 86400000),
          }
        : null,
      cumplimiento: {
        diasExigiblesPasados: exigibles.length,
        hechos: exigibles.filter((d) => d.hecho).length,
        saltados: exigibles.filter((d) => !d.hecho).map((d) => ({ fecha: d.fecha, titulo: d.titulo })),
      },
      kilometros: {
        previstosEnTodoElPlan: redondear(ordenados.reduce((s, d) => s + (d.km || 0), 0)),
        previstosHastaHoy: redondear(exigibles.reduce((s, d) => s + (d.km || 0), 0)),
        corridos: redondear(ordenados.reduce((s, d) => s + (d.kmHechos || 0), 0)),
      },
      proximos: pendientes,
    }
  },

  resumen_semanal({ semanas = 8 } = {}) {
    const datos = cargarDatos()
    const porSemana = new Map()

    const hoy = inicioSemana(new Date())
    for (let i = semanas - 1; i >= 0; i--) {
      const d = new Date(hoy)
      d.setDate(d.getDate() - i * 7)
      porSemana.set(fechaLocalISO(d), { entrenos: [], carreras: [] })
    }

    for (const entreno of datos.entrenos || []) {
      const clave = claveSemana(entreno.fechaInicio)
      if (porSemana.has(clave)) porSemana.get(clave).entrenos.push(entreno)
    }
    for (const carrera of datos.carreras || []) {
      const clave = claveSemana(carrera.fecha)
      if (porSemana.has(clave)) porSemana.get(clave).carreras.push(carrera)
    }

    // Los objetivos se cruzan aquí y no se dejan para quien lea: «12 series de
    // pecho» no dice si está bien o mal sin saber contra qué se compara, y
    // ese número vive en los ajustes de la app.
    const objetivos = datos.ajustes?.objetivosSemanales || {}

    return [...porSemana.entries()].map(([semana, { entrenos, carreras }]) => {
      const porGrupo = seriesPorGrupo(entrenos)
      const conObjetivo = {}
      for (const [grupo, series] of Object.entries(porGrupo)) {
        const objetivo = objetivos[grupo]
        conObjetivo[grupo] = objetivo === undefined
          ? { series }
          : { series, objetivo, cumplido: series >= objetivo }
      }
      // Un grupo con objetivo y cero series no aparece en `porGrupo`, y es
      // justo el caso que hay que ver: la semana que te saltaste las piernas.
      for (const [grupo, objetivo] of Object.entries(objetivos)) {
        if (conObjetivo[grupo] === undefined) {
          conObjetivo[grupo] = { series: 0, objetivo, cumplido: false }
        }
      }

      return {
        semanaDesde: semana,
        entrenos: entrenos.length,
        series: entrenos.reduce((s, e) => s + contarSeries(e), 0),
        volumenKg: redondear(entrenos.reduce((s, e) => s + volumenDeEntreno(e), 0), 0),
        seriesPorGrupo: conObjetivo,
        // Las que `seriesPorGrupo` no reparte, para que los números cuadren.
        seriesSinClasificar: contarSeriesSinClasificar(entrenos),
        carreras: carreras.length,
        kilometros: redondear(carreras.reduce((s, c) => s + c.distanciaKm, 0)),
      }
    })
  },

  historial_ejercicio({ nombre, limite = 20 } = {}) {
    const datos = cargarDatos()
    const encontrados = buscarEjercicios(datos, nombre)

    if (encontrados.size === 0) {
      const todos = new Set()
      for (const e of datos.entrenos || []) for (const ej of e.ejercicios || []) todos.add(ej.nombre)
      return {
        error: `No hay historial de ningún ejercicio que contenga «${nombre}».`,
        ejerciciosConHistorial: [...todos].sort(),
      }
    }

    return [...encontrados.entries()].map(([nombreEjercicio, apariciones]) => {
      const sesiones = apariciones
        .sort((a, b) => new Date(b.entreno.fechaInicio) - new Date(a.entreno.fechaInicio))
        .slice(0, limite)
        .map(({ entreno, ejercicio }) => {
          const efectivas = seriesEfectivas(ejercicio)
          const estimaciones = efectivas
            .map((s) => epley(s.peso, s.repeticiones))
            .filter((v) => v !== null)
          return {
            fecha: entreno.fechaInicio,
            entreno: entreno.nombre,
            series: efectivas.map((s) => textoSerie(s, ejercicio.tipoRegistro)),
            pesoMaximoKg: efectivas.length ? Math.max(...efectivas.map((s) => s.peso)) : 0,
            unRMEstimado: estimaciones.length ? redondear(Math.max(...estimaciones)) : null,
            volumenKg: redondear(volumenDeEjercicio(ejercicio), 0),
            notas: ejercicio.notas || null,
          }
        })
      return {
        ejercicio: nombreEjercicio,
        grupoPrincipal: apariciones[0].ejercicio.grupoPrincipal ?? null,
        gruposSecundarios: apariciones[0].ejercicio.gruposSecundarios ?? [],
        tipoRegistro: apariciones[0].ejercicio.tipoRegistro,
        sesiones,
      }
    })
  },

  records({ nombre } = {}) {
    const datos = cargarDatos()
    const porEjercicio = new Map()

    for (const entreno of datos.entrenos || []) {
      for (const ejercicio of entreno.ejercicios || []) {
        if (nombre && !normalizar(ejercicio.nombre).includes(normalizar(nombre))) continue
        const efectivas = seriesEfectivas(ejercicio)
        if (efectivas.length === 0) continue

        if (!porEjercicio.has(ejercicio.nombre)) {
          porEjercicio.set(ejercicio.nombre, {
            ejercicio: ejercicio.nombre,
            pesoMaximoKg: null,
            fechaPesoMaximo: null,
            mejorUnRM: null,
            fechaMejorUnRM: null,
            mejorVolumenSesionKg: null,
            fechaMejorVolumen: null,
            mejorTiempoSegundos: null,
            fechaMejorTiempo: null,
          })
        }
        const r = porEjercicio.get(ejercicio.nombre)
        const fecha = entreno.fechaInicio

        const peso = Math.max(...efectivas.map((s) => s.peso))
        if (peso > 0 && (r.pesoMaximoKg === null || peso > r.pesoMaximoKg)) {
          r.pesoMaximoKg = peso
          r.fechaPesoMaximo = fecha
        }

        if (ejercicio.tipoRegistro !== 'tiempo') {
          const estimaciones = efectivas
            .map((s) => epley(s.peso, s.repeticiones))
            .filter((v) => v !== null)
          if (estimaciones.length) {
            const mejor = Math.max(...estimaciones)
            if (r.mejorUnRM === null || mejor > r.mejorUnRM) {
              // Se guarda el valor crudo y se redondea al final: comparar
              // contra el redondeado deja que una sesión peor robe la fecha.
              r.mejorUnRM = mejor
              r.fechaMejorUnRM = fecha
            }
          }
        } else {
          const segundos = Math.max(...efectivas.map((s) => s.segundos ?? 0))
          if (segundos > 0 && (r.mejorTiempoSegundos === null || segundos > r.mejorTiempoSegundos)) {
            r.mejorTiempoSegundos = segundos
            r.fechaMejorTiempo = fecha
          }
        }

        const volumen = volumenDeEjercicio(ejercicio)
        if (volumen > 0 && (r.mejorVolumenSesionKg === null || volumen > r.mejorVolumenSesionKg)) {
          r.mejorVolumenSesionKg = volumen
          r.fechaMejorVolumen = fecha
        }
      }
    }

    const lista = [...porEjercicio.values()]
      .map((r) => ({
        ...r,
        mejorUnRM: redondear(r.mejorUnRM),
        mejorVolumenSesionKg: redondear(r.mejorVolumenSesionKg, 0),
      }))
      .sort((a, b) => a.ejercicio.localeCompare(b.ejercicio, 'es'))
    return lista.length ? lista : { error: `Sin récords para «${nombre ?? ''}».` }
  },

  ultimos_entrenos({ limite = 3 } = {}) {
    const datos = cargarDatos()
    return entrenosOrdenados(datos)
      .slice(0, limite)
      .map((entreno) => ({
        fecha: entreno.fechaInicio,
        nombre: entreno.nombre,
        rutinaOrigen: entreno.rutinaOrigen ?? null,
        duracionMinutos: duracionMin(entreno),
        series: contarSeries(entreno),
        volumenKg: redondear(volumenDeEntreno(entreno), 0),
        molestiaHombro: entreno.molestiaHombro ?? null,
        molestiaRodilla: entreno.molestiaRodilla ?? null,
        notas: entreno.notas || null,
        ejercicios: (entreno.ejercicios || []).map((ejercicio) => ({
          nombre: ejercicio.nombre,
          grupoPrincipal: ejercicio.grupoPrincipal ?? null,
          superserie: ejercicio.superserie ?? null,
          notas: ejercicio.notas || null,
          series: seriesEfectivas(ejercicio).map((s) => textoSerie(s, ejercicio.tipoRegistro)),
        })),
      }))
  },

  rutinas() {
    const datos = cargarDatos()
    return (datos.carpetas || []).map((carpeta) => ({
      carpeta: carpeta.nombre,
      rutinas: (carpeta.rutinas || []).map((rutina) => ({
        nombre: rutina.nombre,
        notas: rutina.notas || null,
        seriesTotales: (rutina.ejercicios || []).reduce((s, e) => s + e.series, 0),
        ejercicios: (rutina.ejercicios || []).map((e) => ({
          nombre: e.nombre,
          series: e.series,
          reps: e.reps ?? 'libre',
          rir: e.rir ?? null,
          descansoSegundos: e.descanso,
          superserie: e.superserie ?? null,
          notas: e.notas || null,
        })),
      })),
    }))
  },

  carreras({ semanas = 8 } = {}) {
    const datos = cargarDatos()
    const todas = [...(datos.carreras || [])].sort((a, b) => new Date(b.fecha) - new Date(a.fecha))
    const limite = inicioSemana(new Date())
    limite.setDate(limite.getDate() - (semanas - 1) * 7)
    const recientes = todas.filter((c) => new Date(c.fecha) >= limite)

    const porSemana = new Map()
    for (const carrera of recientes) {
      const clave = claveSemana(carrera.fecha)
      if (!porSemana.has(clave)) porSemana.set(clave, { carreras: 0, km: 0, segundos: 0 })
      const s = porSemana.get(clave)
      s.carreras += 1
      s.km += carrera.distanciaKm
      s.segundos += carrera.duracionSegundos
    }

    return {
      carreras: recientes.map((c) => ({
        fecha: c.fecha,
        distanciaKm: redondear(c.distanciaKm, 2),
        duracionMinutos: redondear(c.duracionSegundos / 60, 0),
        ritmo: textoRitmo(c.ritmoSegundosPorKm),
        pulsoMedio: c.pulsoMedio ? redondear(c.pulsoMedio, 0) : null,
        origen: c.origen ?? null,
      })),
      porSemana: [...porSemana.entries()]
        .sort()
        .map(([semana, s]) => ({
          semanaDesde: semana,
          carreras: s.carreras,
          kilometros: redondear(s.km),
          ritmoMedio: s.km ? textoRitmo(s.segundos / s.km) : null,
        })),
    }
  },
}

// ─── Protocolo MCP sobre stdio ───────────────────────────────────────────────
// JSON-RPC 2.0, un mensaje por línea. stdout es SOLO protocolo: cualquier
// traza va a stderr, o el cliente se desincroniza.

function responder(id, resultado) {
  process.stdout.write(JSON.stringify({ jsonrpc: '2.0', id, result: resultado }) + '\n')
}

function responderError(id, codigo, mensaje) {
  process.stdout.write(
    JSON.stringify({ jsonrpc: '2.0', id, error: { code: codigo, message: mensaje } }) + '\n'
  )
}

function manejar(mensaje) {
  const { id, method, params } = mensaje

  // Las notificaciones no llevan id y no se responden.
  const esNotificacion = id === undefined || id === null

  // Una notificación (sin id) nunca se responde. Sin esto, un `tools/list`
  // sin id recibía una respuesta sin id y el cliente perdía el hilo.
  if (esNotificacion && method !== 'notifications/initialized' && method !== 'initialized') {
    process.stderr.write(`Notificación ignorada: ${method}\n`)
    return
  }

  switch (method) {
    case 'initialize':
      // Se devuelve la versión que pide el cliente, si la manda: así el
      // servidor no se queda obsoleto cuando el protocolo avanza.
      responder(id, {
        protocolVersion: params?.protocolVersion || '2024-11-05',
        capabilities: { tools: {} },
        serverInfo: { name: 'entrenos', version: VERSION },
      })
      return

    case 'notifications/initialized':
    case 'initialized':
      return

    case 'ping':
      responder(id, {})
      return

    case 'tools/list':
      responder(id, { tools: HERRAMIENTAS })
      return

    case 'tools/call': {
      const nombre = params?.name
      const ejecutor = EJECUTORES[nombre]
      if (!ejecutor) {
        responderError(id, -32602, `Herramienta desconocida: ${nombre}`)
        return
      }
      try {
        const salida = ejecutor(params?.arguments || {})
        responder(id, {
          content: [{ type: 'text', text: JSON.stringify(salida, null, 2) }],
        })
      } catch (error) {
        // isError deja que Claude vea el fallo y lo explique, en lugar de
        // romper la conversación con un error de protocolo.
        responder(id, {
          content: [{ type: 'text', text: `Error: ${error.message}` }],
          isError: true,
        })
      }
      return
    }

    default:
      responderError(id, -32601, `Método no soportado: ${method}`)
  }
}

let pendiente = ''
process.stdin.setEncoding('utf8')
process.stdin.on('data', (trozo) => {
  pendiente += trozo
  let salto
  while ((salto = pendiente.indexOf('\n')) !== -1) {
    const linea = pendiente.slice(0, salto).trim()
    pendiente = pendiente.slice(salto + 1)
    if (!linea) continue
    try {
      manejar(JSON.parse(linea))
    } catch (error) {
      process.stderr.write(`Mensaje ilegible: ${error.message}\n`)
    }
  }
})
process.stdin.on('end', () => process.exit(0))
