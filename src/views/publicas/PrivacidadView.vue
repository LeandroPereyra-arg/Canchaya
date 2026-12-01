<script setup>
// S20 · Privacidad: cómo se usan los datos personales (RNF03, Ley 25.326).
// Pantalla agregada en la Etapa 8 al revisar los requerimientos no funcionales.
</script>

<template>
  <div class="contenedor pagina texto-legal">
    <header class="cabecera">
      <h1>Cómo usamos tus datos</h1>
      <p>Política de privacidad de CanchaYa, según la Ley 25.326 de Protección de Datos Personales.</p>
    </header>

    <section>
      <h2>Qué datos pedimos</h2>
      <ul>
        <li><strong>Al crear tu cuenta:</strong> nombre y apellido, teléfono y correo electrónico. La contraseña la guarda Supabase Auth cifrada; nadie de CanchaYa ni de los complejos puede verla.</li>
        <li><strong>Al reservar:</strong> la cancha, el día y el horario, el estado de la reserva, las señas y pagos registrados y las observaciones que dejes.</li>
      </ul>
      <p>No pedimos documento, domicilio ni datos de tarjetas: los pagos se hacen en el complejo.</p>
    </section>

    <section>
      <h2>Para qué los usamos</h2>
      <p>Solo para gestionar tus reservas: mostrarte tus turnos, que el complejo sepa quién reservó y pueda avisarte por teléfono si hay un cambio (por ejemplo, una cancha en mantenimiento). No los usamos para publicidad ni los compartimos con otras empresas.</p>
    </section>

    <section>
      <h2>Quién puede verlos</h2>
      <ul>
        <li><strong>Vos:</strong> tus datos, tus reservas y tus pagos.</li>
        <li><strong>El encargado de un complejo:</strong> tu nombre y teléfono, solo en las reservas que hiciste en su complejo.</li>
        <li><strong>El administrador de CanchaYa:</strong> los datos necesarios para dar de alta complejos y cuentas del personal.</li>
        <li><strong>Los demás visitantes:</strong> ven que un turno está «Reservado», pero nunca quién lo reservó.</li>
      </ul>
      <p>Estos permisos no dependen solo de la pantalla: la base de datos los controla en cada consulta (Row Level Security).</p>
    </section>

    <section>
      <h2>Tus derechos</h2>
      <p>Podés pedir en cualquier momento acceder a tus datos, corregirlos o eliminarlos (artículos 14 a 16 de la Ley 25.326):</p>
      <ul>
        <li><strong>Corregir</strong> tu nombre o tu teléfono: desde <RouterLink :to="{ name: 'perfil' }">Mi perfil</RouterLink>.</li>
        <li><strong>Ver</strong> tus reservas y pagos: en <RouterLink :to="{ name: 'mis-reservas' }">Mis reservas</RouterLink>, con el historial completo.</li>
        <li><strong>Pedir una copia o la baja</strong> de tu cuenta: escribinos a <a href="mailto:privacidad@canchaya.com">privacidad@canchaya.com</a> desde el correo de tu cuenta. Respondemos dentro de los 10 días hábiles. Al darte de baja, la cuenta se desactiva y no se puede volver a usar; las reservas ya jugadas se conservan porque forman parte de los registros de pagos del complejo.</li>
      </ul>
      <p class="nota-legal">La Agencia de Acceso a la Información Pública, en su carácter de órgano de control de la Ley 25.326, tiene la atribución de atender las denuncias y reclamos que se interpongan con relación al incumplimiento de las normas sobre protección de datos personales.</p>
    </section>
  </div>
</template>

<style scoped>
.texto-legal { max-width: 760px; }
.cabecera { margin-bottom: 24px; }
.cabecera h1 { margin: 0 0 6px; }
.cabecera p { margin: 0; color: var(--texto-2); }
.texto-legal section { margin-bottom: 26px; }
.texto-legal h2 { font-size: 18px; margin: 0 0 8px; }
.texto-legal p, .texto-legal li { line-height: 1.6; color: var(--texto); }
.texto-legal ul { padding-left: 20px; margin: 0 0 10px; }
.texto-legal li { margin-bottom: 6px; }
.nota-legal { font-size: 13.5px; color: var(--texto-2) !important; border-left: 3px solid var(--borde-fuerte); padding-left: 12px; }
</style>
