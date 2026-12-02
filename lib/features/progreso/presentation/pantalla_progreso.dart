import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:aimar_trainer_app/core/presentacion/widgets/componentes.dart';
import 'package:aimar_trainer_app/core/enrutado/rutas.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/navegacion.dart';
import 'package:aimar_trainer_app/core/theme/tokens.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/application/controlador_biblioteca.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/ejercicio.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/grupo_muscular.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/tipo_ejercicio.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/presentation/widgets/miniatura_ejercicio.dart';
import 'package:aimar_trainer_app/features/progreso/application/controlador_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_ejercicios.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_medidas.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_periodo.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/informe/formato_informe.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/grafica_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/piezas_progreso.dart';

/// Consulta de progreso (CU-21).
///
/// La misma pantalla para el cliente (lo suyo) y para el entrenador (lo de un
/// cliente concreto): cambia el `clienteId` y poco mas, porque quien puede ver que
/// lo decide RLS y no esta pantalla.
///
/// Los ejercicios se ven en una **lista con buscador, filtros y orden**, cada
/// uno con su ultima vez y su tendencia; al tocar uno se abre su detalle.
/// Antes se elegian en un desplegable sin buscador, solo con el nombre, y con
/// meses entrenando encontrar uno era un martirio.
class PantallaProgreso extends ConsumerStatefulWidget {
  const PantallaProgreso({required this.clienteId, this.titulo, super.key});

  final String clienteId;

  /// Nombre del cliente cuando lo mira el entrenador; `null` si es el propio
  /// cliente mirando lo suyo.
  final String? titulo;

  @override
  ConsumerState<PantallaProgreso> createState() => _PantallaProgresoState();
}

/// De donde salen los datos de la grafica.
enum _Origen {
  ejercicio,
  cuerpo;

  String get etiqueta => switch (this) {
    _Origen.ejercicio => 'Ejercicios',
    _Origen.cuerpo => 'Medidas corporales',
  };
}

class _PantallaProgresoState extends ConsumerState<PantallaProgreso> {
  _Origen _origen = _Origen.ejercicio;

  /// `null` hasta que se toca una tarjeta: entonces vale la primera que haya.
  MetricaCorporal? _metricaCorporal;

  /// El registro marcado en la grafica de la medida, por su posicion.
  int? _puntoMedida;

  /// `null` si el rango se eligio a mano.
  PeriodoProgreso? _periodo = PeriodoProgreso.porDefecto;
  RangoFechas _rango = PeriodoProgreso.porDefecto.rango();

