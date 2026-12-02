import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';

/// Grafica de linea de una metrica a lo largo del tiempo (CU-21).
///
/// Pintada a mano con `CustomPainter` en lugar de con una libreria de graficas:
/// aqui solo hace falta una linea con sus puntos, y no compensa meter una
/// dependencia nueva en el proyecto por eso.
///
/// La linea **se dibuja de izquierda a derecha** al aparecer y cada vez que
/// cambian sus puntos (otra metrica, otra medida, otro periodo); no al tocar un
/// punto. Sin animaciones del sistema, sale entera.
class GraficaProgreso extends StatefulWidget {
  const GraficaProgreso({
    required this.puntos,
    required this.unidad,
    this.seleccionado,
    this.onTocar,
    this.huecos = const {},
    super.key,
  });

  final List<PuntoProgreso> puntos;
  final String unidad;

  /// Los puntos (por indice) que se pintan huecos: los dias con alguna serie
  /// al fallo. Cuentan igual, pero un pico de volumen o de repeticiones ese
  /// dia tiene explicacion, y asi se ve (Daniel, 2026-12-01).
  final Set<int> huecos;

  /// El punto marcado (indice en [puntos]), si lo hay.
  final int? seleccionado;

  /// Con el, los puntos se pueden tocar: avisa del indice del mas cercano al
  /// toque. Cada punto es un dia, y la pantalla enseña lo que se hizo en el.
  final ValueChanged<int>? onTocar;

  static const double alto = 220;

  /// Lo que tarda en dibujarse la linea entera.
  static const duracionTrazo = Duration(milliseconds: 900);

  /// El punto mas cercano en horizontal a [dx], en una grafica de [ancho] con
  /// [cuantos] puntos. Se reparten por orden, no por fecha.
  static int indiceMasCercano(double dx, double ancho, int cuantos) {
    if (cuantos < 2) return 0;
    const izquierda = PintorGrafica.margenIzquierdo;
    final derecha = ancho - PintorGrafica.margenDerecho;
    final fraccion = ((dx - izquierda) / (derecha - izquierda)).clamp(0.0, 1.0);
    return (fraccion * (cuantos - 1)).round();
  }

  @override
  State<GraficaProgreso> createState() => _GraficaProgresoState();
}

class _GraficaProgresoState extends State<GraficaProgreso>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controlador = AnimationController(
    vsync: this,
    duration: GraficaProgreso.duracionTrazo,
  );
  late final Animation<double> _trazo = CurvedAnimation(
    parent: _controlador,
    curve: Curves.easeOutCubic,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controlador.isDismissed) _dibujar();
  }

  @override
  void didUpdateWidget(GraficaProgreso anterior) {
    super.didUpdateWidget(anterior);
    // Las listas se crean de nuevo en cada repintado de la pantalla: se
    // comparan por su contenido, o tocar un punto volveria a dibujarla.
    if (!_mismosPuntos(anterior.puntos, widget.puntos)) _dibujar();
  }

  void _dibujar() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controlador.value = 1;
    } else {
      _controlador.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final puntos = widget.puntos;
    final unidad = widget.unidad;
    const alto = GraficaProgreso.alto;
    final esquema = Theme.of(context).colorScheme;
    final textos = Theme.of(context).textTheme;

    if (puntos.isEmpty) {
      return SizedBox(
        height: alto,
        child: Center(
          child: Text(
            'No hay datos en ese rango de fechas.',
            style: textos.bodyMedium,
          ),
        ),
      );
    }

    // Un solo punto no dibuja una linea, pero el dato sigue siendo util.
    if (puntos.length == 1) {
      return SizedBox(
        height: alto,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_numero(puntos.first.valor)} $unidad',
                style: textos.headlineMedium,
              ),
              Text(_comoFecha(puntos.first.fecha), style: textos.bodySmall),
              const SizedBox(height: 8),
              Text(
                'Con un solo registro todavía no hay evolución que dibujar.',
                style: textos.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: alto,
      child: LayoutBuilder(
        builder: (context, restricciones) {
          final grafica = CustomPaint(
            size: Size(restricciones.maxWidth, alto),
            painter: PintorGrafica(
              trazo: _trazo,
              puntos: puntos,
              unidad: unidad,
              colorLinea: esquema.primary,
              colorEje: esquema.outlineVariant,
              colorTexto: esquema.onSurfaceVariant,
              estiloTexto: textos.labelSmall ?? const TextStyle(fontSize: 11),
              seleccionado: widget.seleccionado,
              huecos: widget.huecos,
              colorFondo: Theme.of(context).scaffoldBackgroundColor,
            ),
          );
          final alTocar = widget.onTocar;
          if (alTocar == null) return grafica;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const Key('grafica_tocable'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (toque) => alTocar(
                GraficaProgreso.indiceMasCercano(
                  toque.localPosition.dx,
                  restricciones.maxWidth,
                  puntos.length,
                ),
              ),
              child: grafica,
            ),
          );
        },
      ),
    );
  }
}

/// Publico solo para que los tests lean [trazo].
class PintorGrafica extends CustomPainter {
  PintorGrafica({
    required this.trazo,
    required this.puntos,
    required this.unidad,
    required this.colorLinea,
    required this.colorEje,
    required this.colorTexto,
    required this.estiloTexto,
    this.seleccionado,
    this.huecos = const {},
    this.colorFondo = Colors.black,
  }) : super(repaint: trazo);

