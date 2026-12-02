import 'package:flutter/material.dart';

import 'package:aimar_trainer_app/core/theme/tokens.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_ejercicios.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/informe/formato_informe.dart';

/// Piezas que comparten la lista de Progreso y el detalle de un ejercicio.

/// El periodo que se esta viendo, en un boton discreto que abre un menu con
/// los periodos rapidos y "Elegir fechas…".
///
/// Antes eran seis chips y una linea con las fechas: una fila entera para algo
/// que se cambia poco, con el mismo peso que los filtros, y la pantalla se
/// veia saturada (Daniel, 2026-12-01).
class SelectorDePeriodo extends StatelessWidget {
  const SelectorDePeriodo({
    required this.periodo,
    required this.rango,
    required this.onPeriodo,
    required this.onRango,
    super.key,
  });

  /// `null` si el rango se eligio a mano.
  final PeriodoProgreso? periodo;
  final RangoFechas rango;
  final ValueChanged<PeriodoProgreso> onPeriodo;
  final ValueChanged<RangoFechas> onRango;

  /// Lo que dice el boton: "Últimos 3 meses", "Todo el histórico" o las fechas
  /// elegidas a mano.
  static String textoDe(PeriodoProgreso? periodo, RangoFechas rango) =>
      switch (periodo) {
        PeriodoProgreso.unMes => 'Último mes',
        PeriodoProgreso.tresMeses => 'Últimos 3 meses',
        PeriodoProgreso.seisMeses => 'Últimos 6 meses',
        PeriodoProgreso.unAnio => 'Último año',
        PeriodoProgreso.todo => 'Todo el histórico',
        null => '${fecha(rango.desde)} – ${fecha(rango.hasta)}',
      };

  Future<void> _elegirFechas(BuildContext context) async {
    final hoy = DateTime.now();
    final elegido = await showDateRangePicker(
      context: context,
      firstDate: DateTime(hoy.year - 5),
      lastDate: hoy,
      initialDateRange: DateTimeRange(
        start: rango.desde.isBefore(DateTime(hoy.year - 5))
            ? DateTime(hoy.year - 5)
            : rango.desde,
        end: rango.hasta,
      ),
      helpText: 'Periodo',
    );
    if (elegido != null) {
      onRango(RangoFechas(desde: elegido.start, hasta: elegido.end));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    Widget opcion(String texto, {required bool activa, IconData? icono}) => Row(
      children: [
        Expanded(child: Text(texto)),
        if (activa)
          const Icon(Icons.check, size: 18, color: Tokens.acento)
        else if (icono != null)
          Icon(icono, size: 18, color: Tokens.textoSuave),
      ],
    );

    return Align(
      alignment: Alignment.centerLeft,
      child: PopupMenuButton<Object>(
        key: const Key('selector_periodo'),
        tooltip: 'Cambiar el periodo',
        position: PopupMenuPosition.under,
        // "Elegir fechas…" no puede valer `null`: para el menu, `null` es
        // "se cerro sin elegir" y no llama a `onSelected` (Daniel,
        // 2026-12-01: el boton no hacia nada).
        onSelected: (elegido) => switch (elegido) {
          final PeriodoProgreso periodo => onPeriodo(periodo),
          _ => _elegirFechas(context),
        },
        itemBuilder: (_) => [
          for (final opcionPeriodo in PeriodoProgreso.values)
            PopupMenuItem(
              key: Key('periodo_${opcionPeriodo.codigo}'),
              value: opcionPeriodo,
              child: opcion(
                textoDe(opcionPeriodo, rango),
                activa: periodo == opcionPeriodo,
              ),
            ),
          const PopupMenuDivider(),
          PopupMenuItem(
            key: const Key('periodo_fechas'),
            value: _opcionFechas,
            child: opcion(
              'Elegir fechas…',
              activa: periodo == null,
              icono: Icons.date_range,
            ),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: Tokens.textoSuave,
              ),
              const SizedBox(width: 8),
              Text(
                textoDe(periodo, rango),
                key: const Key('texto_periodo'),
                style: textos.titleSmall,
              ),
              const Icon(Icons.arrow_drop_down, color: Tokens.textoSuave),
            ],
          ),
        ),
      ),
    );
  }
}

/// El valor de "Elegir fechas…" en el menu del periodo.
const _opcionFechas = 'fechas';

