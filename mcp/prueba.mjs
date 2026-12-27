#!/usr/bin/env node
/**
 * Prueba del servidor MCP: le habla el protocolo real por stdio y comprueba
 * las respuestas.
 *
 * Sin dependencias, como el servidor. Se ejecuta con:
 *   node mcp/prueba.mjs
 */

import { spawn } from 'node:child_process'
import { mkdtempSync, writeFileSync, readFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { fileURLToPath } from 'node:url'
import { dirname, join } from 'node:path'

const aqui = dirname(fileURLToPath(import.meta.url))
const SERVIDOR = join(aqui, 'servidor-entrenos.mjs')
const EJEMPLO = join(aqui, 'ejemplo', 'entrenos.json')

// ─── Fixture generado, no fijo ───────────────────────────────────────────────
// Las fechas se calculan a partir de HOY. Con fechas absolutas, las
// comprobaciones sobre "las últimas N semanas" dejan de cumplirse al pasar el
// tiempo y la prueba empieza a fallar sola, sin que nadie haya tocado nada.

function inicioSemanaLocal(fecha) {
  const d = new Date(fecha)
  d.setHours(0, 0, 0, 0)
  d.setDate(d.getDate() - ((d.getDay() + 6) % 7))
  return d
}

function sinZona(d) {
  const p = (n) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(
    d.getMinutes()
  )}:00Z`
}

/** Lunes de hace `semanasAtras` semanas, a la hora indicada. */
function diaDeSemana(semanasAtras, diaDentroDeLaSemana = 0, hora = 18) {
  const d = inicioSemanaLocal(new Date())
  d.setDate(d.getDate() - semanasAtras * 7 + diaDentroDeLaSemana)
  d.setHours(hora, 0, 0, 0)
  return d
}

function serie(orden, peso, repeticiones, { rir = 2, calentamiento = false, segundos = null } = {}) {
  return { orden, peso, repeticiones, segundos, rir, calentamiento }
}

/// Medianoche de hace `cuantos` días. Negativo mira al futuro.
function diasAtras(cuantos) {
  const d = new Date()
  d.setHours(0, 0, 0, 0)
  d.setDate(d.getDate() - cuantos)
  return d
}

function generarFixture() {
  // Tres semanas de press banca progresando: 60 kg, luego 60 a más reps, luego 62,5.
  const progresion = [
    { semanasAtras: 2, peso: 60, repes: [9, 9, 8, 8], notas: '' },
    { semanasAtras: 1, peso: 60, repes: [10, 10, 10, 10], notas: 'Buenas sensaciones' },
    { semanasAtras: 0, peso: 62.5, repes: [8, 8, 8, 7], notas: '' },
  ]

  const entrenos = progresion.map(({ semanasAtras, peso, repes, notas }, i) => {
    const inicio = diaDeSemana(semanasAtras)
    const fin = new Date(inicio.getTime() + 72 * 60000)
    return {
      id: `00000000-0000-0000-0000-00000000000${i}`,
      nombre: 'Lunes – Empuje',
      fechaInicio: sinZona(inicio),
      fechaFin: sinZona(fin),
      rutinaOrigen: 'Lunes – Empuje',
      notas,
      // La molestia solo en el más reciente, que es el que lee la prueba.
      molestiaHombro: semanasAtras === 0 ? 3 : null,
      molestiaRodilla: null,
      ejercicios: [
        {
          nombre: 'Press banca con barra',
          grupoPrincipal: 'pecho',
          gruposSecundarios: ['hombroAnterior', 'triceps'],
          tipoRegistro: 'repeticiones',
          notas: '',
          superserie: null,
          // Calentamiento de 40 kg × 15: tiene que quedar fuera de todo.
          series: [
            serie(0, 40, 15, { calentamiento: true }),
            ...repes.map((r, j) => serie(j + 1, peso, r)),
          ],
        },
        {
          nombre: 'Elevaciones laterales',
          grupoPrincipal: 'hombroLateral',
          gruposSecundarios: [],
          tipoRegistro: 'repeticiones',
          notas: '',
          superserie: null,
          series: [0, 1, 2, 3].map((j) => serie(j, 10, 14)),
        },
        {
          // Importado sin grupo y todavía sin revisar: cuenta como serie
          // hecha, pero no puede sumarle a ningún músculo.
          nombre: 'Prensa inclinada 45',
          grupoPrincipal: 'sinClasificar',
          gruposSecundarios: [],
          tipoRegistro: 'repeticiones',
          notas: 'Creado al importar. Revisa el grupo muscular y el material.',
          superserie: null,
          series: [0, 1].map((j) => serie(j, 100, 12)),
        },
      ],
    }
  })

  // Una carrera por semana, el miércoles, siempre a 5:00 /km exactos.
  const carreras = [2, 1, 0].map((semanasAtras, i) => {
    const km = 6 + i * 0.4
    const segundos = km * 300
    return {
      id: `run-${i}`,
      fecha: sinZona(diaDeSemana(semanasAtras, 2, 9)),
      duracionSegundos: segundos,
      distanciaKm: km,
      ritmoSegundosPorKm: 300,
      pulsoMedio: 150 - i,
      calorias: 420,
      origen: 'Zepp',
    }
  })

  return {
    version: 1,
    generado: sinZona(new Date()),
    app: 'Entrenos',
    ejercicios: [
      {
        id: '11111111-1111-1111-1111-111111111111',
        nombre: 'Press banca con barra',
        grupoPrincipal: 'pecho',
        gruposSecundarios: ['hombroAnterior', 'triceps'],
        material: 'barra',
        tipoRegistro: 'repeticiones',
        esPersonalizado: false,
        notas: '',
      },
      // Este se hace en los entrenos, así que tiene fecha de última vez.
      {
        id: '22222222-2222-2222-2222-222222222222',
        nombre: 'Elevaciones laterales',
        grupoPrincipal: 'hombroLateral',
        gruposSecundarios: [],
        material: 'mancuerna',
        tipoRegistro: 'repeticiones',
        esPersonalizado: false,
        notas: '',
      },
      // Nunca se ha hecho: es el que `historial_ejercicio` no puede encontrar
      // y que `ejercicios_disponibles` tiene que listar igualmente.
      {
        id: '33333333-3333-3333-3333-333333333333',
        nombre: 'Curl martillo',
        grupoPrincipal: 'biceps',
        gruposSecundarios: ['antebrazo'],
        material: 'mancuerna',
        tipoRegistro: 'repeticiones',
        esPersonalizado: false,
        notas: '',
      },
    ],
    carpetas: [
      {
        nombre: 'Rutina 5 días',
        rutinas: [
          {
            nombre: 'Lunes – Empuje',
            notas: '',
            ejercicios: [
              { nombre: 'Press banca con barra', series: 4, reps: '8-10', rir: '2-3', descanso: 150, notas: '', superserie: null },
              { nombre: 'Elevaciones laterales', series: 4, reps: '12-15', rir: '1-2', descanso: 60, notas: '', superserie: null },
            ],
          },
        ],
      },
    ],
    entrenos,
    carreras,
    // El plan, también relativo a hoy. Con fechas absolutas, «los días que ya
    // pasaron» deja de significar lo mismo mañana y la prueba falla sola.
    plan: [
      { fecha: sinZona(diasAtras(4)), tipo: 'carrera', titulo: 'Rodaje', notas: '', km: 5, kmHechos: 4.2, rutina: null, hecho: true },
      { fecha: sinZona(diasAtras(3)), tipo: 'gimnasio', titulo: 'Pierna y core', notas: '', km: null, kmHechos: null, rutina: 'Lunes – Empuje', hecho: true },
      // El que se saltó: es el que `plan` tiene que nombrar.
      { fecha: sinZona(diasAtras(2)), tipo: 'carrera', titulo: 'Tirada larga', notas: '', km: 6, kmHechos: null, rutina: null, hecho: false },
      // Descanso en medio: no se puede cumplir, así que no cuenta.
      { fecha: sinZona(diasAtras(1)), tipo: 'descanso', titulo: 'Descanso', notas: '', km: null, kmHechos: null, rutina: null, hecho: false },
      { fecha: sinZona(diasAtras(0)), tipo: 'gimnasioYCarrera', titulo: 'Pecho y tríceps', notas: '', km: 4, kmHechos: null, rutina: 'Martes – Tirón', hecho: false },
      { fecha: sinZona(diasAtras(-3)), tipo: 'carrera', titulo: 'Tirada larga', notas: '', km: 10, kmHechos: null, rutina: null, hecho: false },
      { fecha: sinZona(diasAtras(-10)), tipo: 'competicion', titulo: 'Media maratón de prueba', notas: '', km: 21.1, kmHechos: null, rutina: null, hecho: false },
    ],
    ajustes: {
      // Pecho con objetivo y series hechas, cuádriceps con objetivo y ninguna:
      // los dos casos que `resumen_semanal` tiene que saber contar.
      objetivosSemanales: { pecho: 12, espalda: 14, cuadriceps: 10 },
      incrementoBarra: 2.5,
      incrementoPolea: 2.5,
      incrementoMaquina: 2.5,
      incrementoTiempo: 5,
      mancuernasDisponibles: [2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22.5, 25, 27.5, 30],
      rirPorDefectoMin: 1,
      rirPorDefectoMax: 2,
      descansoPorDefectoSegundos: 90,
      pesoCorporal: 78.5,
      objetivoPesoKg: 75,
      sesionesMinimasSemana: 2,
    },
    // Las fechas son múltiplos de 7 días a propósito: así caen siempre en la
    // misma posición de la semana y el fixture no cambia de significado según
    // el día en que se corran los tests. Con 19 días atrás, el pesaje caía en
    // una semana u otra según fuera lunes o jueves.
    //
    // Dos el mismo día (que es el caso de pesarse, ver un número raro y
    // repetir) y luego un hueco de dos semanas enteras sin ninguno.
    pesajes: [
      { id: 'p1', fecha: diasAtras(21), kg: 80 },
      { id: 'p2', fecha: diasAtras(21), kg: 80.4 },
      { id: 'p3', fecha: diasAtras(0), kg: 78.5 },
    ],
  }
}

const carpetaTemporal = mkdtempSync(join(tmpdir(), 'entrenos-prueba-'))
const DATOS = join(carpetaTemporal, 'entrenos.json')
writeFileSync(DATOS, JSON.stringify(generarFixture(), null, 2), 'utf8')

const fallos = []
let comprobaciones = 0

function comprobar(condicion, descripcion) {
  comprobaciones++
  if (!condicion) fallos.push(descripcion)
}

function hablarConElServidor(mensajes, entornoExtra = {}) {
  return new Promise((resolve, reject) => {
    const proceso = spawn('node', [SERVIDOR], {
      env: { ...process.env, ENTRENOS_JSON: DATOS, ...entornoExtra },
      stdio: ['pipe', 'pipe', 'pipe'],
    })
    let salida = ''
    let errores = ''
    proceso.stdout.on('data', (d) => (salida += d))
    proceso.stderr.on('data', (d) => (errores += d))
    proceso.on('error', reject)
    proceso.on('close', () => {
      const respuestas = salida
        .trim()
        .split('\n')
        .filter(Boolean)
        .map((l) => JSON.parse(l))
      resolve({ respuestas, errores })
    })
    proceso.stdin.write(mensajes.map((m) => JSON.stringify(m) + '\n').join(''))
    proceso.stdin.end()
  })
}

function llamar(id, nombre, argumentos = {}) {
  return { jsonrpc: '2.0', id, method: 'tools/call', params: { name: nombre, arguments: argumentos } }
}

function contenido(respuesta) {
  return JSON.parse(respuesta.result.content[0].text)
}

// ─── Pruebas ─────────────────────────────────────────────────────────────────

const { respuestas, errores } = await hablarConElServidor([
  { jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2025-06-18', capabilities: {} } },
  { jsonrpc: '2.0', method: 'notifications/initialized' },
  { jsonrpc: '2.0', id: 2, method: 'tools/list' },
  { jsonrpc: '2.0', id: 3, method: 'ping' },
  llamar(4, 'resumen_general'),
  llamar(5, 'resumen_semanal', { semanas: 4 }),
  llamar(6, 'historial_ejercicio', { nombre: 'press banca' }),
  llamar(7, 'records'),
  llamar(8, 'ultimos_entrenos', { limite: 2 }),
  llamar(9, 'rutinas'),
  llamar(10, 'carreras', { semanas: 4 }),
  llamar(11, 'no_existe'),
  llamar(12, 'historial_ejercicio', { nombre: 'ejercicio inventado' }),
  { jsonrpc: '2.0', id: 13, method: 'metodo/inventado' },
  llamar(14, 'ejercicios_disponibles'),
  llamar(15, 'ejercicios_disponibles', { material: 'mancuerna' }),
  llamar(16, 'ejercicios_disponibles', { grupo: 'inventado' }),
  llamar(17, 'ajustes'),
  llamar(26, 'peso_corporal'),
  llamar(25, 'plan'),
  llamar(18, 'propuestas_pendientes'),
  // Una rutina válida, con los nombres tal y como están en la biblioteca.
  llamar(19, 'proponer_rutina', {
    carpeta: 'Propuesto por Claude',
    rutinas: [
      {
        nombre: 'Martes – Tirón',
        ejercicios: [
          { nombre: 'Curl martillo', series: 3, reps: '10-12', rir: '2', descanso: 90 },
        ],
      },
    ],
  }),
  // Un ejercicio que no existe: tiene que negarse y NO escribir nada.
  llamar(20, 'proponer_rutina', {
    rutinas: [
      { nombre: 'Inventada', ejercicios: [{ nombre: 'Press de kriptonita', series: 3 }] },
    ],
  }),
  // Series fuera de rango, con un ejercicio que sí existe.
  llamar(21, 'proponer_rutina', {
    rutinas: [
      { nombre: 'Exagerada', ejercicios: [{ nombre: 'Curl martillo', series: 99 }] },
    ],
  }),
  // El nombre sin acentos ni mayúsculas tiene que encontrarse igual.
  llamar(22, 'proponer_rutina', {
    rutinas: [
      { nombre: 'Con el nombre flojo', ejercicios: [{ nombre: '  curl MARTILLO ', series: 3 }] },
    ],
  }),
  llamar(23, 'propuestas_pendientes'),
  // Un ejercicio que no existe PERO con grupo declarado sí se puede proponer:
  // así se crea bien y cuenta para las series semanales.
  llamar(24, 'proponer_rutina', {
    rutinas: [
      {
        nombre: 'Con uno nuevo',
        ejercicios: [
          {
            nombre: 'Búlgaras',
            series: 4,
            reps: '6-8',
            grupo: 'cuadriceps',
            gruposSecundarios: ['gluteo'],
            material: 'mancuerna',
          },
        ],
      },
    ],
  }),
])

const por = Object.fromEntries(respuestas.map((r) => [r.id, r]))

// Una notificación no se responde: 14 mensajes, 13 respuestas.
comprobar(respuestas.length === 26, `se esperaban 26 respuestas, llegaron ${respuestas.length}`)
comprobar(
  respuestas.every((r) => r.jsonrpc === '2.0'),
  'alguna respuesta no lleva jsonrpc 2.0'
)

// initialize devuelve la versión que pidió el cliente.
comprobar(por[1].result.protocolVersion === '2025-06-18', 'initialize no devuelve la versión pedida')
comprobar(por[1].result.serverInfo.name === 'entrenos', 'serverInfo.name inesperado')
comprobar(por[1].result.capabilities.tools !== undefined, 'no declara capability de tools')

// tools/list: todas con descripción y esquema de objeto.
const herramientas = por[2].result.tools
comprobar(herramientas.length === 13, `se esperaban 13 herramientas, hay ${herramientas.length}`)
for (const t of herramientas) {
  comprobar(typeof t.description === 'string' && t.description.length > 20, `${t.name}: descripción pobre`)
  comprobar(t.inputSchema?.type === 'object', `${t.name}: inputSchema no es object`)
}

comprobar(JSON.stringify(por[3].result) === '{}', 'ping no responde vacío')

// resumen_general sobre los datos de ejemplo: 3 entrenos, 3 carreras.
const general = contenido(por[4])
comprobar(general.entrenos === 3, `resumen_general.entrenos = ${general.entrenos}, esperado 3`)
comprobar(general.carreras === 3, `resumen_general.carreras = ${general.carreras}, esperado 3`)
comprobar(general.ejerciciosDistintos === 3, `ejerciciosDistintos = ${general.ejerciciosDistintos}`)
// Series efectivas: por entreno, 4 de press + 4 de laterales + 2 de la prensa
// sin clasificar = 10; el calentamiento no cuenta. Tres entrenos → 30.
comprobar(general.seriesTotales === 30, `seriesTotales = ${general.seriesTotales}, esperado 30`)
// El aviso de datos incompletos: 3 entrenos x 2 series de la prensa sin grupo.
comprobar(
  general.seriesSinClasificar === 6,
  `seriesSinClasificar = ${general.seriesSinClasificar}, esperado 6`
)
comprobar(
  JSON.stringify(general.ejerciciosSinClasificar) === JSON.stringify(['Prensa inclinada 45']),
  `ejerciciosSinClasificar = ${JSON.stringify(general.ejerciciosSinClasificar)}`
)

// resumen_semanal: 4 semanas, y los secundarios cuentan 0,5.
const semanal = contenido(por[5])
comprobar(Array.isArray(semanal) && semanal.length === 4, `semanal tiene ${semanal.length} semanas`)
const conDatos = semanal.filter((s) => s.entrenos > 0)
comprobar(conDatos.length === 3, `semanas con entrenos = ${conDatos.length}, esperado 3`)
const grupos = conDatos[0].seriesPorGrupo
comprobar(grupos.pecho.series === 4, `pecho = ${grupos.pecho.series}, esperado 4`)
comprobar(grupos.triceps.series === 2, `triceps = ${grupos.triceps.series}, esperado 2 (4 series × 0,5)`)
comprobar(grupos.hombroLateral.series === 4, `hombroLateral = ${grupos.hombroLateral.series}, esperado 4`)

// El objetivo se cruza desde los ajustes: 4 de 12 no está cumplido.
comprobar(grupos.pecho.objetivo === 12, `objetivo de pecho = ${grupos.pecho.objetivo}, esperado 12`)
comprobar(grupos.pecho.cumplido === false, 'pecho sale como cumplido con 4 de 12')
// Un grupo con objetivo y sin ninguna serie tiene que aparecer igualmente:
// es justo la semana que te saltaste ese grupo.
comprobar(
  grupos.cuadriceps && grupos.cuadriceps.series === 0 && grupos.cuadriceps.cumplido === false,
  'un grupo con objetivo y cero series no aparece'
)
// Y uno sin objetivo configurado no se inventa ninguno.
comprobar(
  grupos.hombroLateral.objetivo === undefined,
  'se inventa un objetivo para un grupo que no lo tiene'
)
// Las 2 series de la prensa sin clasificar no crean grupo ni se cuelan en uno.
comprobar(
  grupos.sinClasificar === undefined,
  `sinClasificar aparece en el reparto por grupo con ${grupos.sinClasificar}`
)
const sumaGrupos = Object.values(grupos).reduce((a, g) => a + g.series, 0)
comprobar(
  sumaGrupos === 4 + 2 + 2 + 4,
  `el reparto por grupo suma ${sumaGrupos}, esperado 12`
)
// Y la diferencia con el total se declara, en vez de quedar sin explicar: 10
// series en la semana, de las que 2 son de la prensa sin clasificar.
comprobar(
  conDatos[0].seriesSinClasificar === 2,
  `seriesSinClasificar = ${conDatos[0].seriesSinClasificar}, esperado 2`
)
comprobar(
  conDatos[0].series === 10,
  `series de la semana = ${conDatos[0].series}, esperado 10`
)

// El calentamiento de 40 kg × 15 no debe aparecer en el historial.
const historial = contenido(por[6])
comprobar(Array.isArray(historial) && historial.length === 1, 'historial_ejercicio no encuentra uno solo')
const sesiones = historial[0].sesiones
comprobar(sesiones.length === 3, `sesiones = ${sesiones.length}, esperado 3`)
comprobar(
  sesiones.every((s) => s.series.length === 4),
  'alguna sesión incluye el calentamiento'
)
comprobar(
  sesiones.every((s) => !s.series.some((t) => t.startsWith('40 kg'))),
  'el calentamiento de 40 kg aparece en las series'
)
// Más reciente primero, y en esa sesión el peso fue 62,5.
comprobar(sesiones[0].pesoMaximoKg === 62.5, `pesoMaximoKg más reciente = ${sesiones[0].pesoMaximoKg}`)
comprobar(
  new Date(sesiones[0].fecha) > new Date(sesiones[1].fecha),
  'las sesiones no van de más reciente a más antigua'
)
// Epley: 60 × 10 = 80 es mejor que 62,5 × 8 = 79,17.
const mejor = Math.max(...sesiones.map((s) => s.unRMEstimado))
comprobar(Math.abs(mejor - 80) < 0.05, `mejor 1RM = ${mejor}, esperado 80`)

// records
const records = contenido(por[7])
const press = records.find((r) => r.ejercicio === 'Press banca con barra')
comprobar(press !== undefined, 'records no incluye el press banca')
comprobar(press.pesoMaximoKg === 62.5, `record de peso = ${press.pesoMaximoKg}, esperado 62,5`)
comprobar(Math.abs(press.mejorUnRM - 80) < 0.05, `record de 1RM = ${press.mejorUnRM}, esperado 80`)

// ultimos_entrenos trae notas y molestias.
const ultimos = contenido(por[8])
comprobar(ultimos.length === 2, `ultimos_entrenos devolvió ${ultimos.length}, esperado 2`)
comprobar(ultimos[0].molestiaHombro === 3, `molestiaHombro = ${ultimos[0].molestiaHombro}, esperado 3`)
comprobar(ultimos[0].duracionMinutos === 72, `duracionMinutos = ${ultimos[0].duracionMinutos}`)

// rutinas trae los objetivos.
const rutinas = contenido(por[9])
comprobar(rutinas[0].carpeta === 'Rutina 5 días', 'la carpeta de la rutina no coincide')
comprobar(rutinas[0].rutinas[0].ejercicios[0].reps === '8-10', 'el rango objetivo no coincide')

// carreras, con ritmo formateado.
const carreras = contenido(por[10])
comprobar(carreras.carreras.length === 3, `carreras = ${carreras.carreras.length}, esperado 3`)
comprobar(/^\d+:\d{2} \/km$/.test(carreras.carreras[0].ritmo), `ritmo mal formateado: ${carreras.carreras[0].ritmo}`)

// Errores: herramienta desconocida y método desconocido.
comprobar(por[11].error?.code === -32602, 'una herramienta desconocida no da -32602')
comprobar(por[13].error?.code === -32601, 'un método desconocido no da -32601')

// Un ejercicio que no existe no es un error de protocolo: se responde con
// contenido útil para que Claude pueda decir qué sí hay.
comprobar(por[12].result !== undefined, 'un ejercicio inexistente rompe el protocolo')
const vacio = contenido(por[12])
comprobar(vacio.error !== undefined, 'no explica que no encontró el ejercicio')
comprobar(Array.isArray(vacio.ejerciciosConHistorial), 'no sugiere qué ejercicios sí existen')

// Sin archivo: error manejado, no caída.
const sinArchivo = await hablarConElServidor(
  [
    { jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2024-11-05', capabilities: {} } },
    llamar(2, 'resumen_general'),
  ],
  { ENTRENOS_JSON: '/ruta/que/no/existe.json' }
)
const respSinArchivo = sinArchivo.respuestas.find((r) => r.id === 2)
comprobar(respSinArchivo?.result?.isError === true, 'sin archivo no marca isError')
comprobar(
  respSinArchivo?.result?.content?.[0]?.text?.includes('No encuentro'),
  'el error de archivo ausente no se explica'
)

comprobar(errores.trim() === '', `el servidor escribió en stderr: ${errores.trim().slice(0, 120)}`)

// El ejemplo estático al que apunta el README tiene que seguir siendo un JSON
// con la forma que emite la app: se usa en la documentación, así que si deja de
// parsearse la primera prueba que haga el usuario fallará.
const ejemplo = JSON.parse(readFileSync(EJEMPLO, 'utf8'))
comprobar(ejemplo.version === 1, 'el ejemplo del README no declara version 1')
// El ejemplo es con lo que el usuario prueba el MCP antes de tener datos
// propios: si no lleva ajustes, `ajustes` y los objetivos de `resumen_semanal`
// le salen vacíos en la primera prueba y parece que no funcionan.
comprobar(
  ejemplo.ajustes && typeof ejemplo.ajustes.objetivosSemanales === 'object',
  'el ejemplo del README no lleva ajustes'
)
comprobar(
  Array.isArray(ejemplo.plan) && ejemplo.plan.some((d) => d.tipo === 'competicion'),
  'el ejemplo del README no lleva un plan con su competición'
)
comprobar(
  Array.isArray(ejemplo.ejercicios) && ejemplo.ejercicios.length >= 2,
  'el ejemplo no tiene catálogo suficiente para probar ejercicios_disponibles'
)
comprobar(Array.isArray(ejemplo.entrenos) && ejemplo.entrenos.length > 0, 'el ejemplo no tiene entrenos')
for (const entreno of ejemplo.entrenos) {
  for (const ejercicio of entreno.ejercicios) {
    for (const s of ejercicio.series) {
      comprobar(
        typeof s.peso === 'number' && typeof s.repeticiones === 'number' && typeof s.orden === 'number',
        `el ejemplo tiene una serie con campos de tipo incorrecto: ${JSON.stringify(s)}`
      )
    }
    // El calentamiento del ejemplo es el de 40 kg: si se descoloca, la
    // comprobación de que no contamina el historial se vuelve vacua.
    const calentamientos = ejercicio.series.filter((s) => s.calentamiento)
    for (const c of calentamientos) {
      comprobar(c.peso === 40 && c.repeticiones === 15, `calentamiento del ejemplo mal formado: ${JSON.stringify(c)}`)
    }
  }
}

// ─── Las herramientas nuevas: catálogo y ajustes ─────────────────────────────

// El catálogo lista TODOS los ejercicios, también los que nunca se han hecho.
// Eso es lo que lo distingue de `historial_ejercicio`, y lo que permite
// proponer una rutina sin inventarse ejercicios que no existen en la app.
const catalogo = contenido(por[14])
comprobar(catalogo.total === 3, `catálogo con ${catalogo.total} ejercicios, esperado 3`)
const curl = catalogo.ejercicios.find((e) => e.nombre === 'Curl martillo')
comprobar(curl !== undefined, 'el catálogo no incluye un ejercicio sin historial')
comprobar(curl && curl.ultimaVez === null, 'un ejercicio nunca hecho tiene fecha de última vez')
const pressDelCatalogo = catalogo.ejercicios.find((e) => e.nombre === 'Press banca con barra')
comprobar(
  pressDelCatalogo && pressDelCatalogo.ultimaVez !== null,
  'un ejercicio con historial no trae su última vez'
)
comprobar(
  catalogo.ejercicios.every((e, i, a) => i === 0 || a[i - 1].nombre.localeCompare(e.nombre, 'es') <= 0),
  'el catálogo no viene ordenado por nombre'
)

const mancuernas = contenido(por[15])
comprobar(mancuernas.total === 2, `filtro por material devuelve ${mancuernas.total}, esperado 2`)
comprobar(
  mancuernas.ejercicios.every((e) => e.material === 'mancuerna'),
  'el filtro por material deja pasar otro material'
)

// Con un filtro sin resultados hay que decirlo, porque el error caro es
// inventarse un ejercicio para rellenar el hueco.
const sinResultados = contenido(por[16])
comprobar(sinResultados.total === 0, `filtro inventado devuelve ${sinResultados.total}, esperado 0`)
comprobar(
  typeof sinResultados.nota === 'string' && sinResultados.nota.length > 0,
  'un filtro sin resultados no avisa'
)

const ajustesLeidos = contenido(por[17])
comprobar(ajustesLeidos.disponible === true, 'los ajustes del fixture no se leen')
comprobar(
  ajustesLeidos.objetivosSemanales.pecho === 12,
  `objetivo de pecho = ${ajustesLeidos.objetivosSemanales.pecho}`
)
comprobar(
  ajustesLeidos.incrementos.barraKg === 2.5,
  `incremento de barra = ${ajustesLeidos.incrementos.barraKg}`
)
comprobar(ajustesLeidos.pesoCorporalKg === 78.5, `peso corporal = ${ajustesLeidos.pesoCorporalKg}`)
// Es el dato por el que existe la herramienta: entre 20 y 22,5 no hay nada.
comprobar(
  ajustesLeidos.mancuernasDisponiblesKg.includes(22.5) &&
    !ajustesLeidos.mancuernasDisponiblesKg.includes(21),
  'las mancuernas disponibles no son las del ejemplo'
)

// ─── Escribir rutinas ────────────────────────────────────────────────────────

// Antes de proponer nada no hay propuestas: la carpeta ni siquiera existe, y
// eso no puede ser un error.
const antes = contenido(por[18])
comprobar(antes.pendientes === 0, `pendientes antes = ${antes.pendientes}, esperado 0`)

const escrita = contenido(por[19])
comprobar(escrita.escrita === true, 'una rutina válida no se escribe')
comprobar(escrita.rutinas === 1 && escrita.ejercicios === 1, 'el recuento de lo escrito no cuadra')
comprobar(
  typeof escrita.archivo === 'string' && escrita.archivo.endsWith('.json'),
  `el archivo escrito no parece un json: ${escrita.archivo}`
)
// Lo que de verdad importa: que el archivo exista y se pueda releer.
const documentoEscrito = JSON.parse(readFileSync(escrita.archivo, 'utf8'))
comprobar(documentoEscrito.version === 1, 'la propuesta no declara version 1')
comprobar(documentoEscrito.carpeta === 'Propuesto por Claude', 'la carpeta no se guarda')
comprobar(
  documentoEscrito.rutinas[0].ejercicios[0].nombre === 'Curl martillo',
  'el ejercicio no se guarda con su nombre'
)

// Un ejercicio inventado se rechaza, y el mensaje tiene que decir dónde mirar:
// el error caro es que Claude se invente un nombre para rellenar.
comprobar(por[20].result?.isError === true, 'un ejercicio inexistente no da error')
const textoError = por[20].result?.content?.[0]?.text || ''
comprobar(textoError.includes('Press de kriptonita'), 'el error no nombra el ejercicio que falla')
comprobar(
  textoError.includes('ejercicios_disponibles'),
  'el error no remite al catálogo'
)

comprobar(por[21].result?.isError === true, '99 series no da error')
comprobar(
  (por[21].result?.content?.[0]?.text || '').includes('1 a 20'),
  'el error de series no dice el rango permitido'
)

// Acentos, mayúsculas y espacios de sobra: igual que el importador de la app.
comprobar(por[22].result?.isError !== true, 'un nombre con otra grafía se rechaza')
const flojo = contenido(por[22])
const docFlojo = JSON.parse(readFileSync(flojo.archivo, 'utf8'))
comprobar(
  docFlojo.rutinas[0].ejercicios[0].nombre === 'Curl martillo',
  `el nombre no se normaliza a la grafía de la app: ${docFlojo.rutinas[0].ejercicios[0].nombre}`
)

// Las dos que se escribieron aparecen como pendientes; las rechazadas no.
const despues = contenido(por[23])
comprobar(despues.pendientes === 2, `pendientes después = ${despues.pendientes}, esperado 2`)
comprobar(
  despues.propuestas.every((p) => Array.isArray(p.rutinas) && p.rutinas.length === 1),
  'una propuesta pendiente no resume sus rutinas'
)

// Un ejercicio nuevo con grupo declarado pasa, y el grupo llega al archivo.
comprobar(por[24].result?.isError !== true, 'un ejercicio nuevo con grupo se rechaza')
const conNuevo = contenido(por[24])
const docNuevo = JSON.parse(readFileSync(conNuevo.archivo, 'utf8'))
comprobar(
  docNuevo.rutinas[0].ejercicios[0].grupo === 'cuadriceps',
  'el grupo del ejercicio nuevo no llega al archivo'
)
// Y sin grupo sigue rechazándose, que es el caso que protege el recuento.
comprobar(
  (por[20].result?.content?.[0]?.text || '').includes('grupo'),
  'el error de ejercicio inexistente no sugiere declarar el grupo'
)

// ─── El plan ─────────────────────────────────────────────────────────────────

const plan = contenido(por[25])
comprobar(plan.disponible === true, 'el plan del fixture no se lee')
comprobar(
  plan.objetivo?.titulo === 'Media maratón de prueba',
  `objetivo del plan inesperado: ${plan.objetivo?.titulo}`
)
comprobar(plan.objetivo?.diasQueFaltan > 0, 'la competición del fixture no sale en el futuro')
// Descansar no se cumple, así que no entra en el denominador: con él dentro el
// cumplimiento salía bajo sin que nadie se hubiera saltado nada.
comprobar(
  plan.cumplimiento.diasExigiblesPasados === 3,
  `días exigibles pasados = ${plan.cumplimiento.diasExigiblesPasados}, esperado 3`
)
comprobar(
  plan.cumplimiento.hechos === 2,
  `días hechos = ${plan.cumplimiento.hechos}, esperado 2`
)
comprobar(
  plan.cumplimiento.saltados.length === 1 && plan.cumplimiento.saltados[0].titulo === 'Tirada larga',
  'el día saltado del fixture no se señala'
)
// Previsto y corrido van separados: la diferencia es justo lo que se lee.
comprobar(
  plan.kilometros.previstosEnTodoElPlan === 46.1,
  `km previstos = ${plan.kilometros.previstosEnTodoElPlan}, esperado 46,1`
)
comprobar(
  plan.kilometros.previstosHastaHoy === 11,
  `km previstos hasta hoy = ${plan.kilometros.previstosHastaHoy}, esperado 11`
)
comprobar(
  plan.kilometros.corridos === 4.2,
  `km corridos = ${plan.kilometros.corridos}, esperado 4,2`
)
comprobar(plan.proximos.length === 3, `próximos = ${plan.proximos.length}, esperado 3`)
comprobar(
  plan.proximos[0].rutina === 'Martes – Tirón',
  'el día del plan no dice con qué rutina se entrena'
)

// ─── Peso corporal ──────────────────────────────────────────────────────────

const peso = contenido(por[26])
comprobar(peso.pesajes === 3, `pesajes = ${peso.pesajes}, esperado 3`)
comprobar(peso.objetivoKg === 75, `objetivo = ${peso.objetivoKg}, esperado 75`)
comprobar(
  peso.mediaSemanaActualKg === 78.5,
  `media de la semana = ${peso.mediaSemanaActualKg}, esperado 78,5`
)
// Los dos del mismo día se promedian: (80 + 80,4)/2 = 80,2, no dos filas.
comprobar(
  peso.semanas[0].mediaKg === 80.2 && peso.semanas[0].pesajes === 2,
  `media de la primera semana = ${peso.semanas[0]?.mediaKg} con ${peso.semanas[0]?.pesajes} pesajes`
)
// Tres semanas de distancia entre los dos grupos: la bajada de 1,7 kg se
// reparte entre las semanas que de verdad pasaron, no se atribuye a una sola.
comprobar(
  peso.cambioPorSemanaKg === -0.57,
  `cambio por semana = ${peso.cambioPorSemanaKg}, esperado -0,57`
)
comprobar(peso.faltanKg === 3.5, `faltan = ${peso.faltanKg}, esperado 3,5`)
comprobar(
  peso.semanasAlObjetivo !== null && peso.semanasAlObjetivo > 0,
  'bajando hacia el objetivo y no estima semanas'
)
// Las dos semanas de en medio no aparecen: darlas por cero sería inventarse
// una bajada de ochenta kilos.
comprobar(peso.semanas.length === 2, `semanas con media = ${peso.semanas.length}, esperado 2`)
comprobar(
  peso.semanas.every((s) => s.mediaKg > 0),
  'una semana sin pesajes se ha colado con media cero'
)
comprobar(
  peso.semanas[0].semana < peso.semanas[1].semana,
  'las semanas no van de la más antigua a la más reciente'
)

// Los ajustes también tienen que llevar el objetivo y el suelo de sesiones:
// sin ellos, un consejo sobre el peso o sobre la semana sería una suposición.
comprobar(ajustesLeidos.objetivoPesoKg === 75, `objetivo en ajustes = ${ajustesLeidos.objetivoPesoKg}`)
comprobar(
  ajustesLeidos.sesionesMinimasSemana === 2,
  `suelo de sesiones = ${ajustesLeidos.sesionesMinimasSemana}`
)

// El caso de «ningún pesaje» se cubre en los tests del núcleo
// (ServicioPesoTests), que no necesitan levantar el servidor.

// ─── Resultado ──────────────────────────────────────────────────────────────

if (fallos.length > 0) {
  console.error(`FALLO: ${fallos.length} de ${comprobaciones} comprobaciones\n`)
  for (const f of fallos) console.error(`  - ${f}`)
  process.exit(1)
}
console.log(`OK: ${comprobaciones} comprobaciones del servidor MCP`)
