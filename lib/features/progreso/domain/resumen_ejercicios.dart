import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/filtro_ejercicios.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/grupo_muscular.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/modo_planificacion.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/tipo_ejercicio.dart';
import 'package:aimar_trainer_app/features/progreso/domain/informe_progresion.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';

/// Los periodos rapidos de Progreso. Antes solo habia un selector de fechas.
enum PeriodoProgreso {
  unMes(1, '1 mes', '1m'),
  tresMeses(3, '3 meses', '3m'),
  seisMeses(6, '6 meses', '6m'),
  unAnio(12, '1 año', '1a'),
  todo(null, 'Todo', 'todo');

  const PeriodoProgreso(this.meses, this.etiqueta, this.codigo);

  final int? meses;
  final String etiqueta;

  /// Para la URL: el detalle de un ejercicio abre en el mismo periodo.
  final String codigo;

  static const PeriodoProgreso porDefecto = PeriodoProgreso.tresMeses;

  /// "Todo" empieza aqui: antes de esta fecha no puede haber nada registrado.
  static final DateTime inicioDeLosTiempos = DateTime(2000);

  RangoFechas rango({DateTime? hoy}) {
    final dia = hoy ?? DateTime.now();
    return switch (meses) {
      final n? => RangoFechas.ultimosMeses(n, hoy: dia),
      null => RangoFechas(
        desde: inicioDeLosTiempos,
        hasta: DateTime(dia.year, dia.month, dia.day),
      ),
    };
  }

  static PeriodoProgreso? deCodigo(String? codigo) =>
      values.where((p) => p.codigo == codigo).firstOrNull;
}

/// Lo que se ve de un ejercicio en la lista de Progreso, sin abrirlo.
///
/// POR QUE: el ejercicio se elegia en un desplegable con solo el nombre, sin
/// buscador. Con meses entrenando era una lista sin fin, y para saber si algo
/// mejoraba habia que abrir los ejercicios uno a uno.
class ResumenEjercicio {
  const ResumenEjercicio({
    required this.ejercicioId,
    required this.nombre,
    required this.tipo,
    required this.metrica,
    required this.puntos,
    this.ultimaFecha,
    this.ultimaMejor,
  });

  final String ejercicioId;
  final String nombre;
  final TipoEjercicio tipo;

  /// La que resume el ejercicio en la tarjeta: peso maximo, o repeticiones si
  /// se hace sin peso, o minutos si va por minutos.
  final MetricaEjercicio metrica;

  /// Esa metrica por sesion dentro del periodo, para la minigrafica.
  final List<PuntoProgreso> puntos;

  /// La ultima sesion del periodo en que se hizo; `null` si no se hizo.
  final DateTime? ultimaFecha;

  /// La mejor serie (o los minutos) de esa ultima sesion.
  final MejorDeLaSesion? ultimaMejor;

  bool get hechoEnElPeriodo => ultimaFecha != null;

  /// Cuanto ha cambiado la metrica entre la primera y la ultima sesion del
  /// periodo, en %. `null` con menos de dos sesiones o si parte de 0.
  double? get cambioPct {
    if (puntos.length < 2 || puntos.first.valor == 0) return null;
    return (puntos.last.valor - puntos.first.valor) / puntos.first.valor * 100;
  }
}

/// La mejor serie de una sesion (mas peso; a igual peso, mas repeticiones), o
/// los minutos si el ejercicio va por minutos.
class MejorDeLaSesion {
  const MejorDeLaSesion({
    this.peso,
    this.repeticiones,
    this.minutos,
    this.pesoPorLado = false,
  });

  final double? peso;
  final int? repeticiones;
  final double? minutos;
  final bool pesoPorLado;
}

/// El resumen de cada ejercicio de [ejercicios] (todos los que el cliente ha
/// hecho alguna vez) con lo registrado en el periodo ([filas]).
List<ResumenEjercicio> resumirEjercicios({
  required List<EjercicioConRegistro> ejercicios,
  required List<RegistroProgreso> filas,
}) {
  final porEjercicio = <String, List<RegistroProgreso>>{};
  for (final fila in filas) {
    porEjercicio.putIfAbsent(fila.ejercicioId, () => []).add(fila);
  }
  return [
    for (final ejercicio in ejercicios)
      _resumir(ejercicio, porEjercicio[ejercicio.ejercicioId] ?? const []),
  ];
}

