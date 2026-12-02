import 'package:flutter_test/flutter_test.dart';

import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_ejercicios.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_periodo.dart';

import 'progreso_de_prueba.dart';

/// POR QUE ESTE TEST: el resumen de arriba de Progreso (sesiones, mejoras y
/// racha) es lo primero que ve el cliente, y una racha mal contada desanima o
/// engaña (Daniel, 2026-12-01).
///
/// Las filas de prueba caen en tres semanas seguidas: la del 26/10 (domingo
/// 01/11), la del 02/11 (05/11) y la del 09/11 (10, 12 y 15/11).
void main() {
  final resumenes = resumirEjercicios(
    ejercicios: ejerciciosDePrueba,
    filas: filasDePrueba,
  );
  ResumenPeriodo resumen({required DateTime desde, required DateTime hasta}) =>
      resumirPeriodo(
        filas: filasDePrueba,
        resumenes: resumenes,
        rango: RangoFechas(desde: desde, hasta: hasta),
      );

  test('sesiones y ejercicios que mejoran', () {
    final r = resumen(desde: DateTime(2026, 9), hasta: DateTime(2026, 11, 20));
    expect(r.sesiones, 5);
    // Press y cinta suben; la sentadilla, con una sola sesion, no cuenta; el
    // remo no se hizo en el periodo.
    expect(r.ejerciciosHechos, 3);
    expect(r.ejerciciosQueMejoran, 2);
  });

  test('la semana en curso sin nada todavía no rompe la racha', () {
    // Viernes 20/11: esa semana no hay nada, la racha cuenta desde la del 09/11.
    final r = resumen(desde: DateTime(2026, 9), hasta: DateTime(2026, 11, 20));
    expect(r.racha, 3);
    expect(r.rachaSigueAntes, isFalse);
  });

  test('una semana entera sin entrenar sí la rompe', () {
    final r = resumen(desde: DateTime(2026, 9), hasta: DateTime(2026, 11, 27));
    expect(r.racha, 0);
  });

  test('si llega al principio del periodo, puede ser más larga', () {
    final r = resumen(desde: DateTime(2026, 11), hasta: DateTime(2026, 11, 15));
    expect(r.racha, 3);
    expect(r.rachaSigueAntes, isTrue);
  });

  test('el lunes de cada semana', () {
    expect(lunesDe(DateTime(2026, 11, 1)), DateTime(2026, 10, 26));
    expect(lunesDe(DateTime(2026, 11, 2, 18)), DateTime(2026, 11, 2));
    // Cruza el cambio de hora de octubre sin quedarse en domingo.
    expect(lunesDe(DateTime(2026, 10, 27)), DateTime(2026, 10, 26));
  });
}
