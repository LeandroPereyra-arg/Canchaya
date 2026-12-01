// Configuración de Vue Router y guardia de navegación por rol (RF03).
// El rol sale del perfil de la persona con sesión en Supabase Auth. La guardia
// solo ordena la navegación: aunque alguien la saltee, Row Level Security
// impide leer o modificar datos de otro rol en la base.
import { createRouter, createWebHistory } from 'vue-router'
import { rutas } from './rutas'
import { usuarioActual, inicioSegunRol, sesionLista } from '@/composables/useSesion'

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes: rutas,
  scrollBehavior (to, from, guardado) {
    if (guardado) return guardado
    if (to.hash) return { el: to.hash, behavior: 'smooth' }
    return { top: 0 }
  }
})

router.beforeEach(async (to) => {
  // La primera vez espera a recuperar la sesión guardada (por ejemplo, al recargar la página)
  await sesionLista()
  const usuario = usuarioActual()
  const rol = usuario?.rol || 'visitante'

  // Ingresar y Crear cuenta no tienen sentido con la sesión iniciada
  if (to.meta.soloVisitantes && usuario) return inicioSegunRol(rol)

  if (to.meta.roles) {
    // Sin sesión: a Iniciar sesión, recordando a dónde quería ir
    if (!usuario) return { name: 'ingresar', query: { redirect: to.fullPath } }
    // Con sesión pero sin permiso: Acceso denegado
    if (!to.meta.roles.includes(rol)) return { name: 'acceso-denegado', query: { desde: to.fullPath } }
  }
  return true
})

router.afterEach((to) => {
  document.title = to.meta.titulo ? `${to.meta.titulo} · CanchaYa` : 'CanchaYa'
})

export default router
