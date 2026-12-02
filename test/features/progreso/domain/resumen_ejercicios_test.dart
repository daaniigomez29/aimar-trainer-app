import 'package:flutter_test/flutter_test.dart';

import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/grupo_muscular.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/tipo_ejercicio.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_ejercicios.dart';

import 'progreso_de_prueba.dart';

/// POR QUE ESTE TEST: la lista de Progreso sustituye a un desplegable sin
/// buscador en el que, con meses entrenando, no habia forma de encontrar un
/// ejercicio (Daniel, 2026-12-01). Lo que dice cada tarjeta (ultima vez,
/// mejor serie, tendencia) y como se busca y ordena tiene que ser correcto.
void main() {
  final resumenes = resumirEjercicios(
    ejercicios: ejerciciosDePrueba,
    filas: filasDePrueba,
  );
  ResumenEjercicio de(String id) =>
      resumenes.singleWhere((r) => r.ejercicioId == id);

  group('el resumen de cada ejercicio', () {
    test('la última vez y su mejor serie', () {
      final press = de('press');
      expect(press.ultimaFecha, DateTime(2026, 11, 15));
      // 65 x 8 gana a 62,5 x 10: primero el peso.
      expect(press.ultimaMejor?.peso, 65);
      expect(press.ultimaMejor?.repeticiones, 8);
    });

    test('el cambio en el periodo, de la primera a la última sesión', () {
      expect(de('press').cambioPct, closeTo(8.33, 0.01));
      expect(de('cinta').cambioPct, 25);
      // Con una sola sesion no hay cambio que calcular.
      expect(de('sent').cambioPct, isNull);
    });

    test('lo que va por minutos se resume en minutos', () {
      expect(de('cinta').metrica, MetricaEjercicio.minutos);
      expect(de('cinta').ultimaMejor?.minutos, 25);
    });

    test('lo hecho alguna vez pero no en el periodo sigue en la lista', () {
      expect(de('remo').hechoEnElPeriodo, isFalse);
      expect(de('remo').puntos, isEmpty);
    });

    test('sin peso, se resume en repeticiones', () {
      final filas = [
        filaDePrueba('fondos', 's', DateTime(2026, 11, 1), numero: 1, reps: 12),
      ];
      expect(
        metricaPrincipal(TipoEjercicio.fuerza, filas),
        MetricaEjercicio.repeticionesTotales,
      );
    });
  });

  group('el orden', () {
    List<String> ids(OrdenProgreso orden) =>
        ordenarResumenes(resumenes, orden).map((r) => r.ejercicioId).toList();

    test('recientes: lo último hecho primero, lo no hecho al final', () {
      expect(ids(OrdenProgreso.recientes), ['press', 'cinta', 'sent', 'remo']);
    });

    test('A–Z', () {
      expect(ids(OrdenProgreso.alfabetico), ['cinta', 'press', 'remo', 'sent']);
    });

    test('más mejorados, y lo que no tiene cambio al final por nombre', () {
      expect(ids(OrdenProgreso.mejorados), ['cinta', 'press', 'remo', 'sent']);
    });
  });

  group('el buscador y los filtros', () {
    List<String> pasan({
      String texto = '',
      TipoEjercicio? tipo,
      GrupoMuscular? grupo,
    }) => resumenes
        .where(
          (r) => pasaElFiltro(
            r,
            texto: texto,
            tipo: tipo,
            grupo: grupo,
            gruposDe: (id) => switch (id) {
              'sent' => {GrupoMuscular.pierna},
              'press' => {GrupoMuscular.pecho},
              _ => const <GrupoMuscular>{},
            },
          ),
        )
        .map((r) => r.ejercicioId)
        .toList();

    test('busca sin mirar tildes ni mayúsculas', () {
      expect(pasan(texto: 'PRÉSS'), ['press']);
    });

    test('por tipo', () {
      expect(pasan(tipo: TipoEjercicio.cardio), ['cinta']);
    });

    test('por grupo muscular', () {
      expect(pasan(grupo: GrupoMuscular.pierna), ['sent']);
    });
  });

  group('los periodos', () {
    final hoy = DateTime(2026, 12, 1);

    test('se leen de la URL', () {
      expect(PeriodoProgreso.deCodigo('6m'), PeriodoProgreso.seisMeses);
      expect(PeriodoProgreso.deCodigo('nada'), isNull);
    });

    test('3 meses hacia atrás desde hoy', () {
      final rango = PeriodoProgreso.tresMeses.rango(hoy: hoy);
      expect(rango.desde, DateTime(2026, 9, 1));
      expect(rango.hasta, hoy);
    });

    test('"Todo" empieza antes de cualquier registro', () {
      expect(
        PeriodoProgreso.todo.rango(hoy: hoy).desde,
        PeriodoProgreso.inicioDeLosTiempos,
      );
    });
  });

  group('el detalle de un ejercicio', () {
    final press = filasDePrueba.where((f) => f.ejercicioId == 'press').toList();

    test('los récords, con el día en que se lograron', () {
      final records = recordsDe(press);
      expect(records.pesoMaximo?.valor, 65);
      expect(records.pesoMaximo?.fecha, DateTime(2026, 11, 15));
      // 62,5 x 10 da mas 1RM estimado que 65 x 8.
      expect(records.rmEstimado?.valor, closeTo(83.33, 0.01));
      // Y se sabe de que serie sale, para poder explicarlo.
      expect(records.serieDelRm, (peso: 62.5, repeticiones: 10));
      expect(records.masRepeticiones, isNull);
    });

    test('sin peso, el récord son las repeticiones', () {
      final records = recordsDe([
        filaDePrueba('f', 'a', DateTime(2026, 11, 1), numero: 1, reps: 12),
        filaDePrueba('f', 'b', DateTime(2026, 11, 8), numero: 1, reps: 15),
      ]);
      expect(records.pesoMaximo, isNull);
      expect(records.masRepeticiones?.valor, 15);
    });

    test('el historial va por sesión, de la más reciente a la más antigua', () {
      final sesiones = historialPorSesion(press);
      expect(sesiones.map((s) => s.fecha), [
        DateTime(2026, 11, 15),
        DateTime(2026, 11, 1),
      ]);
      // Las series por su numero, aunque lleguen desordenadas.
      expect(sesiones.first.series.map((s) => s.numeroSerie), [1, 2]);
    });

    test('en cardio, los minutos de la sesión', () {
      final sesiones = historialPorSesion(
        filasDePrueba.where((f) => f.ejercicioId == 'cinta').toList(),
      );
      expect(sesiones.first.minutos, 25);
      expect(sesiones.first.series, isEmpty);
    });
  });

  // Una al fallo de 30 repeticiones con 40 kg daria un 1RM de 80 (Daniel,
  // 2026-12-01): por encima de 12 repeticiones, Epley no vale.
  test('el 1RM no sale de series de más de 12 repeticiones', () {
    final records = recordsDe([
      filaDePrueba(
        'b',
        'a',
        DateTime(2026, 11, 1),
        numero: 1,
        reps: 8,
        peso: 60,
      ),
      filaDePrueba(
        'b',
        'b',
        DateTime(2026, 11, 8),
        numero: 1,
        reps: 30,
        peso: 40,
      ),
    ]);
    expect(records.rmEstimado?.valor, closeTo(76, 0.001));
    expect(records.serieDelRm, (peso: 60.0, repeticiones: 8));
  });

  test('el RIR medio deja fuera las series al fallo', () {
    final dia = DateTime(2026, 11, 1);
    expect(
      MetricaEjercicio.rirMedio.resumir([
        filaDePrueba(
          'b',
          'a',
          dia,
          numero: 1,
          reps: 8,
          peso: 60,
        ).copyWith(rirReal: 2),
        filaDePrueba(
          'b',
          'a',
          dia,
          numero: 2,
          reps: 15,
          peso: 60,
        ).copyWith(rirReal: 0, alFallo: true),
      ]),
      2,
    );
  });
}
