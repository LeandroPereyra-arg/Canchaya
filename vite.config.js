import { fileURLToPath, URL } from 'node:url'
import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// Configuración de Vite: plugin de Vue y alias "@" para importar desde src/
export default defineConfig({
  // Subcarpeta donde se publica (GitHub Pages: /<repositorio>/). En desarrollo, la raíz.
  base: process.env.BASE_PATH || '/',
  plugins: [vue()],
  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url))
    }
  },
  server: {
    port: 5173
  },
  // Pruebas de reglas de negocio (npm test)
  test: {
    environment: 'node',
    include: ['tests/**/*.test.js']
  }
})
