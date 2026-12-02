import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import 'package:aimar_trainer_app/core/enrutado/enrutador.dart';
import 'package:aimar_trainer_app/core/enrutado/rutas.dart';
import 'package:aimar_trainer_app/core/errores/result.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/componentes.dart';
import 'package:aimar_trainer_app/core/theme/tema_app.dart';
import 'package:aimar_trainer_app/features/autenticacion/data/autenticacion_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/autenticacion/domain/rol_usuario.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/data/ejercicio_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/ejercicio_repositorio.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/musculo.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/tipo_ejercicio.dart';
import 'package:aimar_trainer_app/features/progreso/data/progreso_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/progreso/domain/medidas.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/progreso_repositorio.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/grafica_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/piezas_progreso.dart';

import '../../../ayudas/sesion_falsa.dart';
import '../../planificacion_semanal/ayudas_planificacion.dart';
import '../domain/progreso_de_prueba.dart';

class ProgresoFalso extends Mock implements ProgresoRepositorio {}

class EjerciciosFalso extends Mock implements EjercicioRepositorio {}

/// POR QUE ESTE TEST: el ejercicio se elegia en un desplegable sin buscador,
/// solo con el nombre, y con meses entrenando era un martirio encontrar uno
/// (Daniel, 2026-12-01). Ahora es una lista con buscador, filtros y orden, y
/// cada ejercicio abre su detalle. Va contra el enrutador de verdad.
void main() {
  late ProgresoFalso progreso;
  late EjerciciosFalso biblioteca;

  setUpAll(() {
    registerFallbackValue(
      RangoFechas(desde: DateTime(2026), hasta: DateTime(2026)),
    );
  });

  setUp(() {
    progreso = ProgresoFalso();
    biblioteca = EjerciciosFalso();
    when(() => progreso.ejerciciosConRegistro(any()))
        .thenAnswer((_) async => const Success(ejerciciosDePrueba));
    when(
      () => progreso.progresoEnRango(
        clienteId: any(named: 'clienteId'),
        rango: any(named: 'rango'),
      ),
    ).thenAnswer((_) async => Success(filasDePrueba));
    when(
      () => progreso.progresoDeEjercicio(
        clienteId: any(named: 'clienteId'),
        ejercicioId: any(named: 'ejercicioId'),
        rango: any(named: 'rango'),
      ),
    ).thenAnswer((invocacion) async {
      final id = invocacion.namedArguments[#ejercicioId] as String;
      return Success(filasDePrueba.where((f) => f.ejercicioId == id).toList());
    });
    when(() => biblioteca.listar()).thenAnswer(
      (_) async => Success([
        ejercicioDePrueba(
          id: 'press',
          nombre: 'Press banca',
        ).copyWith(musculoPrincipal: Musculo.porcionEsternoCostal),
        ejercicioDePrueba(
          id: 'sent',
          nombre: 'Sentadilla',
        ).copyWith(musculoPrincipal: Musculo.cuadriceps),
        ejercicioDePrueba(
          id: 'cinta',
          nombre: 'Cinta',
          tipo: TipoEjercicio.cardio,
        ),
        ejercicioDePrueba(
          id: 'remo',
          nombre: 'Remo',
        ).copyWith(musculoPrincipal: Musculo.dorsalAncho),
      ]),
    );
  });

  Future<GoRouter> montar(
    WidgetTester tester, {
    RolUsuario rol = RolUsuario.cliente,
    String? ruta,
    Size tamano = const Size(900, 2200),
  }) async {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final contenedor = await conSesionAbierta(
      ProviderContainer(
        overrides: [
          autenticacionRepositorioProvider.overrideWithValue(
            AutenticacionDeMentira(rol: rol, id: 'u-1'),
          ),
          progresoRepositorioProvider.overrideWithValue(progreso),
          ejercicioRepositorioProvider.overrideWithValue(biblioteca),
        ],
      ),
    );
    addTearDown(contenedor.dispose);

    final router = contenedor.read(enrutadorProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: contenedor,
        child: MaterialApp.router(
          theme: TemaApp.oscuro(),
          routerConfig: router,
        ),
      ),
    );
    router.go(ruta ?? Rutas.progresoCliente);
    await tester.pumpAndSettle();
    return router;
  }

  Finder tarjeta(String id) => find.byKey(Key('progreso_$id'));

  /// Cuanto de la linea de la grafica esta dibujado, de 0 a 1.
  double trazo(WidgetTester tester) {
    final lienzo = tester.widget<CustomPaint>(
      find
          .descendant(
            of: find.byType(GraficaProgreso),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    return (lienzo.painter! as PintorGrafica).trazo.value;
  }

  // Lo primero que se ve: cuanto se ha entrenado, que va a mejor y la racha
  // (Daniel, 2026-12-01). La racha depende de hoy y se prueba en el dominio.
  Future<void> abrirFiltros(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('boton_filtros_progreso')));
    await tester.pumpAndSettle();
  }

  Future<void> cerrarFiltros(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('cerrar_filtros')));
    await tester.pumpAndSettle();
  }

  testWidgets('arriba, el resumen del periodo', (tester) async {
    await montar(tester);

    String cifra(String clave) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(Key(clave)),
            matching: find.byKey(const Key('valor')),
          ),
        )
        .data!;

    expect(cifra('resumen_sesiones'), '5');
    expect(cifra('resumen_mejoras'), '2 de 3');
    expect(find.text('ejercicios mejoran'), findsOneWidget);
  });

  // Un "0 semanas seguidas" grande nada mas entrar desanima (Daniel,
  // 2026-12-01). Las filas de prueba son de noviembre de 2026: con una semana
  // entera sin nada, no hay racha. Con algo hecho hoy, si.
  testWidgets('la racha solo sale si la hay', (tester) async {
    await montar(tester);
    expect(find.byKey(const Key('resumen_racha')), findsNothing);
  });

  testWidgets('con algo hecho esta semana, la racha sale', (tester) async {
    final hoy = DateTime.now();
    when(
      () => progreso.progresoEnRango(
        clienteId: any(named: 'clienteId'),
        rango: any(named: 'rango'),
      ),
    ).thenAnswer(
      (_) async => Success([
        filaDePrueba(
          'press',
          'hoy',
          DateTime(hoy.year, hoy.month, hoy.day),
          numero: 1,
          reps: 8,
          peso: 60,
        ),
      ]),
    );
    await montar(tester);
    expect(find.byKey(const Key('resumen_racha')), findsOneWidget);
    expect(find.text('semana seguida'), findsOneWidget);
  });

  // Antes: seis chips de periodo, tres filas de filtros y orden y tres
  // recuadros de resumen, todo con el mismo peso (Daniel, 2026-12-01).
  testWidgets('sin filtros a la vista: tras un botón con su número', (
    tester,
  ) async {
    await montar(tester);
    expect(find.byKey(const Key('grupo_progreso_pierna')), findsNothing);
    expect(find.byKey(const Key('orden_mejorados')), findsNothing);
    expect(find.byKey(const Key('periodo_6m')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('texto_periodo'))).data,
      'Últimos 3 meses',
    );

    await abrirFiltros(tester);
    await tester.tap(find.byKey(const Key('grupo_progreso_pierna')));
    await tester.tap(find.byKey(const Key('orden_alfabetico')));
    await cerrarFiltros(tester);

    final insignia = tester.widget<Badge>(
      find.descendant(
        of: find.byKey(const Key('boton_filtros_progreso')),
        matching: find.byType(Badge),
      ),
    );
    expect(insignia.isLabelVisible, isTrue);
    expect((insignia.label! as Text).data, '2');

    await abrirFiltros(tester);
    await tester.tap(find.byKey(const Key('quitar_filtros')));
    await cerrarFiltros(tester);
    expect(tarjeta('press'), findsOneWidget);
    expect(
      tester
          .widget<Badge>(
            find.descendant(
              of: find.byKey(const Key('boton_filtros_progreso')),
              matching: find.byType(Badge),
            ),
          )
          .isLabelVisible,
      isFalse,
    );
  });

  testWidgets('la hoja de filtros cabe en un móvil', (tester) async {
    await montar(tester, tamano: const Size(360, 800));
    await abrirFiltros(tester);
    expect(find.byKey(const Key('cerrar_filtros')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el resumen cabe en un móvil', (tester) async {
    await montar(tester, tamano: const Size(360, 800));
    expect(find.byKey(const Key('resumen_mejoras')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // El orden se mira de arriba abajo: en una columna, como en el movil.
  const movil = Size(400, 2200);

  testWidgets('una tarjeta por ejercicio, lo último hecho arriba', (
    tester,
  ) async {
    await montar(tester, tamano: movil);

    double arriba(String id) => tester.getTopLeft(tarjeta(id)).dy;
    expect(arriba('press'), lessThan(arriba('cinta')));
    expect(arriba('cinta'), lessThan(arriba('sent')));
    expect(arriba('sent'), lessThan(arriba('remo')));
  });

  testWidgets('cada tarjeta dice cómo va sin abrirla', (tester) async {
    await montar(tester);

    expect(
      find.descendant(
        of: tarjeta('press'),
        matching: find.textContaining('65 kg × 8'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tarjeta('press'), matching: find.text('+8 %')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: tarjeta('remo'),
        matching: find.textContaining('Sin registros en este periodo'),
      ),
      findsOneWidget,
    );
  });

  // En escritorio, a todo el ancho, el nombre y la tendencia quedaban en las
  // dos puntas de la pantalla (Daniel, 2026-12-01).
  group('en escritorio', () {
    testWidgets('el contenido no pasa de 1100 px y va centrado', (
      tester,
    ) async {
      await montar(tester, tamano: const Size(2000, 1200));
      final buscador = tester.getRect(
        find.byKey(const Key('buscar_ejercicio_progreso')),
      );
      final resumen = tester.getRect(find.byKey(const Key('resumen_periodo')));
      expect(resumen.width, 1100);
      expect(resumen.left, 450);
      expect(buscador.left, resumen.left);
    });

    testWidgets('la lista va en tres columnas con ancho', (tester) async {
      await montar(tester, tamano: const Size(1400, 1200));
      expect(find.byKey(const Key('lista_progreso_3')), findsOneWidget);
      // Las tres primeras, en la misma fila.
      expect(
        tester.getTopLeft(tarjeta('cinta')).dy,
        tester.getTopLeft(tarjeta('press')).dy,
      );
      expect(
        tester.getTopLeft(tarjeta('sent')).dy,
        tester.getTopLeft(tarjeta('press')).dy,
      );
      // Y la tendencia, debajo de su ejercicio y no en la otra punta.
      final minigrafica = tester.getRect(
        find.descendant(
          of: tarjeta('press'),
          matching: find.byType(Minigrafica),
        ),
      );
      expect(
        minigrafica.top,
        greaterThan(
          tester
              .getRect(
                find.descendant(
                  of: tarjeta('press'),
                  matching: find.text('Press banca'),
                ),
              )
              .bottom,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('dos columnas en una pantalla mediana', (tester) async {
      await montar(tester, tamano: const Size(900, 1200));
      expect(find.byKey(const Key('lista_progreso_2')), findsOneWidget);
    });

    testWidgets('una en el móvil', (tester) async {
      await montar(tester, tamano: movil);
      expect(find.byKey(const Key('lista_progreso_1')), findsOneWidget);
    });

    testWidgets('las pestañas no ocupan todo el ancho', (tester) async {
      await montar(tester, tamano: const Size(2000, 1200));
      expect(
        tester
            .getSize(find.byWidgetPredicate((w) => w is SegmentedButton).first)
            .width,
        lessThanOrEqualTo(480),
      );
    });
  });

  testWidgets('el buscador encuentra sin tildes ni mayúsculas', (tester) async {
    await montar(tester);

    await tester.enterText(
      find.byKey(const Key('buscar_ejercicio_progreso')),
      'SENTÁ',
    );
    await tester.pumpAndSettle();

    expect(tarjeta('sent'), findsOneWidget);
    expect(tarjeta('press'), findsNothing);
  });

  testWidgets('se filtra por grupo muscular', (tester) async {
    await montar(tester);

    await abrirFiltros(tester);
    await tester.tap(find.byKey(const Key('grupo_progreso_pierna')));
    await cerrarFiltros(tester);

    expect(tarjeta('sent'), findsOneWidget);
    expect(tarjeta('press'), findsNothing);
    expect(tarjeta('cinta'), findsNothing);
  });

  testWidgets('se puede ordenar por lo que más ha mejorado', (tester) async {
    await montar(tester, tamano: movil);

    await abrirFiltros(tester);
    await tester.tap(find.byKey(const Key('orden_mejorados')));
    await cerrarFiltros(tester);

    expect(
      tester.getTopLeft(tarjeta('cinta')).dy,
      lessThan(tester.getTopLeft(tarjeta('press')).dy),
    );
  });

  testWidgets('un ejercicio abre su detalle en el mismo periodo', (
    tester,
  ) async {
    final router = await montar(tester);

    await tester.tap(find.byKey(const Key('selector_periodo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('periodo_6m')));
    await tester.pumpAndSettle();
    await tester.tap(tarjeta('press'));
    await tester.pumpAndSettle();

    final uri = router.routerDelegate.currentConfiguration.uri;
    expect(uri.path, Rutas.progresoEjercicioCliente('press'));
    expect(uri.queryParameters[Rutas.paramPeriodo], '6m');
    expect(find.text('Press banca'), findsOneWidget);
    // Abre en el mismo periodo que la lista.
    expect(
      tester.widget<Text>(find.byKey(const Key('texto_periodo'))).data,
      'Últimos 6 meses',
    );
  });

  // La opcion valia `null`, que para el menu es "cerrado sin elegir": no
  // abria nada (Daniel, 2026-12-01).
  testWidgets('"Elegir fechas…" abre el calendario', (tester) async {
    await montar(tester);

    await tester.tap(find.byKey(const Key('selector_periodo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('periodo_fechas')));
    await tester.pumpAndSettle();

    expect(find.byType(DateRangePickerDialog), findsOneWidget);
  });

  testWidgets('el detalle enseña récords y lo hecho en cada sesión', (
    tester,
  ) async {
    await montar(tester);
    await tester.tap(tarjeta('press'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('records_ejercicio')), findsOneWidget);
    expect(find.text('65 kg'), findsOneWidget);
    expect(find.byKey(const Key('sesion_2026-11-15')), findsOneWidget);
    expect(find.text('65 × 8  ·  62,5 × 10'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  // El 1RM casi nunca coincide con el peso levantado ese dia (83,3 kg el dia
  // de 65 kg): sin decir de que serie sale ni como se calcula, el cliente
  // cree que es un error (Daniel, 2026-12-01).
  testWidgets('el 1RM dice de qué serie sale y cómo se calcula', (
    tester,
  ) async {
    await montar(tester);
    await tester.tap(tarjeta('press'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('serie_del_1rm'))).data,
      'Calculado de tu serie de 62,5 kg × 10',
    );

    await tester.tap(find.byKey(const Key('que_es_1rm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialogo_1rm')), findsOneWidget);
    expect(find.text('peso × (1 + repeticiones ÷ 30)'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('calculo_1rm'))).data,
      '62,5 × (1 + 10 ÷ 30) = 83,3 kg',
    );

    await tester.tap(find.byKey(const Key('cerrar_dialogo_1rm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialogo_1rm')), findsNothing);
  });

  // La linea se dibuja de izquierda a derecha al aparecer y al cambiar lo que
  // enseña, no al tocar un punto (Daniel, 2026-12-01).
  group('la gráfica se dibuja de inicio a fin', () {
    testWidgets('al abrir el detalle de un ejercicio', (tester) async {
      await montar(tester);
      await tester.tap(tarjeta('press'));
      // Fotograma a fotograma: el primero de la animacion siempre vale 0.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(trazo(tester), inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(trazo(tester), 1);
    });

    testWidgets('otra vez al cambiar de métrica, pero no al tocar un punto', (
      tester,
    ) async {
      await montar(tester);
      await tester.tap(tarjeta('press'));
      await tester.pumpAndSettle();

      final grafica = tester.getRect(find.byKey(const Key('grafica_tocable')));
      await tester.tapAt(Offset(grafica.left + 52, grafica.center.dy));
      await tester.pump();
      expect(trazo(tester), 1);

      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('metrica_volumenTotal')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(trazo(tester), lessThan(1));
      await tester.pumpAndSettle();
      expect(trazo(tester), 1);
    });

    testWidgets('sin animaciones del sistema sale entera', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await montar(tester);
      await tester.tap(tarjeta('press'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(trazo(tester), 1);
    });
  });

  // Un pico de volumen el dia de una serie al fallo tiene explicacion: se
  // dice en la grafica y en el historial (Daniel, 2026-12-01).
  testWidgets('los días con series al fallo se marcan', (tester) async {
    when(
      () => progreso.progresoDeEjercicio(
        clienteId: any(named: 'clienteId'),
        ejercicioId: any(named: 'ejercicioId'),
        rango: any(named: 'rango'),
      ),
    ).thenAnswer(
      (_) async => Success([
        filaDePrueba(
          'press',
          's1',
          DateTime(2026, 11, 1),
          numero: 1,
          reps: 8,
          peso: 60,
        ),
        filaDePrueba(
          'press',
          's2',
          DateTime(2026, 11, 8),
          numero: 1,
          reps: 14,
          peso: 60,
        ).copyWith(alFallo: true),
      ]),
    );
    await montar(tester);
    await tester.tap(tarjeta('press'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('leyenda_al_fallo')), findsOneWidget);
    expect(
      tester.widget<GraficaProgreso>(find.byType(GraficaProgreso)).huecos,
      {1},
    );
    expect(find.text('60 × 14 (al fallo)'), findsOneWidget);
  });

  testWidgets('en el detalle la métrica se elige con chips', (tester) async {
    await montar(tester);
    await tester.tap(tarjeta('press'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('metrica_volumenTotal')));
    await tester.pumpAndSettle();

    expect(
      find.text('Suma de peso por repeticiones de todas las series.'),
      findsOneWidget,
    );
  });

  testWidgets('el entrenador abre el detalle desde la ficha y vuelve con el '
      'nombre del cliente', (tester) async {
    final router = await montar(
      tester,
      rol: RolUsuario.entrenador,
      ruta: '${Rutas.progresoDeCliente('c-1')}?nombre=Ana',
    );
    expect(find.text('Ana'), findsOneWidget);

    await tester.tap(tarjeta('press'));
    await tester.pumpAndSettle();
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      Rutas.progresoEjercicioDeCliente('c-1', 'press'),
    );
    expect(find.text('Press banca'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);
    expect(tarjeta('press'), findsOneWidget);
  });

  // Daniel (2026-12-01): cada punto es un dia; tocarlo tiene que enseñar lo que
  // se hizo ese dia, sin bajar al historial.
  group('tocar un punto de la gráfica', () {
    Future<Rect> abrirPress(WidgetTester tester) async {
      await montar(tester);
      await tester.tap(tarjeta('press'));
      await tester.pumpAndSettle();
      return tester.getRect(find.byKey(const Key('grafica_tocable')));
    }

    int? marcado(WidgetTester tester) => tester
        .widget<GraficaProgreso>(find.byType(GraficaProgreso))
        .seleccionado;

    testWidgets('enseña lo hecho ese día y lo marca', (tester) async {
      final grafica = await abrirPress(tester);
      expect(
        find.text('Toca un punto para ver lo que hiciste ese día.'),
        findsOneWidget,
      );

      // El ultimo punto, el del 15/11.
      await tester.tapAt(Offset(grafica.right - 10, grafica.center.dy));
      await tester.pumpAndSettle();

      final dia = find.byKey(const Key('dia_elegido'));
      expect(dia, findsOneWidget);
      expect(
        find.descendant(of: dia, matching: find.text('Peso máximo: 65 kg')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dia, matching: find.text('65 × 8  ·  62,5 × 10')),
        findsOneWidget,
      );
      expect(marcado(tester), 1);
    });

    testWidgets('se cierra con la x o tocando el mismo punto', (tester) async {
      final grafica = await abrirPress(tester);
      final ultimo = Offset(grafica.right - 10, grafica.center.dy);

      await tester.tapAt(ultimo);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cerrar_dia')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dia_elegido')), findsNothing);

      await tester.tapAt(ultimo);
      await tester.pumpAndSettle();
      await tester.tapAt(ultimo);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dia_elegido')), findsNothing);
      expect(marcado(tester), isNull);
    });

    testWidgets('otro punto cambia el día', (tester) async {
      final grafica = await abrirPress(tester);

      await tester.tapAt(Offset(grafica.right - 10, grafica.center.dy));
      await tester.pumpAndSettle();
      await tester.tapAt(Offset(grafica.left + 52, grafica.center.dy));
      await tester.pumpAndSettle();

      expect(find.text('Peso máximo: 60 kg'), findsOneWidget);
      expect(marcado(tester), 0);
    });

    test('el punto más cercano al toque', () {
      // 5 puntos en 448 de ancho: margenes de 48 a la izquierda y 8 a la
      // derecha, asi que van cada 98.
      expect(GraficaProgreso.indiceMasCercano(48, 448, 5), 0);
      expect(GraficaProgreso.indiceMasCercano(140, 448, 5), 1);
      expect(GraficaProgreso.indiceMasCercano(440, 448, 5), 4);
      expect(GraficaProgreso.indiceMasCercano(0, 448, 5), 0);
    });
  });

  // Antes un desplegable: no se veia como iba ninguna medida sin abrirlo
  // (Daniel, 2026-12-01). Ahora una tarjeta por medida.
  group('medidas corporales en cuadrícula', () {
    void conMedidas(List<RegistroMedidas> registros) => when(
      () => progreso.listarMedidas(
        clienteId: any(named: 'clienteId'),
        rango: any(named: 'rango'),
      ),
    ).thenAnswer((_) async => Success(registros));

    final registros = [
      RegistroMedidas(
        id: 'm1',
        clienteId: 'u-1',
        fecha: DateTime(2026, 11, 1),
        pesoKg: 84,
        cinturaCm: 90,
      ),
      RegistroMedidas(
        id: 'm2',
        clienteId: 'u-1',
        fecha: DateTime(2026, 11, 22),
        pesoKg: 82.6,
        cinturaCm: 88,
      ),
    ];

    Future<void> abrirMedidas(WidgetTester tester) async {
      await montar(tester);
      await tester.tap(find.text('Medidas corporales'));
      await tester.pumpAndSettle();
    }

    String texto(WidgetTester tester, String clave) =>
        tester.widget<Text>(find.byKey(Key(clave))).data!;

    testWidgets('una tarjeta por medida apuntada, con su último valor y el '
        'cambio', (tester) async {
      conMedidas(registros);
      await abrirMedidas(tester);

      expect(find.byKey(const Key('medida_pesoKg')), findsOneWidget);
      expect(find.byKey(const Key('medida_cinturaCm')), findsOneWidget);
      // Lo que no se apunta no sale.
      expect(find.byKey(const Key('medida_brazosCm')), findsNothing);
      expect(texto(tester, 'cambio_medida_pesoKg'), '-1,4 kg');
      expect(texto(tester, 'cambio_medida_cinturaCm'), '-2 cm');
      // Sin tocar nada, la grafica es la del peso.
      expect(find.byKey(const Key('grafica_medida_pesoKg')), findsOneWidget);
    });

    testWidgets('al tocar una tarjeta, debajo sale su gráfica', (tester) async {
      conMedidas(registros);
      await abrirMedidas(tester);

      await tester.tap(find.byKey(const Key('medida_cinturaCm')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('grafica_medida_cinturaCm')), findsOneWidget);
      expect(find.byKey(const Key('grafica_medida_pesoKg')), findsNothing);
      expect(
        tester
            .widget<Tarjeta>(find.byKey(const Key('medida_cinturaCm')))
            .resaltada,
        isTrue,
      );
    });

    testWidgets('tocar un punto de la gráfica lo marca', (tester) async {
      conMedidas(registros);
      await abrirMedidas(tester);

      final grafica = tester.getRect(find.byKey(const Key('grafica_tocable')));
      await tester.tapAt(Offset(grafica.left + 52, grafica.center.dy));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<GraficaProgreso>(find.byType(GraficaProgreso))
            .seleccionado,
        0,
      );
    });

    testWidgets('al tocar otra medida, su gráfica se dibuja de nuevo', (
      tester,
    ) async {
      conMedidas(registros);
      await abrirMedidas(tester);
      expect(trazo(tester), 1);

      await tester.tap(find.byKey(const Key('medida_cinturaCm')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(trazo(tester), lessThan(1));
      await tester.pumpAndSettle();
      expect(trazo(tester), 1);
    });

    testWidgets('sin medidas en el periodo, lo dice', (tester) async {
      conMedidas(const []);
      await abrirMedidas(tester);

      expect(find.byKey(const Key('sin_medidas')), findsOneWidget);
    });
  });
}
