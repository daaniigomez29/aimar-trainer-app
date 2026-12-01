import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aimar_trainer_app/core/presentacion/widgets/componentes.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/celebracion.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/confirmacion_guardado.dart';

/// POR QUE ESTE TEST: al guardar el check-in solo salia un aviso pequeño
/// abajo, y el cliente creia que no se habia guardado nada (Daniel,
/// 2026-12-01). La confirmacion tiene que verse en el centro, y no estorbar:
/// se va sola o con un toque.
void main() {
  Future<void> montar(WidgetTester tester, {bool sinAnimaciones = false}) =>
      tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData.fromView(tester.view)
              .copyWith(disableAnimations: sinAnimaciones),
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => mostrarGuardadoConExito(
                    context,
                    texto: 'Check-in guardado correctamente',
                  ),
                  child: const Text('guardar'),
                ),
              ),
            ),
          ),
        ),
      );

  double progresoDelCheck(WidgetTester tester) =>
      tester.widget<CheckDibujado>(find.byType(CheckDibujado)).progreso.value;

  testWidgets('aparece en el centro con el check y el texto', (tester) async {
    await montar(tester);

    await tester.tap(find.text('guardar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('confirmacion_guardado')), findsOneWidget);
    expect(find.text('Check-in guardado correctamente'), findsOneWidget);
    // El check se esta dibujando.
    expect(progresoDelCheck(tester), greaterThan(0));
    expect(progresoDelCheck(tester), lessThan(1));
    final centro = tester.getCenter(
      find.byKey(const Key('confirmacion_guardado')),
    );
    final pantalla = tester.getCenter(find.byType(Scaffold));
    expect(centro.dx, closeTo(pantalla.dx, 1));
    expect(centro.dy, closeTo(pantalla.dy, 1));

    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('se va sola', (tester) async {
    await montar(tester);

    await tester.tap(find.text('guardar'));
    await tester.pump();
    await tester.pump(duracionConfirmacion + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('confirmacion_guardado')), findsNothing);
  });

  testWidgets('un toque la cierra antes', (tester) async {
    await montar(tester);

    await tester.tap(find.text('guardar'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('confirmacion_guardado')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('confirmacion_guardado')), findsNothing);
    // El temporizador no cierra otra cosa al vencer.
    await tester.pump(duracionConfirmacion);
    expect(find.text('guardar'), findsOneWidget);
  });

  testWidgets('con "reducir movimiento", el check sale ya dibujado', (
    tester,
  ) async {
    await montar(tester, sinAnimaciones: true);

    await tester.tap(find.text('guardar'));
    await tester.pump();

    expect(progresoDelCheck(tester), 1);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('el botón grande va sin flecha ni check', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BotonCta(etiqueta: 'Continuar', onPulsar: () {}),
        ),
      ),
    );

    expect(find.text('Continuar'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(BotonCta), matching: find.byType(Icon)),
      findsNothing,
    );
  });
}
