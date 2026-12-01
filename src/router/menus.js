// Opciones de menú por rol (Etapa 4, sección 3).
// "rutas" indica con qué nombres de ruta la opción se marca como activa.

export const menuPublico = {
  visitante: [
    { texto: 'Canchas', to: { name: 'catalogo' }, rutas: ['catalogo', 'cancha'] },
    { texto: 'Cómo funciona', to: { name: 'inicio', hash: '#como-funciona' }, rutas: [] }
  ],
  cliente: [
    { texto: 'Canchas', to: { name: 'catalogo' }, rutas: ['catalogo', 'cancha'] },
    { texto: 'Mis reservas', to: { name: 'mis-reservas' }, rutas: ['mis-reservas'] }
  ],
  encargado: [
    { texto: 'Canchas', to: { name: 'catalogo' }, rutas: ['catalogo', 'cancha'] },
    { texto: 'Ir al panel', to: { name: 'agenda' }, rutas: [] }
  ],
  administrador: [
    { texto: 'Canchas', to: { name: 'catalogo' }, rutas: ['catalogo', 'cancha'] },
    { texto: 'Ir al panel', to: { name: 'admin-panel' }, rutas: [] }
  ]
}

const agenda = { texto: 'Agenda', icono: 'calendar', to: { name: 'agenda' }, rutas: ['agenda', 'detalle-reserva'] }
const nueva = { texto: 'Nueva reserva', corto: 'Nueva', icono: 'plus', to: { name: 'nueva-reserva' }, rutas: ['nueva-reserva'] }
const bloqueos = { texto: 'Bloqueos', icono: 'ban', to: { name: 'bloqueos' }, rutas: ['bloqueos'] }
const perfil = { texto: 'Mi perfil', corto: 'Perfil', icono: 'user', to: { name: 'perfil' }, rutas: ['perfil'] }

export const menuPersonal = {
  encargado: [agenda, nueva, bloqueos, perfil],
  administrador: [
    { texto: 'Panel', icono: 'grid', to: { name: 'admin-panel' }, rutas: ['admin-panel'] },
    agenda,
    nueva,
    bloqueos,
    { texto: 'Canchas', icono: 'field', to: { name: 'admin-canchas' }, rutas: ['admin-canchas', 'admin-cancha-nueva', 'admin-cancha-editar'] },
    { texto: 'Complejos', icono: 'building', to: { name: 'admin-complejos' }, rutas: ['admin-complejos'] },
    { texto: 'Usuarios', icono: 'users', to: { name: 'admin-usuarios' }, rutas: ['admin-usuarios'] },
    { texto: 'Reportes', icono: 'chart', to: { name: 'admin-reportes' }, rutas: ['admin-reportes'] },
    perfil
  ]
}

/** Las cuatro opciones de la barra inferior en el celular */
export const menuInferior = {
  encargado: [agenda, nueva, bloqueos, perfil],
  administrador: [menuPersonal.administrador[0], agenda, nueva, bloqueos]
}
