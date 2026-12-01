import 'package:flutter_test/flutter_test.dart';

import 'package:aimar_trainer_app/features/progreso/domain/medidas.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_medidas.dart';

/// POR QUE ESTE TEST: las medidas corporales se elegian en un desplegable, y
/// no se veia como iba ninguna sin abrirlo (Daniel, 2026-12-01). Ahora es una
/// tarjeta por medida con su ultimo valor y el cambio del periodo: lo que dice
/// tiene que ser correcto.
void main() {
  RegistroMedidas registro(
    DateTime fecha,
    double peso, {
    double? cintura,
    double? brazos,
  }) => RegistroMedidas(
    id: 'm-${fecha.day}',
    clienteId: 'c-1',
    fecha: fecha,
    pesoKg: peso,
    cinturaCm: cintura,
    brazosCm: brazos,
  );

  // Desordenados a proposito: llegan como lleguen.
  final registros = [
    registro(DateTime(2026, 11, 22), 82.6, cintura: 88),
    registro(DateTime(2026, 11, 1), 84, cintura: 90, brazos: 35),
    registro(DateTime(2026, 11, 8), 83.5),
  ];

  test('solo las medidas que el cliente apunta, en el orden del control', () {
    expect(resumirMedidas(registros).map((r) => r.metrica), [
      MetricaCorporal.pesoKg,
      MetricaCorporal.cinturaCm,
      MetricaCorporal.brazosCm,
    ]);
  });

  test('el último valor y el cambio desde el primero del periodo', () {
    final peso = resumirMedidas(registros).first;
    expect(peso.ultimo.valor, 82.6);
    expect(peso.ultimo.fecha, DateTime(2026, 11, 22));
    expect(peso.cambio, closeTo(-1.4, 0.001));
    expect(peso.puntos, hasLength(3));
  });

  test('con un solo registro no hay cambio que calcular', () {
    final brazos = resumirMedidas(registros).last;
    expect(brazos.cambio, isNull);
  });

  test('sin registros, ninguna tarjeta', () {
    expect(resumirMedidas(const []), isEmpty);
  });
}
