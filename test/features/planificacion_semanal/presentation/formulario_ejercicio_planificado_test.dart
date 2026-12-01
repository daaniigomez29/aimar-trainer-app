import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:aimar_trainer_app/features/autenticacion/data/autenticacion_repositorio_supabase.dart';
import 'package:aimar_trainer_app/core/errores/result.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/data/ejercicio_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/ejercicio.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/ejercicio_repositorio.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/tipo_ejercicio.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/data/planning_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/datos_planificacion.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/planning.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/planning_repositorio.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/presentation/pantalla_formulario_ejercicio_planificado.dart';

import '../../../ayudas/sesion_falsa.dart';

import '../ayudas_planificacion.dart';

class EjerciciosFalso extends Mock implements EjercicioRepositorio {}

class PlanningFalso extends Mock implements PlanningRepositorio {}

void main() {
  late EjerciciosFalso biblioteca;
  late PlanningFalso planning;

  final fuerza = ejercicioDePrueba(
    id: 'ej-f',
    nombre: 'Press banca',
    tipo: TipoEjercicio.fuerza,
  );
  final cardio = ejercicioDePrueba(
    id: 'ej-c',
    nombre: 'Cinta',
    tipo: TipoEjercicio.cardio,
  );

  setUpAll(() {
    registerFallbackValue(datosEjercicio(tipo: TipoEjercicio.fuerza));
  });

  setUp(() {
    biblioteca = EjerciciosFalso();
    planning = PlanningFalso();
    when(() => biblioteca.listar())
        .thenAnswer((_) async => Success([fuerza, cardio]));
  });

  /// Con `previo` el formulario es el de editar (CU-12); sin el, el de anadir.
  Future<void> montar(
    WidgetTester tester, {
    EjercicioPlanificado? previo,
    // Por debajo de `anchoEscritorio`: la disposicion de movil, una columna.
    Size tamano = const Size(900, 2400),
  }) async {
    // El viewport por defecto son 600 px de alto y la pantalla lleva ahora
    // barra de navegacion: sin agrandarlo, el boton de anadir serie cae debajo
    // de la barra y el `tap` no acierta.
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final contenedor = await conSesionAbierta(
      ProviderContainer(
        overrides: [
          autenticacionRepositorioProvider.overrideWithValue(
            AutenticacionDeMentira(),
          ),
          ejercicioRepositorioProvider.overrideWithValue(biblioteca),
          planningRepositorioProvider.overrideWithValue(planning),
        ],
      ),
    );
    addTearDown(contenedor.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: contenedor,
        child: MaterialApp(
          home: PantallaFormularioEjercicioPlanificado(
            bloque: bloqueDePrueba(ejercicios: [?previo]),
            planningId: 'p-1',
            ejercicioPlanificado: previo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Un ejercicio ya anadido al bloque, con tres series.
  EjercicioPlanificado conTresSeries() => ejercicioPlanificadoDePrueba(
    ejercicio: fuerza,
    descansoSeg: 90,
    series: [
      for (var i = 1; i <= 3; i++)
        serieDePrueba(
          id: 'sp-$i',
          numeroSerie: i,
          repeticiones: 8 + i,
          peso: 60,
        ),
    ],
  );

  /// Elige un ejercicio de la lista por su nombre. Ya no es un desplegable:
  /// la lista se pinta en la pantalla, con buscador y filtro muscular encima.
  Future<void> elegir(WidgetTester tester, String nombre) async {
    // Con uno ya elegido la lista no se pinta (lo que importa entonces son las
    // series, no volver a buscar), asi que primero hay que soltarlo.
    final cambiar = find.byKey(const Key('cambiar_ejercicio'));
    if (cambiar.evaluate().isNotEmpty) {
      await tester.tap(cambiar);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(nombre));
    await tester.pumpAndSettle();
  }

  // Antes esto era un desplegable con la biblioteca entera dentro, y es la
  // pantalla que el entrenador repite una vez por ejercicio de cada bloque.
  testWidgets('el buscador recorta la lista de ejercicios', (tester) async {
    await montar(tester);

    expect(find.text('Press banca'), findsOneWidget);
    expect(find.text('Cinta'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('busqueda_ejercicio')), 'cin');
    await tester.pumpAndSettle();

    expect(find.text('Press banca'), findsNothing);
    expect(find.text('Cinta'), findsOneWidget);
  });

  testWidgets('con uno elegido la lista se retira y se puede cambiar', (
    tester,
  ) async {
    await montar(tester);
    await tester.tap(find.text('Press banca'));
    await tester.pumpAndSettle();

    // El otro ejercicio deja de estar a la vista: con uno elegido lo que
    // importa son las series.
    expect(find.text('Cinta'), findsNothing);
    expect(find.byKey(const Key('busqueda_ejercicio')), findsNothing);

    await tester.tap(find.byKey(const Key('cambiar_ejercicio')));
    await tester.pumpAndSettle();

    expect(find.text('Cinta'), findsOneWidget);
  });

  testWidgets('sin ejercicio elegido no se puede guardar', (tester) async {
    await montar(tester);

    final boton = tester.widget<FilledButton>(
      find.byKey(const Key('boton_guardar_ejercicio_planificado')),
    );
    expect(boton.onPressed, isNull);
  });

  testWidgets('al elegir Fuerza aparecen las series, no los minutos', (
    tester,
  ) async {
    await montar(tester);
    await elegir(tester, 'Press banca');

    expect(find.byKey(const Key('campo_reps_0')), findsOneWidget);
    expect(find.byKey(const Key('campo_peso_0')), findsOneWidget);
    expect(find.byKey(const Key('campo_rir_0')), findsOneWidget);
    expect(find.byKey(const Key('campo_descanso')), findsOneWidget);
    // La clave del punto 6: el campo de minutos no existe para Fuerza, asi que no
    // hay forma de pedir una combinacion imposible.
    expect(find.byKey(const Key('campo_minutos')), findsNothing);
  });

  testWidgets('al elegir Cardio aparecen los minutos, no las series', (
    tester,
  ) async {
    await montar(tester);
    await elegir(tester, 'Cinta');

    expect(find.byKey(const Key('campo_minutos')), findsOneWidget);
    expect(find.byKey(const Key('campo_reps_0')), findsNothing);
    expect(find.byKey(const Key('campo_descanso')), findsNothing);
    expect(find.byKey(const Key('boton_anadir_serie')), findsNothing);
  });

  testWidgets('cambiar de Fuerza a Cardio retira las series de la vista', (
    tester,
  ) async {
    await montar(tester);
    await elegir(tester, 'Press banca');
    expect(find.byKey(const Key('campo_reps_0')), findsOneWidget);

    await elegir(tester, 'Cinta');

    expect(find.byKey(const Key('campo_reps_0')), findsNothing);
    expect(find.byKey(const Key('campo_minutos')), findsOneWidget);
  });

  testWidgets('se pueden añadir y quitar series', (tester) async {
    // La primera fila que **no** viene de partida: su indice es el numero de
    // series por defecto, porque las claves empiezan en 0.
    final nueva = Key('campo_reps_$seriesPorDefecto');

    await montar(tester);
    await elegir(tester, 'Press banca');
    expect(find.byKey(nueva), findsNothing);

    await tester.tap(find.byKey(const Key('boton_anadir_serie')));
    await tester.pumpAndSettle();
    expect(find.byKey(nueva), findsOneWidget);

    await tester.tap(find.byKey(Key('quitar_serie_$seriesPorDefecto')));
    await tester.pumpAndSettle();
    expect(find.byKey(nueva), findsNothing);
  });

  // Es lo que Aimar pone casi siempre: el formulario abre con el trabajo hecho
  // y solo se corrige lo que se salga. Antes abria con una serie vacia y habia
  // que pulsar "añadir serie" dos veces por ejercicio.
  testWidgets('un ejercicio nuevo abre con las series de partida', (
    tester,
  ) async {
    await montar(tester);
    await elegir(tester, 'Press banca');

    for (var i = 0; i < seriesPorDefecto; i++) {
      expect(find.byKey(Key('campo_reps_$i')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(Key('campo_reps_$i')))
            .controller
            ?.text,
        '$repeticionesPorDefecto',
      );
      // El peso no se inventa: depende del cliente y del ejercicio.
      expect(
        tester
            .widget<TextField>(find.byKey(Key('campo_peso_$i')))
            .controller
            ?.text,
        isEmpty,
      );
    }
    expect(find.byKey(Key('campo_reps_$seriesPorDefecto')), findsNothing);
  });

  // Las series de un mismo ejercicio casi siempre repiten peso y repeticiones.
  testWidgets('la serie añadida hereda lo escrito en la anterior', (
    tester,
  ) async {
    // La ultima de las de partida, y la que se añade justo detras.
    final ultima = seriesPorDefecto - 1;
    final nueva = seriesPorDefecto;

    await montar(tester);
    await elegir(tester, 'Press banca');

    await tester.enterText(find.byKey(Key('campo_reps_$ultima')), '12');
    await tester.enterText(find.byKey(Key('campo_peso_$ultima')), '72,5');
    await tester.enterText(find.byKey(Key('campo_rir_$ultima')), '1');
    await tester.tap(find.byKey(const Key('boton_anadir_serie')));
    await tester.pumpAndSettle();

    String escrito(String campo) => tester
        .widget<TextField>(find.byKey(Key('campo_${campo}_$nueva')))
        .controller!
        .text;

    expect(escrito('reps'), '12');
    expect(escrito('peso'), '72,5');
    expect(escrito('rir'), '1');
  });

  testWidgets('un Cardio guarda minutos y ninguna serie', (tester) async {
    when(() => planning.crearEjercicioPlanificado(any()))
        .thenAnswer((_) async => Success(ejercicioPlanificadoDePrueba()));
    await montar(tester);
    await elegir(tester, 'Cinta');

    await tester.enterText(find.byKey(const Key('campo_minutos')), '30');
    await tester.ensureVisible(
      find.byKey(const Key('boton_guardar_ejercicio_planificado')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('boton_guardar_ejercicio_planificado')),
    );
    await tester.pumpAndSettle();

    final capturado =
        verify(() => planning.crearEjercicioPlanificado(captureAny()))
                .captured
                .single
            as DatosEjercicioPlanificado;
    expect(capturado.minutos, 30);
    expect(capturado.series, isEmpty);
    expect(capturado.descansoSeg, isNull);
  });

  testWidgets('una Fuerza guarda sus series y ningún minuto', (tester) async {
    when(() => planning.crearEjercicioPlanificado(any()))
        .thenAnswer((_) async => Success(ejercicioPlanificadoDePrueba()));
    await montar(tester);
    await elegir(tester, 'Press banca');

    await tester.enterText(find.byKey(const Key('campo_reps_0')), '10');
    await tester.enterText(find.byKey(const Key('campo_peso_0')), '60');
    await tester.enterText(find.byKey(const Key('campo_rir_0')), '2');
    await tester.enterText(find.byKey(const Key('campo_descanso')), '90');
    await tester.ensureVisible(
      find.byKey(const Key('boton_guardar_ejercicio_planificado')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('boton_guardar_ejercicio_planificado')),
    );
    await tester.pumpAndSettle();

    final capturado =
        verify(() => planning.crearEjercicioPlanificado(captureAny()))
                .captured
                .single
            as DatosEjercicioPlanificado;
    expect(capturado.minutos, isNull);
    expect(capturado.descansoSeg, 90);
    // Las de partida, con la primera ya retocada a mano.
    expect(capturado.series, hasLength(seriesPorDefecto));
    expect(capturado.series.first.repeticiones, 10);
    expect(capturado.series.first.peso, 60);
    expect(capturado.series.first.rir, 2);
  });

  // Antes se escribian 100 repeticiones y los clientes creian que tenian que
  // llegar a 100 (Daniel, 2026-12-01).
  testWidgets('una serie se marca al fallo y se guarda sin repeticiones', (
    tester,
  ) async {
    when(() => planning.crearEjercicioPlanificado(any()))
        .thenAnswer((_) async => Success(ejercicioPlanificadoDePrueba()));

    await montar(tester);
    await elegir(tester, 'Press banca');
    await tester.tap(find.byKey(const Key('al_fallo_0')));
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const Key('campo_reps_0')),
        matching: find.text('Al fallo'),
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(
      find.byKey(const Key('boton_guardar_ejercicio_planificado')),
    );
    await tester.tap(
      find.byKey(const Key('boton_guardar_ejercicio_planificado')),
    );
    await tester.pumpAndSettle();

    final datos =
        verify(() => planning.crearEjercicioPlanificado(captureAny()))
                .captured
                .single
            as DatosEjercicioPlanificado;
    expect(datos.series.single.alFallo, isTrue);
    expect(datos.series.single.aJsonDeRpc()['repeticiones'], isNull);
  });

  testWidgets('al editar una al fallo, sigue al fallo', (tester) async {
    await montar(
      tester,
      previo: ejercicioPlanificadoDePrueba(
        ejercicio: fuerza,
        series: [
          serieDePrueba(peso: 80),
          serieDePrueba(id: 'sp-2', numeroSerie: 2, peso: 80, alFallo: true),
        ],
      ),
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('campo_reps_1')),
        matching: find.text('Al fallo'),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('campo_reps_0')))
          .controller
          ?.text,
      '10',
    );
  });

  testWidgets('al editar llegan las series que ya tenía', (tester) async {
    await montar(tester, previo: conTresSeries());

    expect(find.text('Editar ejercicio'), findsOneWidget);
    expect(find.byKey(const Key('campo_reps_2')), findsOneWidget);
    expect(find.byKey(const Key('campo_reps_3')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('campo_reps_0')))
          .controller
          ?.text,
      '9',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('campo_descanso')))
          .controller
          ?.text,
      '90',
    );
  });

  // El agujero que esto cubre: una vez anadido el ejercicio no habia forma de
  // quitarle una serie, porque a este formulario no se llegaba.
  testWidgets(
    'quitar una serie de un ejercicio ya añadido lo guarda con una menos',
    (tester) async {
      when(
        () => planning.editarEjercicioPlanificado(
          id: any(named: 'id'),
          datos: any(named: 'datos'),
        ),
      ).thenAnswer((_) async => Success(ejercicioPlanificadoDePrueba()));
      await montar(tester, previo: conTresSeries());

      await tester.ensureVisible(find.byKey(const Key('quitar_serie_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quitar_serie_1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('campo_reps_2')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const Key('boton_guardar_ejercicio_planificado')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('boton_guardar_ejercicio_planificado')),
      );
      await tester.pumpAndSettle();

      final capturado =
          verify(
                () => planning.editarEjercicioPlanificado(
                  id: 'ep-1',
                  datos: captureAny(named: 'datos'),
                ),
              ).captured.single
              as DatosEjercicioPlanificado;
      // Quedan las series 1 y 3, renumeradas como 1 y 2: el numero de serie es la
      // posicion en el ejercicio, no un identificador.
      expect(capturado.series, hasLength(2));
      expect(capturado.series.map((s) => s.numeroSerie), [1, 2]);
      expect(capturado.series.map((s) => s.repeticiones), [9, 11]);
    },
  );

  testWidgets('al editar también se puede añadir una serie', (tester) async {
    await montar(tester, previo: conTresSeries());

    await tester.tap(find.byKey(const Key('boton_anadir_serie')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('campo_reps_3')), findsOneWidget);
  });

  // El mismo orden que la cuadricula de la planificacion y que el registro del
  // cliente: primero el peso, luego las repeticiones.
  testWidgets('el peso va antes que las repeticiones', (tester) async {
    await montar(tester, previo: conTresSeries());

    expect(
      tester.getTopLeft(find.byKey(const Key('campo_peso_0'))).dx,
      lessThan(tester.getTopLeft(find.byKey(const Key('campo_reps_0'))).dx),
    );
  });

  testWidgets('la biblioteca vacía lo explica y ofrece añadir antes', (
    tester,
  ) async {
    when(() => biblioteca.listar())
        .thenAnswer((_) async => const Success(<Ejercicio>[]));
    await montar(tester);

    expect(find.textContaining('La biblioteca está vacía'), findsOneWidget);
  });

  // Peticion de Aimar (2026-11-02): en PC la biblioteca a la derecha y el
  // formulario mas ancho, para no desaprovechar la pantalla.
  group('en escritorio', () {
    const escritorio = Size(1400, 1200);

    testWidgets('la biblioteca va en el panel y sigue a la vista al elegir', (
      tester,
    ) async {
      await montar(tester, tamano: escritorio);

      final panel = find.byKey(const Key('panel_lateral_formulario'));
      expect(panel, findsOneWidget);
      expect(
        find.descendant(of: panel, matching: find.text('Press banca')),
        findsOneWidget,
      );
      // Con el filtro muscular ya abierto: hay sitio.
      expect(
        find.descendant(
          of: panel,
          matching: find.byKey(const Key('musculo_todos')),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(of: panel, matching: find.text('Press banca')),
      );
      await tester.pumpAndSettle();

      // Elegido a la izquierda, y la lista sigue ahi para cambiar de un toque.
      expect(find.byKey(const Key('cambiar_ejercicio')), findsOneWidget);
      expect(
        find.descendant(of: panel, matching: find.text('Cinta')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('el formulario gana ancho', (tester) async {
      await montar(tester, tamano: escritorio);

      expect(
        tester.getSize(find.byKey(const Key('campo_orden_ejercicio'))).width,
        greaterThan(420),
      );
    });

    testWidgets('en móvil no hay panel', (tester) async {
      await montar(tester, tamano: const Size(900, 2400));

      expect(find.byKey(const Key('panel_lateral_formulario')), findsNothing);
      expect(find.byKey(const Key('busqueda_ejercicio')), findsOneWidget);
    });
  });
}
