import 'dart:async';

import 'package:flutter/material.dart';

import 'package:aimar_trainer_app/core/theme/tokens.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/celebracion.dart';

/// Cuanto se queda a la vista antes de irse sola.
const Duration duracionConfirmacion = Duration(milliseconds: 1800);

/// Confirmacion en el centro de la pantalla: un check verde que se dibuja y
/// [texto] debajo. Se va sola a los ~2 s, o antes con un toque.
///
/// POR QUE: al guardar el check-in solo salia un aviso pequeño abajo, y el
/// cliente creia que el boton no habia hecho nada. Lo que se acaba de guardar
/// tiene que verse donde se esta mirando.
Future<void> mostrarGuardadoConExito(
  BuildContext context, {
  required String texto,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Cerrar',
  barrierColor: Colors.black54,
  transitionDuration: const Duration(milliseconds: 200),
  pageBuilder: (contexto, _, _) => _ConfirmacionGuardado(texto: texto),
  transitionBuilder: (contexto, animacion, _, hijo) => FadeTransition(
    opacity: animacion,
    child: ScaleTransition(
      scale: Tween(
        begin: 0.92,
        end: 1.0,
      ).animate(CurvedAnimation(parent: animacion, curve: Curves.easeOutCubic)),
      child: hijo,
    ),
  ),
);

class _ConfirmacionGuardado extends StatefulWidget {
  const _ConfirmacionGuardado({required this.texto});

  final String texto;

  @override
  State<_ConfirmacionGuardado> createState() => _ConfirmacionGuardadoState();
}

class _ConfirmacionGuardadoState extends State<_ConfirmacionGuardado>
    with SingleTickerProviderStateMixin {
  late final AnimationController _check = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );
  Timer? _cierre;
  bool _empezada = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_empezada) return;
    _empezada = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _check.value = 1;
    } else {
      _check.forward();
    }
    _cierre = Timer(duracionConfirmacion, _cerrar);
  }

  void _cerrar() {
    if (!mounted) return;
    final ruta = ModalRoute.of(context);
    // Solo si sigue encima: un toque puede haberla cerrado ya.
    if (ruta != null && ruta.isCurrent) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _cierre?.cancel();
    _check.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _cerrar,
      child: Center(
        child: Material(
          key: const Key('confirmacion_guardado'),
          color: Tokens.superficie,
          borderRadius: BorderRadius.circular(Tokens.radioTarjeta),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckDibujado(progreso: _check, lado: 88),
                const SizedBox(height: 16),
                Text(
                  widget.texto,
                  textAlign: TextAlign.center,
                  style: textos.titleMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
