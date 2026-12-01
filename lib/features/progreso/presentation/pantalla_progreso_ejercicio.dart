import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aimar_trainer_app/core/enrutado/rutas.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/componentes.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/navegacion.dart';
import 'package:aimar_trainer_app/core/theme/tokens.dart';
import 'package:aimar_trainer_app/features/progreso/application/controlador_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_ejercicios.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/informe/formato_informe.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/grafica_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/piezas_progreso.dart';

/// El progreso de **un** ejercicio: grafica, records de siempre y lo que se
/// hizo en cada sesion del periodo.
///
/// Se abre desde la lista de Progreso. La metrica se elige con chips y el
/// periodo con atajos; debajo de la grafica va el historial por sesion
/// ("60 × 10 · 62,5 × 8"), que es lo que de verdad se quiere consultar, en vez
/// de una columna de numeros sueltos de una sola metrica.
class PantallaProgresoEjercicio extends ConsumerStatefulWidget {
  const PantallaProgresoEjercicio({
    required this.clienteId,
    required this.ejercicioId,
    this.periodoInicial,
    this.rangoInicial,
    this.esElEntrenador = false,
    super.key,
  });

  final String clienteId;
  final String ejercicioId;

  /// El periodo de la lista, para abrir en el mismo. Sin ninguno de los dos,
  /// el de por defecto.
  final PeriodoProgreso? periodoInicial;
  final RangoFechas? rangoInicial;

  /// El entrenador lo ve desde la ficha del cliente, sin la barra del
  /// cliente.
  final bool esElEntrenador;

  @override
  ConsumerState<PantallaProgresoEjercicio> createState() =>
      _PantallaProgresoEjercicioState();
}

