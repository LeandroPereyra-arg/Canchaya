// Rutas del sistema según el mapa de navegación de la Etapa 4 (pantallas S01 a S19).
//
// meta.layout: 'publico' (encabezado y pie), 'personal' (menú lateral),
//              'auto' (según el rol) o 'reducido' (encabezado simple, para ingresar)
// meta.roles:  roles que pueden entrar; si falta, la pantalla es pública
// meta.soloVisitantes: si el usuario ya inició sesión, lo lleva a su pantalla inicial

const PERSONAL = ['encargado', 'administrador']
const TODOS = ['cliente', 'encargado', 'administrador']

export const rutas = [
  // ----- Públicas -----
  { path: '/', name: 'inicio', component: () => import('@/views/publicas/InicioView.vue'), meta: { titulo: 'Reservá tu cancha', codigo: 'S01' } },
  { path: '/canchas', name: 'catalogo', component: () => import('@/views/publicas/CatalogoView.vue'), meta: { titulo: 'Canchas', codigo: 'S02' } },
  { path: '/canchas/:id', name: 'cancha', component: () => import('@/views/publicas/CanchaView.vue'), props: true, meta: { titulo: 'Cancha y disponibilidad', codigo: 'S03' } },
  { path: '/ingresar', name: 'ingresar', component: () => import('@/views/publicas/IngresarView.vue'), meta: { titulo: 'Iniciar sesión', codigo: 'S04', layout: 'reducido', soloVisitantes: true } },
  { path: '/registro', name: 'registro', component: () => import('@/views/publicas/RegistroView.vue'), meta: { titulo: 'Crear cuenta', codigo: 'S05', layout: 'reducido', soloVisitantes: true } },
  { path: '/recuperar', name: 'recuperar', component: () => import('@/views/publicas/RecuperarView.vue'), meta: { titulo: 'Recuperar contraseña', codigo: 'S06', layout: 'reducido' } },
  { path: '/privacidad', name: 'privacidad', component: () => import('@/views/publicas/PrivacidadView.vue'), meta: { titulo: 'Cómo usamos tus datos', codigo: 'S20' } },
  { path: '/restablecer-clave', name: 'restablecer-clave', component: () => import('@/views/publicas/RestablecerClaveView.vue'), meta: { titulo: 'Nueva contraseña', codigo: 'S06', layout: 'reducido' } },

  // ----- Cliente -----
  { path: '/reservar', name: 'confirmar-reserva', component: () => import('@/views/cliente/ConfirmarReservaView.vue'), meta: { titulo: 'Confirmar reserva', codigo: 'S07', roles: ['cliente'] } },
  { path: '/mis-reservas', name: 'mis-reservas', component: () => import('@/views/cliente/MisReservasView.vue'), meta: { titulo: 'Mis reservas', codigo: 'S08', roles: ['cliente'] } },
  { path: '/perfil', name: 'perfil', component: () => import('@/views/cliente/PerfilView.vue'), meta: { titulo: 'Mi perfil', codigo: 'S09', roles: TODOS, layout: 'auto' } },

  // ----- Encargado y administrador -----
  { path: '/panel', name: 'agenda', component: () => import('@/views/personal/AgendaView.vue'), meta: { titulo: 'Agenda del día', codigo: 'S10', roles: PERSONAL, layout: 'personal' } },
  { path: '/panel/reservas/nueva', name: 'nueva-reserva', component: () => import('@/views/personal/NuevaReservaView.vue'), meta: { titulo: 'Nueva reserva', codigo: 'S12', roles: PERSONAL, layout: 'personal' } },
  { path: '/panel/reservas/:id', name: 'detalle-reserva', component: () => import('@/views/personal/DetalleReservaView.vue'), props: true, meta: { titulo: 'Detalle de reserva', codigo: 'S11', roles: PERSONAL, layout: 'personal' } },
  { path: '/panel/bloqueos', name: 'bloqueos', component: () => import('@/views/personal/BloqueosView.vue'), meta: { titulo: 'Bloqueos', codigo: 'S13', roles: PERSONAL, layout: 'personal' } },

  // ----- Administrador -----
  { path: '/admin', name: 'admin-panel', component: () => import('@/views/admin/PanelAdminView.vue'), meta: { titulo: 'Panel de administración', codigo: 'S14', roles: ['administrador'], layout: 'personal' } },
  { path: '/admin/complejos', name: 'admin-complejos', component: () => import('@/views/admin/ComplejosView.vue'), meta: { titulo: 'Complejos', codigo: 'S15', roles: ['administrador'], layout: 'personal' } },
  { path: '/admin/canchas', name: 'admin-canchas', component: () => import('@/views/admin/CanchasAdminView.vue'), meta: { titulo: 'Canchas y horarios', codigo: 'S16', roles: ['administrador'], layout: 'personal' } },
  { path: '/admin/canchas/nueva', name: 'admin-cancha-nueva', component: () => import('@/views/admin/CanchaFormView.vue'), meta: { titulo: 'Nueva cancha', codigo: 'S16', roles: ['administrador'], layout: 'personal' } },
  { path: '/admin/canchas/:id', name: 'admin-cancha-editar', component: () => import('@/views/admin/CanchaFormView.vue'), props: true, meta: { titulo: 'Editar cancha', codigo: 'S16', roles: ['administrador'], layout: 'personal' } },
  { path: '/admin/usuarios', name: 'admin-usuarios', component: () => import('@/views/admin/UsuariosView.vue'), meta: { titulo: 'Usuarios', codigo: 'S17', roles: ['administrador'], layout: 'personal' } },
  { path: '/admin/reportes', name: 'admin-reportes', component: () => import('@/views/admin/ReportesView.vue'), meta: { titulo: 'Reportes', codigo: 'S18', roles: ['administrador'], layout: 'personal' } },

  // ----- Errores -----
  { path: '/403', name: 'acceso-denegado', component: () => import('@/views/errores/AccesoDenegadoView.vue'), meta: { titulo: 'Acceso denegado', codigo: 'S19' } },
  { path: '/:pathMatch(.*)*', name: 'no-encontrada', component: () => import('@/views/errores/NoEncontradaView.vue'), meta: { titulo: 'Página no encontrada', codigo: 'S19' } }
]
