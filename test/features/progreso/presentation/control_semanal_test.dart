import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:aimar_trainer_app/core/errores/result.dart';
import 'package:aimar_trainer_app/core/theme/tema_app.dart';
import 'package:aimar_trainer_app/features/autenticacion/data/autenticacion_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/autenticacion/domain/rol_usuario.dart';
import 'package:aimar_trainer_app/features/clientes/data/cliente_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/clientes/domain/cliente.dart';
import 'package:aimar_trainer_app/features/clientes/domain/cliente_repositorio.dart';
import 'package:aimar_trainer_app/features/clientes/domain/dia_semana.dart';
import 'package:aimar_trainer_app/features/clientes/domain/estado_cliente.dart';
import 'package:aimar_trainer_app/features/progreso/data/progreso_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/progreso/domain/datos_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/medidas.dart';
import 'package:aimar_trainer_app/features/progreso/domain/progreso_repositorio.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_control_semanal.dart';

import '../../../ayudas/sesion_falsa.dart';

class ProgresoFalso extends Mock implements ProgresoRepositorio {}

class ClientesFalso extends Mock implements ClienteRepositorio {}

class _MedidasFalsas extends Fake implements DatosRegistroMedidas {}

class _CheckinFalso extends Fake implements DatosCheckin {}

/// POR QUE ESTE TEST: con los campos rellenos no se sabia que era cada numero
/// (el nombre iba como pista dentro y desaparecia al escribir), y guardar el
/// check-in sin las horas de sueño no avisaba de nada (Daniel, 2026-12-01).
void main() {
  late ProgresoFalso progreso;
  late ClientesFalso clientes;

  setUpAll(() {
    registerFallbackValue(_MedidasFalsas());
    registerFallbackValue(_CheckinFalso());
    registerFallbackValue(DateTime(2026));
  });

  setUp(() {
    progreso = ProgresoFalso();
    clientes = ClientesFalso();
    when(() => clientes.listar()).thenAnswer(
      (_) async => Success([
        Cliente(
          id: 'c-1',
          nombre: 'Ana García',
          correo: 'ana@ejemplo.com',
          diaControlPreferido: DiaSemana.domingo,
          estado: EstadoCliente.activo,
          fechaAlta: DateTime.utc(2026),
        ),
      ]),
    );
    when(
      () => progreso.medidasDelDia(
        clienteId: any(named: 'clienteId'),
        fecha: any(named: 'fecha'),
      ),
    ).thenAnswer((_) async => const Success(null));
    when(
      () => progreso.checkinDelDia(
        clienteId: any(named: 'clienteId'),
        fecha: any(named: 'fecha'),
      ),
    ).thenAnswer((_) async => const Success(null));
    when(() => progreso.guardarMedidas(any())).thenAnswer((invocacion) async {
      final datos =
          invocacion.positionalArguments.single as DatosRegistroMedidas;
      return Success(
        RegistroMedidas(
          id: 'm-1',
          clienteId: 'c-1',
          fecha: datos.fecha,
          pesoKg: datos.pesoKg!,
        ),
      );
    });
    when(() => progreso.guardarCheckin(any())).thenAnswer((invocacion) async {
      final datos = invocacion.positionalArguments.single as DatosCheckin;
      return Success(
        CheckinRecuperacion(
          id: 'k-1',
          clienteId: 'c-1',
          fecha: datos.fecha,
          horasSueno: datos.horasSueno!,
          estres: datos.estres,
          agujetas: datos.agujetas,
          fatiga: datos.fatiga,
        ),
      );
    });
  });

  Future<void> montar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final contenedor = await conSesionAbierta(
      ProviderContainer(
        overrides: [
          autenticacionRepositorioProvider.overrideWithValue(
            AutenticacionDeMentira(rol: RolUsuario.cliente, id: 'c-1'),
          ),
          progresoRepositorioProvider.overrideWithValue(progreso),
          clienteRepositorioProvider.overrideWithValue(clientes),
        ],
      ),
    );
    addTearDown(contenedor.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: contenedor,
        child: MaterialApp(
          theme: TemaApp.oscuro(),
          home: const PantallaControlSemanal(clienteId: 'c-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> irAlCheckin(WidgetTester tester) async {
    await tester.enterText(find.byKey(const Key('medida_peso')), '80');
    await tester.tap(find.byKey(const Key('boton_guardar_medidas')));
    await tester.pumpAndSettle();
  }

  testWidgets('cada medida dice qué es encima del campo, aunque esté '
      'rellena', (tester) async {
    await montar(tester);

    await tester.enterText(find.byKey(const Key('medida_peso')), '80');
    await tester.enterText(find.byKey(const Key('medida_cintura')), '82');
    await tester.pump();

    expect(find.text('Peso (kg)'), findsOneWidget);
    expect(find.text('Cintura (cm)'), findsOneWidget);
    // La pista es un ejemplo del dato, no el nombre.
    expect(find.text('Ej.: 34'), findsOneWidget);
  });

  testWidgets('el check-in nombra sus campos, con ñ y con el paréntesis', (
    tester,
  ) async {
    await montar(tester);
    await irAlCheckin(tester);

    expect(find.text('Horas de sueño (media de la semana)'), findsOneWidget);
    expect(find.text('Notas (opcional)'), findsOneWidget);
    expect(find.text('Ej.: 7,5'), findsOneWidget);
  });

  testWidgets('sin horas de sueño, avisa y no guarda', (tester) async {
    await montar(tester);
    await irAlCheckin(tester);

    await tester.tap(find.byKey(const Key('boton_guardar_checkin')));
    await tester.pumpAndSettle();

    expect(
      find.text('Indica cuántas horas dormiste de media.'),
      findsOneWidget,
    );
    verifyNever(() => progreso.guardarCheckin(any()));
  });

  testWidgets('con las horas puestas, guarda y lo confirma', (tester) async {
    await montar(tester);
    await irAlCheckin(tester);

    await tester.enterText(find.byKey(const Key('campo_horas_sueno')), '7,5');
    await tester.tap(find.byKey(const Key('boton_guardar_checkin')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Check-in guardado correctamente'), findsOneWidget);
    final datos =
        verify(() => progreso.guardarCheckin(captureAny())).captured.single
            as DatosCheckin;
    expect(datos.horasSueno, 7.5);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  // Daniel (2026-12-01): las letras pasaban sin avisar y no se guardaban, y un
  // valor fuera de rango salia como un aviso general abajo del todo.
  group('errores por campo', () {
    String? errorDe(WidgetTester tester, String clave) =>
        tester.widget<TextField>(find.byKey(Key(clave))).decoration?.errorText;

    Future<void> continuar(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('boton_guardar_medidas')));
      await tester.pumpAndSettle();
    }

    testWidgets('las letras ni se escriben', (tester) async {
      await montar(tester);

      await tester.enterText(find.byKey(const Key('medida_pecho')), '9a8b');

      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medida_pecho')))
            .controller!
            .text,
        '98',
      );
    });

    testWidgets('todos los errores a la vez, cada uno en su campo', (
      tester,
    ) async {
      await montar(tester);

      // Sin peso, y un pecho que no es un numero.
      await tester.enterText(find.byKey(const Key('medida_pecho')), '9..8');
      await continuar(tester);

      expect(errorDe(tester, 'medida_peso'), 'Indica tu peso.');
      expect(errorDe(tester, 'medida_pecho'), contains('solo un número'));
      expect(errorDe(tester, 'medida_cintura'), isNull);
      verifyNever(() => progreso.guardarMedidas(any()));
    });

    testWidgets('fuera de rango, en su campo y sin guardar', (tester) async {
      await montar(tester);

      await tester.enterText(find.byKey(const Key('medida_peso')), '1000');
      await tester.enterText(find.byKey(const Key('medida_cintura')), '1200');
      await continuar(tester);

      expect(errorDe(tester, 'medida_peso'), 'Como mucho 999,99 kg.');
      expect(errorDe(tester, 'medida_cintura'), 'Como mucho 999,99 cm.');
      verifyNever(() => progreso.guardarMedidas(any()));
    });

    testWidgets('al corregir un campo, su error se va', (tester) async {
      await montar(tester);
      await continuar(tester);
      expect(errorDe(tester, 'medida_peso'), isNotNull);

      await tester.enterText(find.byKey(const Key('medida_peso')), '8');
      await tester.pump();

      expect(errorDe(tester, 'medida_peso'), isNull);
    });

    testWidgets('las horas de sueño, también en su campo', (tester) async {
      await montar(tester);
      await irAlCheckin(tester);

      await tester.enterText(
        find.byKey(const Key('campo_horas_sueno')),
        '1000',
      );
      await tester.tap(find.byKey(const Key('boton_guardar_checkin')));
      await tester.pumpAndSettle();
      expect(
        errorDe(tester, 'campo_horas_sueno'),
        'Revisa las horas: como mucho 999,9.',
      );

      await tester.enterText(
        find.byKey(const Key('campo_horas_sueno')),
        '7..5',
      );
      await tester.tap(find.byKey(const Key('boton_guardar_checkin')));
      await tester.pumpAndSettle();
      expect(errorDe(tester, 'campo_horas_sueno'), contains('solo un número'));
      verifyNever(() => progreso.guardarCheckin(any()));
    });
  });

  testWidgets('las medidas van en columnas, no una por fila', (tester) async {
    await montar(tester);

    double fila(String clave) =>
        tester.getTopLeft(find.byKey(Key('medida_$clave'))).dy;

    expect(fila('pecho'), fila('peso'));
    expect(
      tester.getSize(find.byKey(const Key('medida_peso'))).width,
      lessThan(450),
    );

    // En un movil, dos columnas: la fila sigue cuadrada.
    tester.view.physicalSize = const Size(380, 2200);
    await tester.pumpAndSettle();
    expect(fila('pecho'), fila('peso'));
    expect(fila('cintura'), greaterThan(fila('peso')));
  });
}
