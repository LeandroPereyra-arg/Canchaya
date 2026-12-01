// Servicio de señas y pagos (RF13, RN06, RN07).
// La base controla que el monto no supere el saldo, que la reserva no esté
// cancelada y quién registra el pago (supabase/02_reglas_de_negocio.sql).
import { sb, ejecutar, ErrorNegocio } from './base'
import { obtenerReserva } from './reservasService'

/**
 * Registra una seña o pago para una reserva.
 * datos: { tipo, monto, metodo, fecha, comprobante? }
 * Devuelve la reserva actualizada con el saldo nuevo.
 */
export async function registrarPago (reservaId, datos) {
  const monto = Number(datos.monto)
  if (!(monto > 0)) throw new ErrorNegocio('Ingresá un monto mayor que cero.', 'monto')
  await ejecutar(sb().from('pagos').insert({
    reserva_id: reservaId,
    tipo: datos.tipo,
    monto,
    metodo: datos.metodo,
    fecha: new Date(datos.fecha || Date.now()).toISOString(),
    comprobante: datos.comprobante?.trim() || null
  }))
  return obtenerReserva(reservaId)
}

/** Un pago con error se anula, no se borra (RN07) */
export async function anularPago (pagoId) {
  const filas = await ejecutar(
    sb().from('pagos').update({ estado: 'anulado' }).eq('id', pagoId).select('reserva_id')
  )
  if (!filas.length) throw new ErrorNegocio('No podés anular este pago.', null, 'SIN_PERMISO')
  return obtenerReserva(filas[0].reserva_id)
}