  final _busqueda = TextEditingController();
  TipoEjercicio? _tipo;
  GrupoMuscular? _grupo;
  OrdenProgreso _orden = OrdenProgreso.recientes;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  /// El detalle de un ejercicio, en el mismo periodo que se esta viendo.
  void _abrir(String ejercicioId) {
    final base = widget.titulo == null
        ? Rutas.progresoEjercicioCliente(ejercicioId)
        : Rutas.progresoEjercicioDeCliente(widget.clienteId, ejercicioId);
    context.go(
      Uri(
        path: base,
        queryParameters: {
          if (_periodo case final periodo?)
            Rutas.paramPeriodo: periodo.codigo
          else ...{
            Rutas.paramDesde: soloDia(_rango.desde),
            Rutas.paramHasta: soloDia(_rango.hasta),
          },
          // El titulo de la lista del entrenador viaja en la URL: sin el,
          // al volver se quedaria sin el nombre del cliente.
          'nombre': ?widget.titulo,
        },
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    final barra = AppBar(
      title: const Text('Progreso'),
      bottom: widget.titulo == null
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(28),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(widget.titulo!),
              ),
            ),
    );

    final cuerpo = ListaDeProgreso(
      children: [
        // En escritorio, a todo el ancho, cada pestaña media medio metro.
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_Origen>(
                segments: [
                  for (final origen in _Origen.values)
                    ButtonSegment(value: origen, label: Text(origen.etiqueta)),
                ],
                selected: {_origen},
                onSelectionChanged: (seleccion) =>
                    setState(() => _origen = seleccion.first),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SelectorDePeriodo(
          periodo: _periodo,
          rango: _rango,
          onPeriodo: (periodo) => setState(() {
            _periodo = periodo;
            _rango = periodo.rango();
            _puntoMedida = null;
          }),
          onRango: (rango) => setState(() {
            _periodo = null;
            _rango = rango;
            _puntoMedida = null;
          }),
        ),
        const SizedBox(height: 8),
        if (_origen == _Origen.ejercicio) ...[
          ..._listaDeEjercicios(),
          const SizedBox(height: 24),
          Text(
            'Las fechas son las de la sesión, no las del momento en que se '
            'anotó el resultado.',
            style: textos.bodySmall,
          ),
        ] else
          ..._medidasCorporales(),
      ],
    );

    // Con `titulo` es el entrenador mirando a un cliente: llega empujada desde
    // la ficha y vuelve con la flecha, sin barra. Sin `titulo` es el cliente en
    // su propia pestana, y ahi la barra tiene que estar.
    if (widget.titulo != null) {
      return Scaffold(appBar: barra, body: cuerpo);
    }
    return PantallaCliente(
      rutaActual: Rutas.progresoCliente,
      appBar: barra,
      cuerpo: cuerpo,
    );
  }

  List<Widget> _listaDeEjercicios() {
    final textos = Theme.of(context).textTheme;
    final ejercicios = ref.watch(
      ejerciciosConRegistroProvider(widget.clienteId),
    );
    final filas = ref.watch(
      progresoEnRangoProvider(widget.clienteId, _rango.desde, _rango.hasta),
    );
    // De la biblioteca, solo para la miniatura y el grupo muscular: si no
    // carga, la lista sale igual, sin ellos.
    final fichas = {
      for (final ejercicio
          in ref.watch(bibliotecaEjerciciosProvider).value ?? <Ejercicio>[])
        ejercicio.id: ejercicio,
    };

    return switch ((ejercicios, filas)) {
      (AsyncError(:final error), _) || (_, AsyncError(:final error)) => [
        Text(mensajeDeErrorProgreso(error), textAlign: TextAlign.center),
      ],
      (AsyncData(value: final lista), AsyncData(value: final registros)) =>
        lista.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    widget.titulo == null
                        ? 'Todavía no has registrado el resultado de ningún '
                              'ejercicio.'
                        : 'Este cliente todavía no ha registrado ningún '
                              'resultado.',
                    textAlign: TextAlign.center,
                    style: textos.bodyMedium,
                  ),
                ),
              ]
            : () {
                final resumenes = resumirEjercicios(
                  ejercicios: lista,
                  filas: registros,
                );
                return [
                  _ResumenDelPeriodo(
                    resumen: resumirPeriodo(
                      filas: registros,
                      resumenes: resumenes,
                      rango: _rango,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._lista(resumenes, fichas),
                ];
              }(),
      _ => [const Center(child: CircularProgressIndicator())],
    };
  }