  final Set<int> huecos;
  final Color colorFondo;

  /// Cuanto de la linea esta dibujado, de 0 a 1.
  final Animation<double> trazo;
  final int? seleccionado;
  final List<PuntoProgreso> puntos;
  final String unidad;
  final Color colorLinea;
  final Color colorEje;
  final Color colorTexto;
  final TextStyle estiloTexto;

  /// Hueco para las etiquetas: a la izquierda los valores, abajo las fechas.
  static const double margenIzquierdo = 48;
  static const double margenInferior = 24;
  static const double margenSuperior = 12;
  static const double margenDerecho = 8;

  @override
  void paint(Canvas lienzo, Size tamano) {
    final valores = puntos.map((p) => p.valor).toList();
    var minimo = valores.reduce((a, b) => a < b ? a : b);
    var maximo = valores.reduce((a, b) => a > b ? a : b);
    // Si todos los valores son iguales la escala seria de altura cero: se abre un
    // poco para que la linea quede centrada en vez de pegada a un borde.
    if (minimo == maximo) {
      minimo = minimo - 1;
      maximo = maximo + 1;
    }

    final izquierda = margenIzquierdo;
    final derecha = tamano.width - margenDerecho;
    final arriba = margenSuperior;
    final abajo = tamano.height - margenInferior;

    final ejes = Paint()
      ..color = colorEje
      ..strokeWidth = 1;
    lienzo
      ..drawLine(Offset(izquierda, abajo), Offset(derecha, abajo), ejes)
      ..drawLine(Offset(izquierda, arriba), Offset(izquierda, abajo), ejes);

    double x(int indice) =>
        izquierda +
        (derecha - izquierda) *
            (indice / (puntos.length - 1).clamp(1, 1 << 30));
    double y(double valor) =>
        abajo - (abajo - arriba) * ((valor - minimo) / (maximo - minimo));

    // Lo que va por delante del trazo no se pinta todavia. Con algo de margen
    // a cada lado para que los puntos de los extremos salgan enteros.
    lienzo
      ..save()
      ..clipRect(
        Rect.fromLTRB(
          0,
          0,
          izquierda + 8 + (derecha - izquierda) * trazo.value,
          tamano.height,
        ),
      );

    // Linea entre puntos consecutivos.
    final pincel = Paint()
      ..color = colorLinea
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final camino = Path()..moveTo(x(0), y(puntos.first.valor));
    for (var i = 1; i < puntos.length; i++) {
      camino.lineTo(x(i), y(puntos[i].valor));
    }
    lienzo.drawPath(camino, pincel);

    final relleno = Paint()..color = colorLinea;
    final borde = Paint()
      ..color = colorLinea
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final fondo = Paint()..color = colorFondo;
    for (var i = 0; i < puntos.length; i++) {
      final centro = Offset(x(i), y(puntos[i].valor));
      if (huecos.contains(i)) {
        lienzo
          ..drawCircle(centro, 4, fondo)
          ..drawCircle(centro, 4, borde);
      } else {
        lienzo.drawCircle(centro, 3.5, relleno);
      }
    }

    // El punto elegido: una guia vertical hasta el eje y un anillo.
    if (seleccionado case final i? when i >= 0 && i < puntos.length) {
      final centro = Offset(x(i), y(puntos[i].valor));
      lienzo
        ..drawLine(
          Offset(centro.dx, arriba),
          Offset(centro.dx, abajo),
          Paint()
            ..color = colorLinea.withValues(alpha: 0.35)
            ..strokeWidth = 1,
        )
        ..drawCircle(
          centro,
          7,
          Paint()..color = colorLinea.withValues(alpha: 0.25),
        )
        ..drawCircle(centro, 5, relleno);
    }
    lienzo.restore();

    _texto(lienzo, '${_numero(maximo)} $unidad', Offset(0, arriba - 4));
    _texto(lienzo, '${_numero(minimo)} $unidad', Offset(0, abajo - 8));
    _texto(
      lienzo,
      _comoFecha(puntos.first.fecha),
      Offset(izquierda, abajo + 6),
    );
    _texto(
      lienzo,
      _comoFecha(puntos.last.fecha),
      Offset(derecha - 44, abajo + 6),
    );
  }

  void _texto(Canvas lienzo, String contenido, Offset donde) {
    final pintor = TextPainter(
      text: TextSpan(
        text: contenido,
        style: estiloTexto.copyWith(color: colorTexto),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    pintor.paint(lienzo, donde);
  }

  @override
  bool shouldRepaint(PintorGrafica anterior) =>
      anterior.trazo != trazo ||
      anterior.puntos != puntos ||
      anterior.unidad != unidad ||
      anterior.colorLinea != colorLinea ||
      anterior.seleccionado != seleccionado ||
      !setEquals(anterior.huecos, huecos);
}

String _numero(double valor) => valor == valor.roundToDouble()
    ? valor.toStringAsFixed(0)
    : valor.toStringAsFixed(1);

String _comoFecha(DateTime fecha) =>
    '${fecha.day.toString().padLeft(2, '0')}/'
    '${fecha.month.toString().padLeft(2, '0')}';

bool _mismosPuntos(List<PuntoProgreso> a, List<PuntoProgreso> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].fecha != b[i].fecha || a[i].valor != b[i].valor) return false;
  }
  return true;
}
