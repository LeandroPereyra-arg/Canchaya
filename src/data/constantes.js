// Valores fijos del sistema. En Supabase serán tipos enum de PostgreSQL;
// acá se guardan los mismos códigos y se agrega la etiqueta que ve el usuario.

export const ROLES = {
  cliente: 'Cliente',
  encargado: 'Encargado',
  administrador: 'Administrador'
}

export const ESTADOS_RESERVA = {
  pendiente: { etiqueta: 'Pendiente', icono: 'hourglass', clase: 'pend' },
  confirmada: { etiqueta: 'Confirmada', icono: 'check-circle', clase: 'conf' },
  cancelada: { etiqueta: 'Cancelada', icono: 'x-circle', clase: 'canc' },
  completada: { etiqueta: 'Completada', icono: 'check', clase: 'comp' },
  ausente: { etiqueta: 'Ausente', icono: 'alert-circle', clase: 'aus' }
}

/** Reservas que ocupan el horario (RN01) */
export const ESTADOS_ACTIVOS = ['pendiente', 'confirmada']

export const MOTIVOS_BLOQUEO = {
  mantenimiento: 'Mantenimiento',
  torneo: 'Torneo',
  otro: 'Otro'
}

export const TIPOS_PAGO = { sena: 'Seña', pago: 'Pago' }
export const METODOS_PAGO = { efectivo: 'Efectivo', transferencia: 'Transferencia' }

export const DEPORTES = ['Fútbol 5', 'Fútbol 7', 'Fútbol 8', 'Pádel', 'Tenis']
export const TIPOS_PISO = ['Sintético', 'Cemento', 'Polvo de ladrillo', 'Parquet']

/** Reglas de negocio con valores numéricos (Etapa 3) */
export const REGLAS = {
  horasMinimasCancelacion: 12, // RN04
  minutosBloque: 30, // RN02
  minutosMinimosReserva: 60 // RN02
}