  /// Tipo, grupo muscular y orden, en una hoja desde abajo. Estaban a la vista
  /// en tres filas de chips que casi nunca se tocan y saturaban la pantalla
  /// (Daniel, 2026-12-01). Se aplican al momento, sin boton de aceptar.
  Future<void> _abrirFiltros(
    List<TipoEjercicio> tipos,
    List<GrupoMuscular> grupos,
  ) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (hoja) => StatefulBuilder(
      builder: (hoja, repintar) {
        final textos = Theme.of(hoja).textTheme;
        void cambiar(VoidCallback cambio) {
          setState(cambio);
          repintar(() {});
        }

        Widget seccion(String titulo, List<Widget> chips) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: textos.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: chips),
            ],
          ),
        );

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                seccion('Ordenar por', [
                  for (final orden in OrdenProgreso.values)
                    ChipFiltro(
                      key: Key('orden_${orden.name}'),
                      etiqueta: orden.etiqueta,
                      compacto: true,
                      activo: _orden == orden,
                      onPulsar: () => cambiar(() => _orden = orden),
                    ),
                ]),
                if (tipos.length > 1)
                  seccion('Tipo', [
                    for (final tipo in tipos)
                      ChipFiltro(
                        key: Key('tipo_progreso_${tipo.name}'),
                        etiqueta: tipo.etiqueta,
                        compacto: true,
                        activo: _tipo == tipo,
                        onPulsar: () =>
                            cambiar(() => _tipo = _tipo == tipo ? null : tipo),
                      ),
                  ]),
                if (grupos.isNotEmpty)
                  seccion('Grupo muscular', [
                    for (final grupo in grupos)
                      ChipFiltro(
                        key: Key('grupo_progreso_${grupo.valorJson}'),
                        etiqueta: grupo.etiqueta,
                        compacto: true,
                        activo: _grupo == grupo,
                        onPulsar: () => cambiar(
                          () => _grupo = _grupo == grupo ? null : grupo,
                        ),
                      ),
                  ]),
                // Los dos con `Expanded`: el tema da a los botones rellenos
                // ancho infinito, y en una `Row` sin limite rompen el layout.
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('quitar_filtros'),
                        onPressed: () => cambiar(() {
                          _tipo = null;
                          _grupo = null;
                          _orden = OrdenProgreso.recientes;
                        }),
                        child: const Text('Quitar filtros'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        key: const Key('cerrar_filtros'),
                        onPressed: () => Navigator.of(hoja).pop(),
                        child: const Text('Listo'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _lista(
    List<ResumenEjercicio> todos,
    Map<String, Ejercicio> fichas,
  ) {
    final textos = Theme.of(context).textTheme;
    Set<GrupoMuscular> gruposDe(String id) => fichas[id]?.grupos ?? const {};

    // Solo los filtros que devuelven algo: un chip vacio es ruido.
    final tipos = TipoEjercicio.values
        .where((t) => todos.any((r) => r.tipo == t))
        .toList();
    final grupos = GrupoMuscular.values
        .where((g) => todos.any((r) => gruposDe(r.ejercicioId).contains(g)))
        .toList();

    final visibles = ordenarResumenes(
      todos
          .where(
            (r) => pasaElFiltro(
              r,
              texto: _busqueda.text,
              tipo: _tipo,
              grupo: _grupo,
              gruposDe: gruposDe,
            ),
          )
          .toList(),
      _orden,
    );

    // Lo que no esta como viene: el numero del boton de filtros.
    final activos = [
      _tipo != null,
      _grupo != null,
      _orden != OrdenProgreso.recientes,
    ].where((activo) => activo).length;

    return [
      Row(
        children: [
          Expanded(
            child: CampoBusqueda(
              clave: const Key('buscar_ejercicio_progreso'),
              controlador: _busqueda,
              onCambio: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 8),
          // Con el aspecto del buscador: el tonal del tema seria ambar, y el
          // ambar es solo "lo planificado".
          IconButton(
            key: const Key('boton_filtros_progreso'),
            style: IconButton.styleFrom(
              backgroundColor: Tokens.superficie,
              foregroundColor: Tokens.texto,
              minimumSize: const Size(54, 54),
              side: const BorderSide(color: Tokens.borde),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Tokens.radioBoton),
              ),
            ),
            tooltip: 'Filtrar y ordenar',
            onPressed: () => _abrirFiltros(tipos, grupos),
            icon: Badge(
              backgroundColor: Tokens.acento,
              isLabelVisible: activos > 0,
              label: Text('$activos'),
              child: const Icon(Icons.tune),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (visibles.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Ningún ejercicio coincide con la búsqueda.',
            style: textos.bodySmall,
          ),
        )
      else
        // Una columna en el movil; con ancho, dos o tres en cuadricula, con
        // la tarjeta en vertical para que la tendencia quede debajo de su
        // ejercicio y no en la otra punta de la pantalla.
        LayoutBuilder(
          builder: (context, restricciones) {
            const separacion = 8.0;
            final ancho = restricciones.maxWidth;
            final columnas = ancho >= 1000
                ? 3
                : ancho >= 700
                ? 2
                : 1;
            final anchoTarjeta =
                (ancho - separacion * (columnas - 1)) / columnas;
            return Wrap(
              key: Key('lista_progreso_$columnas'),
              spacing: separacion,
              runSpacing: separacion,
              children: [
                for (final resumen in visibles)
                  SizedBox(
                    width: anchoTarjeta,
                    child: _TarjetaEjercicio(
                      resumen: resumen,
                      ficha: fichas[resumen.ejercicioId],
                      vertical: columnas > 1,
                      onTap: () => _abrir(resumen.ejercicioId),
                    ),
                  ),
              ],
            );
          },
        ),
    ];
  }

  /// Una tarjeta por medida, en cuadricula, y debajo la grafica y los valores
  /// de la elegida. Antes era un desplegable: habia que abrirlo para saber que
  /// medidas tenian datos y no se veia como iba ninguna sin elegirla.
  List<Widget> _medidasCorporales() {
    final textos = Theme.of(context).textTheme;
    final registros = ref.watch(
      medidasEnRangoProvider(widget.clienteId, _rango.desde, _rango.hasta),
    );

    return registros.when(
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
        final resumenes = resumirMedidas(filas);
        if (resumenes.isEmpty) {
          return [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(
                'No hay medidas en este periodo. Se apuntan en el control '
                'semanal.',
                key: const Key('sin_medidas'),
                textAlign: TextAlign.center,
                style: textos.bodyMedium,
              ),
            ),
          ];
        }
        // La elegida, o la primera si la elegida no tiene datos en este
        // periodo.
        final elegida = resumenes.firstWhere(
          (r) => r.metrica == _metricaCorporal,
          orElse: () => resumenes.first,
        );
        final punto = _puntoMedida;
        final marcado = punto != null && punto < elegida.puntos.length
            ? punto
            : null;

        return [
          LayoutBuilder(
            builder: (context, restricciones) {
              const separacion = 8.0;
              final columnas = restricciones.maxWidth >= 600 ? 3 : 2;
              final ancho =
                  (restricciones.maxWidth - separacion * (columnas - 1)) /
                  columnas;
              return Wrap(
                spacing: separacion,
                runSpacing: separacion,
                children: [
                  for (final resumen in resumenes)
                    SizedBox(
                      width: ancho,
                      child: _TarjetaMedida(
                        resumen: resumen,
                        elegida: resumen.metrica == elegida.metrica,
                        onTap: () => setState(() {
                          _metricaCorporal = resumen.metrica;
                          _puntoMedida = null;
                        }),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Text(elegida.metrica.etiqueta, style: textos.titleMedium),
          const SizedBox(height: 8),
          _GraficaConTabla(
            key: Key('grafica_medida_${elegida.metrica.name}'),
            puntos: elegida.puntos,
            unidad: elegida.metrica.unidad,
            marcado: marcado,
            onTocar: (indice) => setState(
              () => _puntoMedida = indice == marcado ? null : indice,
            ),
          ),
        ];
      },
    );
  }
}

/// Las cifras de arriba: sesiones, ejercicios que mejoran y racha. Lo que se
/// quiere saber de un vistazo antes de bajar a un ejercicio concreto.
///
/// En **una** tarjeta, sin iconos: en tres recuadros pesaban tanto como la
/// lista y la pantalla se veia saturada (Daniel, 2026-12-01). La racha a cero
/// no sale: un "0" grande nada mas entrar desanima y no dice nada util.
class _ResumenDelPeriodo extends StatelessWidget {
  const _ResumenDelPeriodo({required this.resumen});

  final ResumenPeriodo resumen;

  @override
  Widget build(BuildContext context) {
    final racha = resumen.racha;
    final cifras = [
      (
        'resumen_sesiones',
        '${resumen.sesiones}',
        resumen.sesiones == 1 ? 'sesión' : 'sesiones',
      ),
      (
        'resumen_mejoras',
        '${resumen.ejerciciosQueMejoran} de ${resumen.ejerciciosHechos}',
        resumen.ejerciciosHechos == 1
            ? 'ejercicio mejora'
            : 'ejercicios mejoran',
      ),
      if (racha > 0)
        (
          'resumen_racha',
          '$racha${resumen.rachaSigueAntes ? '+' : ''}',
          racha == 1 ? 'semana seguida' : 'semanas seguidas',
        ),
    ];

    return Tarjeta(
      key: const Key('resumen_periodo'),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      hijo: IntrinsicHeight(
        child: Row(
          children: [
            for (final (indice, (clave, valor, texto)) in cifras.indexed) ...[
              if (indice > 0)
                const VerticalDivider(width: 1, color: Tokens.borde),
              Expanded(
                child: _Cifra(key: Key(clave), valor: valor, texto: texto),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.valor, required this.texto, super.key});

  final String valor;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Text(valor, key: const Key('valor'), style: textos.titleLarge),
          const SizedBox(height: 2),
          Text(texto, style: textos.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Una medida en la cuadricula: su ultimo valor, el cambio y la tendencia.
class _TarjetaMedida extends StatelessWidget {
  const _TarjetaMedida({
    required this.resumen,
    required this.elegida,
    required this.onTap,
  });

  final ResumenMedida resumen;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final unidad = resumen.metrica.unidad;
    final cambio = resumen.cambio;

    return Tarjeta(
      key: Key('medida_${resumen.metrica.name}'),
      resaltada: elegida,
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            resumen.metrica.etiqueta,
            style: textos.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            '${kg(resumen.ultimo.valor)} $unidad',
            style: textos.titleMedium,
          ),
          const SizedBox(height: 2),
          // Sin verde ni rojo: que baje la cintura es bueno, que baje el
          // brazo no tanto, y depende del objetivo de cada cliente.
          Text(
            switch (cambio) {
              null => 'Un solo registro',
              0 => 'Sin cambios',
              final valor => diferencia(valor, unidad: unidad),
            },
            key: Key('cambio_medida_${resumen.metrica.name}'),
            style: textos.labelMedium?.copyWith(color: Tokens.textoSuave),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, restricciones) => Minigrafica(
              puntos: resumen.puntos,
              ancho: restricciones.maxWidth,
            ),
          ),
        ],
      ),
    );
  }
}

/// Un ejercicio en la lista: lo que hace falta para saber como va sin abrirlo.
class _TarjetaEjercicio extends StatelessWidget {
  const _TarjetaEjercicio({
    required this.resumen,
    required this.ficha,
    required this.onTap,
    this.vertical = false,
  });

  final ResumenEjercicio resumen;
  final Ejercicio? ficha;
  final VoidCallback onTap;

  /// En la cuadricula de escritorio: la minigrafica debajo, a todo el ancho de
  /// la tarjeta, en vez de a la derecha.
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final detalle = [
      ?ficha?.grupo?.etiqueta,
      if (resumen.ultimaFecha case final dia?) haceCuanto(dia),
      if (resumen.ultimaMejor case final mejor?) textoDeLaMejor(mejor),
    ].join(' · ');

    final miniatura = ficha == null
        ? const SizedBox(
            width: 40,
            height: 40,
            child: Icon(Icons.fitness_center, color: Tokens.textoTenue),
          )
        : MiniaturaEjercicio(ejercicio: ficha!, lado: 40);
    final textosDelEjercicio = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          resumen.nombre,
          style: textos.titleSmall,
          // En la cuadricula, una linea: todas las tarjetas de una fila miden
          // lo mismo.
          maxLines: vertical ? 1 : null,
          overflow: vertical ? TextOverflow.ellipsis : null,
        ),
        const SizedBox(height: 2),
        Text(
          resumen.hechoEnElPeriodo
              ? detalle
              : [
                  ?ficha?.grupo?.etiqueta,
                  'Sin registros en este periodo',
                ].join(' · '),
          style: textos.bodySmall,
          maxLines: vertical ? 1 : null,
          overflow: vertical ? TextOverflow.ellipsis : null,
        ),
      ],
    );

    if (vertical) {
      return Tarjeta(
        key: Key('progreso_${resumen.ejercicioId}'),
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        hijo: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                miniatura,
                const SizedBox(width: 12),
                Expanded(child: textosDelEjercicio),
                const Icon(Icons.chevron_right, color: Tokens.textoTenue),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, restricciones) => Minigrafica(
                      puntos: resumen.puntos,
                      ancho: restricciones.maxWidth,
                      alto: 40,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Sin cambio que calcular, el hueco igual: si no, las
                // minigraficas de una fila no acabarian a la misma altura.
                SizedBox(
                  width: 48,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: CambioPorcentual(cambio: resumen.cambioPct),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Tarjeta(
      key: Key('progreso_${resumen.ejercicioId}'),
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      hijo: Row(
        children: [
          miniatura,
          const SizedBox(width: 12),
          Expanded(child: textosDelEjercicio),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Minigrafica(puntos: resumen.puntos),
              CambioPorcentual(cambio: resumen.cambioPct),
            ],
          ),
          const Icon(Icons.chevron_right, color: Tokens.textoTenue),
        ],
      ),
    );
  }
}

/// La grafica y, debajo, los mismos datos en texto: un numero exacto se lee mejor
/// en una lista que en un punto de una linea.
class _GraficaConTabla extends StatelessWidget {
  const _GraficaConTabla({
    required this.puntos,
    required this.unidad,
    this.marcado,
    this.onTocar,
    super.key,
  });

  final List<PuntoProgreso> puntos;
  final String unidad;

  /// El punto tocado: se marca en la grafica y en su fila de la lista.
  final int? marcado;
  final ValueChanged<int>? onTocar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GraficaProgreso(
          puntos: puntos,
          unidad: unidad,
          seleccionado: marcado,
          onTocar: onTocar,
        ),
        if (puntos.length > 1) ...[
          const SizedBox(height: 8),
          Text(diferenciaEnElRango(puntos, unidad), style: textos.titleSmall),
        ],
        const SizedBox(height: 8),
        for (final (indice, punto) in puntos.indexed.toList().reversed)
          Padding(
            key: Key('fila_medida_$indice'),
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Text(
                    _comoFechaLarga(punto.fecha),
                    style: indice == marcado
                        ? textos.bodySmall?.copyWith(color: Tokens.acento)
                        : textos.bodySmall,
                  ),
                ),
                Text(
                  '${numeroCorto(punto.valor)} $unidad',
                  style: indice == marcado
                      ? textos.titleSmall?.copyWith(color: Tokens.acento)
                      : textos.bodyMedium,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Cuanto ha cambiado entre el primer y el ultimo registro del rango.
String diferenciaEnElRango(List<PuntoProgreso> puntos, String unidad) {
  final delta = puntos.last.valor - puntos.first.valor;
  if (delta == 0) return 'Sin cambios en el periodo.';
  final signo = delta > 0 ? '+' : '-';
  return '$signo${numeroCorto(delta.abs())} $unidad '
      'desde el ${_comoFecha(puntos.first.fecha)}.';
}

String numeroCorto(double valor) => valor == valor.roundToDouble()
    ? valor.toStringAsFixed(0)
    : valor.toStringAsFixed(1);

/// `2026-11-29`, para la URL.
String soloDia(DateTime dia) =>
    '${dia.year}-${dia.month.toString().padLeft(2, '0')}-'
    '${dia.day.toString().padLeft(2, '0')}';

String _comoFecha(DateTime fecha) =>
    '${fecha.day.toString().padLeft(2, '0')}/'
    '${fecha.month.toString().padLeft(2, '0')}';

String _comoFechaLarga(DateTime fecha) =>
    '${fecha.day.toString().padLeft(2, '0')}/'
    '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';