ResumenEjercicio _resumir(
  EjercicioConRegistro ejercicio,
  List<RegistroProgreso> filas,
) {
  final metrica = metricaPrincipal(ejercicio.ejercicioTipo, filas);
  if (filas.isEmpty) {
    return ResumenEjercicio(
      ejercicioId: ejercicio.ejercicioId,
      nombre: ejercicio.ejercicioNombre,
      tipo: ejercicio.ejercicioTipo,
      metrica: metrica,
      puntos: const [],
    );
  }
  final ultima = filas
      .map((f) => _dia(f.fecha))
      .reduce((a, b) => a.isAfter(b) ? a : b);
  return ResumenEjercicio(
    ejercicioId: ejercicio.ejercicioId,
    nombre: ejercicio.ejercicioNombre,
    tipo: ejercicio.ejercicioTipo,
    metrica: metrica,
    puntos: serieDeProgreso(registros: filas, metrica: metrica),
    ultimaFecha: ultima,
    ultimaMejor: mejorDeLaSesion(
      filas.where((f) => _dia(f.fecha) == ultima).toList(),
    ),
  );
}

/// La metrica que mejor resume un ejercicio: minutos si va por minutos; si
/// no, peso maximo, salvo que se haga sin peso (entonces, repeticiones).
MetricaEjercicio metricaPrincipal(
  TipoEjercicio tipo,
  List<RegistroProgreso> filas,
) {
  if (tipo.modo == ModoPlanificacion.minutos) return MetricaEjercicio.minutos;
  final conPeso = filas.any((f) => (f.pesoReal ?? 0) > 0);
  return conPeso || filas.isEmpty
      ? MetricaEjercicio.pesoMaximo
      : MetricaEjercicio.repeticionesTotales;
}

/// La mejor serie de las [filas] de una sesion, o sus minutos.
MejorDeLaSesion? mejorDeLaSesion(List<RegistroProgreso> filas) {
  final minutos = filas.map((f) => f.minutosRealizados).nonNulls;
  if (minutos.isNotEmpty) {
    return MejorDeLaSesion(minutos: minutos.reduce((a, b) => a + b));
  }
  RegistroProgreso? mejor;
  for (final fila in filas.where((f) => f.repeticionesRealizadas != null)) {
    if (mejor == null) {
      mejor = fila;
      continue;
    }
    final peso = fila.pesoReal ?? 0;
    final pesoMejor = mejor.pesoReal ?? 0;
    if (peso > pesoMejor ||
        (peso == pesoMejor &&
            fila.repeticionesRealizadas! > mejor.repeticionesRealizadas!)) {
      mejor = fila;
    }
  }
  if (mejor == null) return null;
  return MejorDeLaSesion(
    peso: mejor.pesoReal,
    repeticiones: mejor.repeticionesRealizadas,
    pesoPorLado: mejor.pesoPorLado,
  );
}

/// Como se ordena la lista.
enum OrdenProgreso {
  /// Lo hecho mas recientemente, primero: lo que se busca casi siempre es lo
  /// que se acaba de entrenar.
  recientes('Recientes'),
  alfabetico('A–Z'),
  mejorados('Más mejorados');

  const OrdenProgreso(this.etiqueta);

  final String etiqueta;
}

List<ResumenEjercicio> ordenarResumenes(
  List<ResumenEjercicio> resumenes,
  OrdenProgreso orden,
) {
  int porNombre(ResumenEjercicio a, ResumenEjercicio b) =>
      normalizarParaBuscar(a.nombre).compareTo(normalizarParaBuscar(b.nombre));

  // Lo que no tiene dato va al final en los dos ordenes que dependen de el.
  int nulosAlFinal<T extends Comparable<Object>>(T? a, T? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return b.compareTo(a);
  }

  return [...resumenes]..sort(
    (a, b) => switch (orden) {
      OrdenProgreso.alfabetico => porNombre(a, b),
      OrdenProgreso.recientes => switch (nulosAlFinal(
        a.ultimaFecha,
        b.ultimaFecha,
      )) {
        0 => porNombre(a, b),
        final c => c,
      },
      OrdenProgreso.mejorados => switch (nulosAlFinal(
        a.cambioPct,
        b.cambioPct,
      )) {
        0 => porNombre(a, b),
        final c => c,
      },
    },
  );
}

/// Si [resumen] pasa el buscador y los filtros. [gruposDe] da los grupos
/// musculares de un ejercicio (los de la biblioteca: principal y secundarios,
/// igual que filtra la biblioteca).
bool pasaElFiltro(
  ResumenEjercicio resumen, {
  String texto = '',
  TipoEjercicio? tipo,
  GrupoMuscular? grupo,
  Set<GrupoMuscular> Function(String ejercicioId)? gruposDe,
}) {
  if (tipo != null && resumen.tipo != tipo) return false;
  if (grupo != null &&
      !(gruposDe?.call(resumen.ejercicioId) ?? const {}).contains(grupo)) {
    return false;
  }
  final buscado = normalizarParaBuscar(texto.trim());
  return buscado.isEmpty ||
      normalizarParaBuscar(resumen.nombre).contains(buscado);
}