/// El ancho maximo del contenido de Progreso. En un monitor ancho, estirado a
/// todo el ancho, el nombre de un ejercicio y su tendencia quedaban en los dos
/// extremos de la pantalla (Daniel, 2026-12-01).
const double anchoMaximoProgreso = 1100;

/// Un `ListView` con el contenido centrado y como mucho [anchoMaximoProgreso]
/// de ancho; en un movil, el margen de siempre. Lo usan la lista y el detalle.
class ListaDeProgreso extends StatelessWidget {
  const ListaDeProgreso({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, restricciones) {
      final sobrante = restricciones.maxWidth - anchoMaximoProgreso;
      return ListView(
        padding: EdgeInsets.symmetric(
          horizontal: sobrante / 2 > 16 ? sobrante / 2 : 16,
          vertical: 16,
        ),
        children: children,
      );
    },
  );
}

/// Una linea pequeña con la tendencia de [puntos], para las tarjetas.
class Minigrafica extends StatelessWidget {
  const Minigrafica({
    required this.puntos,
    this.ancho = 64,
    this.alto = 28,
    super.key,
  });

  final List<PuntoProgreso> puntos;
  final double ancho;
  final double alto;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: ancho,
    height: alto,
    child: CustomPaint(painter: _PintorMinigrafica(puntos)),
  );
}

class _PintorMinigrafica extends CustomPainter {
  _PintorMinigrafica(this.puntos);

  final List<PuntoProgreso> puntos;

  @override
  void paint(Canvas canvas, Size size) {
    if (puntos.length < 2) return;
    final valores = puntos.map((p) => p.valor).toList();
    final minimo = valores.reduce((a, b) => a < b ? a : b);
    final maximo = valores.reduce((a, b) => a > b ? a : b);
    final alto = maximo - minimo;
    Offset punto(int i) => Offset(
      size.width * i / (puntos.length - 1),
      // Plano en el centro si no varia: una linea plana tambien dice algo.
      alto == 0
          ? size.height / 2
          : size.height - 2 - (valores[i] - minimo) / alto * (size.height - 4),
    );

    final linea = Path()..moveTo(punto(0).dx, punto(0).dy);
    for (var i = 1; i < puntos.length; i++) {
      linea.lineTo(punto(i).dx, punto(i).dy);
    }
    canvas
      ..drawPath(
        linea,
        Paint()
          ..color = Tokens.acento
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawCircle(
        punto(puntos.length - 1),
        2.6,
        Paint()..color = Tokens.acento,
      );
  }

  @override
  bool shouldRepaint(_PintorMinigrafica viejo) => viejo.puntos != puntos;
}

/// "+12 %" en verde, "-5 %" en rojo, "=" en gris; nada si no hay cambio que
/// calcular.
class CambioPorcentual extends StatelessWidget {
  const CambioPorcentual({required this.cambio, super.key});

  final double? cambio;

  @override
  Widget build(BuildContext context) {
    final valor = cambio;
    if (valor == null) return const SizedBox.shrink();
    final redondeado = valor.round();
    final (texto, color) = switch (redondeado) {
      > 0 => ('+$redondeado %', Tokens.exito),
      < 0 => ('$redondeado %', Tokens.peligro),
      _ => ('=', Tokens.textoSuave),
    };
    return Text(
      texto,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
    );
  }
}

/// "hoy", "ayer", "hace 3 días" o la fecha, segun lo lejos que quede.
String haceCuanto(DateTime dia, {DateTime? hoy}) {
  final ahora = hoy ?? DateTime.now();
  final dias = DateTime.utc(
    ahora.year,
    ahora.month,
    ahora.day,
  ).difference(DateTime.utc(dia.year, dia.month, dia.day)).inDays;
  return switch (dias) {
    <= 0 => 'hoy',
    1 => 'ayer',
    < 7 => 'hace $dias días',
    _ => fecha(dia),
  };
}

/// "62,5 kg × 8", "× 12" sin peso, o "25 min".
String textoDeLaMejor(MejorDeLaSesion mejor) {
  if (mejor.minutos case final minutos?) return '${kg(minutos)} min';
  final reps = mejor.repeticiones ?? 0;
  final peso = mejor.peso;
  if (peso == null || peso == 0) return '× $reps';
  return '${kg(peso)} kg${mejor.pesoPorLado ? '/lado' : ''} × $reps';
}
