// Punto de entrada de la aplicación
import { createApp } from 'vue'

// Tipografía Inter (pesos usados en la identidad visual)
import '@fontsource/inter/400.css'
import '@fontsource/inter/500.css'
import '@fontsource/inter/600.css'
import '@fontsource/inter/700.css'

import './assets/styles/main.css'
import App from './App.vue'
import router from './router'
import { useToast } from './composables/useToast'

const app = createApp(App)

// Red de seguridad: si algún error no fue atendido por la pantalla, se avisa
// al usuario en vez de dejar la aplicación sin respuesta.
const toast = useToast()
function avisarError (error) {
  console.error('[CanchaYa]', error)
  toast.error('Algo salió mal', error?.message || 'Intentá de nuevo en unos segundos.')
}
app.config.errorHandler = (error) => avisarError(error)
window.addEventListener('unhandledrejection', (evento) => avisarError(evento.reason))

app.use(router).mount('#app')
