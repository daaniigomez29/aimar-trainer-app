import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aimar_trainer_app/core/presentacion/pantallas/pantalla_cargando.dart';
import 'package:aimar_trainer_app/features/autenticacion/application/controlador_sesion.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_ejercicios.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_progreso_ejercicio.dart';

/// El progreso del cliente que tiene la sesion abierta (CU-21).
///
/// Solo resuelve el id a partir de la sesion y delega en [PantallaProgreso], que
/// es la misma que usa el entrenador: asi la pantalla del cliente no puede pedir
/// el progreso de otra persona ni por error.
class PantallaMiProgreso extends ConsumerWidget {
  const PantallaMiProgreso({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idCliente = ref.watch(idUsuarioActualProvider);
    if (idCliente == null) return const PantallaCargando();

    return PantallaProgreso(clienteId: idCliente);
  }
}

/// El detalle de un ejercicio en el progreso del cliente con la sesion
/// abierta. Como [PantallaMiProgreso]: el id sale de la sesion, no de la URL.
class PantallaMiProgresoEjercicio extends ConsumerWidget {
  const PantallaMiProgresoEjercicio({
    required this.ejercicioId,
    this.periodo,
    this.rango,
    super.key,
  });

  final String ejercicioId;
  final PeriodoProgreso? periodo;
  final RangoFechas? rango;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idCliente = ref.watch(idUsuarioActualProvider);
    if (idCliente == null) return const PantallaCargando();

    return PantallaProgresoEjercicio(
      clienteId: idCliente,
      ejercicioId: ejercicioId,
      periodoInicial: periodo,
      rangoInicial: rango,
    );
  }
}
