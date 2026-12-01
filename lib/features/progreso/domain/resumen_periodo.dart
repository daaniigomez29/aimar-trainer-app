import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_ejercicios.dart';

/// Las tres cifras de arriba de Progreso: cuanto se ha entrenado en el
/// periodo, cuantos ejercicios van a mejor y cuantas semanas seguidas lleva.
///
/// Sale de lo mismo que la lista de ejercicios (las series del periodo), sin
/// otra consulta.
class ResumenPeriodo {
  const ResumenPeriodo({
    required this.sesiones,
    required this.ejerciciosHechos,
    required this.ejerciciosQueMejoran,
    required this.racha,
    required this.rachaSigueAntes,
  });

  /// Sesiones con algo registrado en el periodo.
  final int sesiones;

  /// Ejercicios con algun registro en el periodo.
  final int ejerciciosHechos;

  /// De esos, los que han subido de la primera sesion a la ultima. Uno hecho
  /// una sola vez no tiene con que compararse y no cuenta.
  final int ejerciciosQueMejoran;

  /// Semanas (de lunes a domingo) seguidas con al menos una sesion, contando
  /// hacia atras desde la semana en curso. La semana en curso sin nada todavia
  /// **no** la rompe: el lunes por la mañana no se ha perdido nada aun.
  final int racha;

  /// La racha llega al principio del periodo, asi que puede ser mas larga de
  /// lo que se ve: se enseña como "8+".
  final bool rachaSigueAntes;
}

ResumenPeriodo resumirPeriodo({
  required List<RegistroProgreso> filas,
  required List<ResumenEjercicio> resumenes,
  required RangoFechas rango,
}) {
  final hechos = resumenes.where((r) => r.hechoEnElPeriodo).toList();
  final semanas = {for (final fila in filas) lunesDe(fila.fecha)};

  // "Hoy" es el final del rango: con un rango elegido a mano, la racha es la
  // que llevaba al terminarlo.
  var semana = lunesDe(rango.hasta);
  if (!semanas.contains(semana)) semana = _restarSemana(semana);
  var racha = 0;
  while (semanas.contains(semana)) {
    racha++;
    semana = _restarSemana(semana);
  }

  return ResumenPeriodo(
    sesiones: {for (final fila in filas) fila.sesionId}.length,
    ejerciciosHechos: hechos.length,
    ejerciciosQueMejoran: hechos.where((r) => (r.cambioPct ?? 0) > 0).length,
    racha: racha,
    // La semana que la corta empieza antes del periodo: de ella no hay datos.
    rachaSigueAntes: racha > 0 && semana.isBefore(_soloDia(rango.desde)),
  );
}

/// El lunes de la semana de [fecha], sin hora.
DateTime lunesDe(DateTime fecha) =>
    DateTime(fecha.year, fecha.month, fecha.day - (fecha.weekday - 1));

// Por dias de calendario y no con `Duration`: un cambio de hora daria un lunes
// a las 23:00 del domingo.
DateTime _restarSemana(DateTime lunes) =>
    DateTime(lunes.year, lunes.month, lunes.day - 7);

DateTime _soloDia(DateTime fecha) =>
    DateTime(fecha.year, fecha.month, fecha.day);