/// Las mejores marcas de un ejercicio, cada una con el dia en que se hizo
/// **por primera vez**.
class RecordsDeEjercicio {
  const RecordsDeEjercicio({
    this.pesoMaximo,
    this.rmEstimado,
    this.serieDelRm,
    this.masRepeticiones,
    this.masMinutos,
  });

  final PuntoProgreso? pesoMaximo;

  /// 1RM de Epley: compara series de distinto peso y repeticiones.
  final PuntoProgreso? rmEstimado;

  /// La serie de la que sale [rmEstimado]. Hace falta para explicarlo: el 1RM
  /// casi nunca coincide con el peso levantado ese dia, y sin saber de que
  /// serie sale parece un dato equivocado.
  final ({double peso, int repeticiones})? serieDelRm;

  /// Para lo que se hace sin peso: las repeticiones de la mejor serie.
  final PuntoProgreso? masRepeticiones;

  /// Para lo que va por minutos: la sesion mas larga.
  final PuntoProgreso? masMinutos;
}

/// Los records de [filas], que deberian ser **todo** el historico del
/// ejercicio: un record del periodo no es un record.
RecordsDeEjercicio recordsDe(List<RegistroProgreso> filas) {
  final ordenadas = [...filas]..sort((a, b) => a.fecha.compareTo(b.fecha));
  PuntoProgreso? peso;
  PuntoProgreso? rm;
  PuntoProgreso? reps;
  ({double peso, int repeticiones})? serieDelRm;
  // Mayor estricto: con un empate se queda el dia en que se logro primero.
  PuntoProgreso? mejor(PuntoProgreso? actual, double valor, DateTime fecha) =>
      actual == null || valor > actual.valor
      ? PuntoProgreso(fecha: _dia(fecha), valor: valor)
      : actual;

  for (final fila in ordenadas) {
    final r = fila.repeticionesRealizadas;
    final p = fila.pesoReal;
    if (r == null) continue;
    reps = mejor(reps, r.toDouble(), fila.fecha);
    if (p != null && p > 0) {
      peso = mejor(peso, p, fila.fecha);
      // Con demasiadas repeticiones (una al fallo de 30, sobre todo) Epley
      // se dispara: esa serie no cuenta para el 1RM.
      if (rmEstimadoDe(p, r) case final estimado?) {
        final anterior = rm;
        rm = mejor(rm, estimado, fila.fecha);
        if (!identical(rm, anterior)) serieDelRm = (peso: p, repeticiones: r);
      }
    }
  }
  final minutos = serieDeProgreso(
    registros: filas,
    metrica: MetricaEjercicio.minutos,
  );
  PuntoProgreso? masMinutos;
  for (final punto in minutos) {
    masMinutos = mejor(masMinutos, punto.valor, punto.fecha);
  }

  return RecordsDeEjercicio(
    pesoMaximo: peso,
    rmEstimado: rm,
    serieDelRm: serieDelRm,
    // Si hay peso, las repeticiones sueltas no son un record que diga nada.
    masRepeticiones: peso == null ? reps : null,
    masMinutos: masMinutos,
  );
}

/// Lo que se hizo de un ejercicio en una sesion: sus series, o sus minutos.
class SesionDeEjercicio {
  const SesionDeEjercicio({
    required this.fecha,
    required this.series,
    this.minutos,
  });

  final DateTime fecha;

  /// Por numero de serie.
  final List<RegistroProgreso> series;
  final double? minutos;
}

/// [filas] agrupadas por sesion, de la mas reciente a la mas antigua.
List<SesionDeEjercicio> historialPorSesion(List<RegistroProgreso> filas) {
  final porSesion = <String, List<RegistroProgreso>>{};
  for (final fila in filas) {
    porSesion.putIfAbsent(fila.sesionId, () => []).add(fila);
  }
  final sesiones = [
    for (final filasDeLaSesion in porSesion.values)
      SesionDeEjercicio(
        fecha: _dia(filasDeLaSesion.first.fecha),
        series:
            filasDeLaSesion
                .where((f) => f.repeticionesRealizadas != null)
                .toList()
              ..sort(
                (a, b) => (a.numeroSerie ?? 0).compareTo(b.numeroSerie ?? 0),
              ),
        minutos: filasDeLaSesion
            .map((f) => f.minutosRealizados)
            .nonNulls
            .fold<double?>(null, (t, m) => (t ?? 0) + m),
      ),
  ];
  return sesiones..sort((a, b) => b.fecha.compareTo(a.fecha));
}

DateTime _dia(DateTime fecha) => DateTime(fecha.year, fecha.month, fecha.day);