class _PantallaProgresoEjercicioState
    extends ConsumerState<PantallaProgresoEjercicio> {
  late PeriodoProgreso? _periodo = widget.rangoInicial == null
      ? widget.periodoInicial ?? PeriodoProgreso.porDefecto
      : null;
  late RangoFechas _rango = widget.rangoInicial ?? _periodo!.rango();
  MetricaEjercicio? _metrica;

  /// El dia cuyo punto se ha tocado en la grafica.
  DateTime? _dia;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final ejercicio = ref
        .watch(ejerciciosConRegistroProvider(widget.clienteId))
        .value
        ?.where((e) => e.ejercicioId == widget.ejercicioId)
        .firstOrNull;
    final hoy = DateTime.now();
    final delPeriodo = ref.watch(
      progresoDeEjercicioProvider(
        widget.clienteId,
        widget.ejercicioId,
        _rango.desde,
        _rango.hasta,
      ),
    );
    // Los records son de siempre, no del periodo.
    final historico = ref.watch(
      progresoDeEjercicioProvider(
        widget.clienteId,
        widget.ejercicioId,
        PeriodoProgreso.inicioDeLosTiempos,
        DateTime(hoy.year, hoy.month, hoy.day),
      ),
    );

    final metricas = ejercicio == null
        ? const <MetricaEjercicio>[]
        : MetricaEjercicio.deTipo(ejercicio.ejercicioTipo);

    final cuerpo = ListaDeProgreso(
      children: [
        SelectorDePeriodo(
          periodo: _periodo,
          rango: _rango,
          onPeriodo: (periodo) => setState(() {
            _periodo = periodo;
            _rango = periodo.rango();
            _dia = null;
          }),
          onRango: (rango) => setState(() {
            _periodo = null;
            _rango = rango;
            _dia = null;
          }),
        ),
        const SizedBox(height: 16),
        ...delPeriodo.when(
          loading: () => const [
            SizedBox(
              height: GraficaProgreso.alto,
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (error, _) => [
            Text(mensajeDeErrorProgreso(error), textAlign: TextAlign.center),
          ],
          data: (filas) {
            final metrica =
                _metrica ??
                (ejercicio == null
                    ? MetricaEjercicio.pesoMaximo
                    : metricaPrincipal(ejercicio.ejercicioTipo, filas));
            final puntos = serieDeProgreso(registros: filas, metrica: metrica);
            final diasAlFallo = {
              for (final fila in filas)
                if (fila.alFallo) _diaDe(fila.fecha),
            };
            final huecos = {
              for (final (i, punto) in puntos.indexed)
                if (diasAlFallo.contains(_diaDe(punto.fecha))) i,
            };
            return [
              if (metricas.length > 1) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final opcion in metricas)
                      ChipFiltro(
                        key: Key('metrica_${opcion.name}'),
                        etiqueta: opcion.etiqueta,
                        compacto: true,
                        activo: metrica == opcion,
                        onPulsar: () => setState(() => _metrica = opcion),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              Text(metrica.descripcion, style: textos.bodySmall),
              const SizedBox(height: 12),
              if (filas.any((fila) => fila.pesoPorLado)) ...[
                const Pastilla(texto: 'Kg por lado'),
                const SizedBox(height: 8),
              ],
              GraficaProgreso(
                puntos: puntos,
                unidad: metrica.unidad,
                seleccionado: switch (puntos.indexWhere(
                  (p) => p.fecha == _dia,
                )) {
                  < 0 => null,
                  final i => i,
                },
                // Cada punto es un dia: tocarlo enseña lo que se hizo ese dia.
                // Tocar el mismo otra vez lo cierra.
                onTocar: (i) => setState(
                  () => _dia = _dia == puntos[i].fecha ? null : puntos[i].fecha,
                ),
                huecos: huecos,
              ),
              if (huecos.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  key: const Key('leyenda_al_fallo'),
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Tokens.acento, width: 1.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('Día con series al fallo', style: textos.bodySmall),
                  ],
                ),
              ],
              if (puntos.length > 1) ...[
                const SizedBox(height: 8),
                Text(
                  diferenciaEnElRango(puntos, metrica.unidad),
                  style: textos.titleSmall,
                ),
              ],
              if (puntos.where((p) => p.fecha == _dia).firstOrNull
                  case final punto?) ...[
                const SizedBox(height: 10),
                _DiaElegido(
                  punto: punto,
                  metrica: metrica,
                  sesiones: historialPorSesion(filas)
                      .where((s) => s.fecha == punto.fecha)
                      .toList(),
                  onCerrar: () => setState(() => _dia = null),
                ),
              ] else if (puntos.length > 1) ...[
                const SizedBox(height: 4),
                Text(
                  'Toca un punto para ver lo que hiciste ese día.',
                  style: textos.bodySmall,
                ),
              ],
              const SizedBox(height: 20),
              ...historico.when(
                loading: () => const <Widget>[],
                error: (_, _) => const <Widget>[],
                data: (todas) => _records(recordsDe(todas)),
              ),
              const SizedBox(height: 20),
              Text('Sesiones del periodo', style: textos.titleMedium),
              const SizedBox(height: 8),
              if (filas.isEmpty)
                Text(
                  'Ninguna sesión con este ejercicio en el periodo.',
                  style: textos.bodySmall,
                )
              else
                for (final sesion in historialPorSesion(filas))
                  _FilaSesion(sesion: sesion),
            ];
          },
        ),
      ],
    );

    final barra = AppBar(
      title: Text(ejercicio?.ejercicioNombre ?? 'Ejercicio'),
    );
    if (widget.esElEntrenador) return Scaffold(appBar: barra, body: cuerpo);
    return PantallaCliente(
      rutaActual: Rutas.progresoCliente,
      appBar: barra,
      cuerpo: cuerpo,
    );
  }

  /// Que es el 1RM y de donde sale el de este ejercicio. Sin esto, ver un
  /// record de 83 kg el dia en que se levantaron 62,5 parece un error.
  Future<void> _explicarRm(RecordsDeEjercicio records) {
    final serie = records.serieDelRm;
    final rm = records.rmEstimado;
    final textos = Theme.of(context).textTheme;
    final formula = textos.titleSmall?.copyWith(color: Tokens.acento);
    return showDialog<void>(
      context: context,
      builder: (contexto) => AlertDialog(
        key: const Key('dialogo_1rm'),
        title: const Text('¿Qué es el 1RM estimado?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Es el peso que podrías levantar en una sola repetición, '
                'calculado a partir de una serie con más repeticiones. No es '
                'un peso que hayas levantado: por eso no coincide con el peso '
                'de ese día.',
              ),
              const SizedBox(height: 12),
              const Text('Se calcula con la fórmula de Epley:'),
              const SizedBox(height: 4),
              Text('peso × (1 + repeticiones ÷ 30)', style: formula),
              if (serie != null && rm != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Tu mejor estimación sale de la serie de '
                  '${kg(serie.peso)} kg × ${serie.repeticiones} del '
                  '${fecha(rm.fecha)}:',
                ),
                const SizedBox(height: 4),
                Text(
                  '${kg(serie.peso)} × (1 + ${serie.repeticiones} ÷ 30) '
                  '= ${kg(rm.valor)} kg',
                  key: const Key('calculo_1rm'),
                  style: formula,
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Sirve para comparar series de distinto peso y repeticiones. '
                'Es orientativo, y solo se calcula con series de 12 '
                'repeticiones o menos: con más, la fórmula sale más alta de '
                'lo real. Por eso no cuentan las series al fallo largas.',
                style: textos.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('cerrar_dialogo_1rm'),
            onPressed: () => Navigator.of(contexto).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  List<Widget> _records(RecordsDeEjercicio records) {
    final serie = records.serieDelRm;
    final filas = [
      if (records.pesoMaximo case final p?)
        ('Peso máximo', '${kg(p.valor)} kg', p.fecha, null),
      if (records.rmEstimado case final p?)
        (
          '1RM estimado',
          '${kg(p.valor)} kg',
          p.fecha,
          serie == null
              ? null
              : 'Calculado de tu serie de '
                    '${kg(serie.peso)} kg × ${serie.repeticiones}',
        ),
      if (records.masRepeticiones case final p?)
        ('Más repeticiones en una serie', kg(p.valor), p.fecha, null),
      if (records.masMinutos case final p?)
        ('Sesión más larga', '${kg(p.valor)} min', p.fecha, null),
    ];
    if (filas.isEmpty) return const [];
    final textos = Theme.of(context).textTheme;
    return [
      Text('Récords', style: textos.titleMedium),
      const SizedBox(height: 8),
      Tarjeta(
        key: const Key('records_ejercicio'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        hijo: Column(
          children: [
            for (final (etiqueta, valor, dia, detalle) in filas)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.emoji_events_outlined,
                          size: 18,
                          color: Tokens.acento,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(etiqueta, style: textos.bodyMedium),
                        ),
                        Text(valor, style: textos.titleSmall),
                        const SizedBox(width: 10),
                        Text(fecha(dia), style: textos.bodySmall),
                      ],
                    ),
                    if (etiqueta == '1RM estimado')
                      _ExplicacionRm(
                        detalle: detalle,
                        alPulsar: () => _explicarRm(records),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
  }
}

/// Lo hecho el dia del punto tocado en la grafica: el valor de la metrica y
/// sus series, como en el historial.
class _DiaElegido extends StatelessWidget {
  const _DiaElegido({
    required this.punto,
    required this.metrica,
    required this.sesiones,
    required this.onCerrar,
  });

  final PuntoProgreso punto;
  final MetricaEjercicio metrica;
  final List<SesionDeEjercicio> sesiones;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Tarjeta(
      key: const Key('dia_elegido'),
      resaltada: true,
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 10),
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(fecha(punto.fecha), style: textos.titleSmall),
              ),
              Text(
                '${metrica.etiqueta}: ${numeroCorto(punto.valor)} '
                '${metrica.unidad}',
                style: textos.bodyMedium?.copyWith(color: Tokens.acento),
              ),
              IconButton(
                key: const Key('cerrar_dia'),
                tooltip: 'Cerrar',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18),
                onPressed: onCerrar,
              ),
            ],
          ),
          for (final sesion in sesiones)
            _FilaSesion(sesion: sesion, conFecha: false),
        ],
      ),
    );
  }
}

/// "12/11/2026 · 60 × 10 · 62,5 × 8", o los minutos.
class _FilaSesion extends StatelessWidget {
  const _FilaSesion({required this.sesion, this.conFecha = true});

  final SesionDeEjercicio sesion;

  /// Sin ella dentro de la tarjeta del dia elegido, que ya la dice.
  final bool conFecha;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final porLado = sesion.series.any((s) => s.pesoPorLado);
    final contenido = sesion.minutos != null
        ? '${kg(sesion.minutos!)} min'
        : sesion.series
              .map(
                (s) => [
                  (s.pesoReal ?? 0) > 0
                      ? '${kg(s.pesoReal!)} × ${s.repeticionesRealizadas}'
                      : '× ${s.repeticionesRealizadas}',
                  if (s.alFallo) ' (al fallo)',
                ].join(),
              )
              .join('  ·  ');

    return Padding(
      key: Key(
        '${conFecha ? 'sesion' : 'sesion_del_dia'}_${soloDia(sesion.fecha)}',
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (conFecha)
            SizedBox(
              width: 92,
              child: Text(fecha(sesion.fecha), style: textos.bodySmall),
            ),
          Expanded(
            child: Text(
              porLado && sesion.minutos == null
                  ? '$contenido  (kg por lado)'
                  : contenido,
              style: textos.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Debajo del 1RM: de que serie sale y un enlace a la explicacion.
class _ExplicacionRm extends StatelessWidget {
  const _ExplicacionRm({required this.detalle, required this.alPulsar});

  final String? detalle;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(left: 28, top: 2),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          if (detalle case final texto?)
            Text(texto, key: const Key('serie_del_1rm'), style: estilo),
          InkWell(
            key: const Key('que_es_1rm'),
            onTap: alPulsar,
            borderRadius: BorderRadius.circular(Tokens.radioPastilla),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 14,
                    color: Tokens.acento,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '¿Qué es?',
                    style: estilo?.copyWith(color: Tokens.acento),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

DateTime _diaDe(DateTime fecha) => DateTime(fecha.year, fecha.month, fecha.day);
