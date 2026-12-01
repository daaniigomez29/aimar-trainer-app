import 'package:aimar_trainer_app/core/errores/error_app.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/tipo_ejercicio.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/enums_planificacion.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/planning.dart';

/// Datos de alta y edicion de un planning (CU-05, CU-09).
class DatosPlanning {
  const DatosPlanning({
    required this.clienteId,
    required this.fechaInicio,
    this.nombreObjetivo,
  });

  final String clienteId;
  final DateTime fechaInicio;
  final String? nombreObjetivo;

  String? get nombreObjetivoNormalizado {
    final limpio = nombreObjetivo?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }

  static ErrorValidacion? validarCliente(String clienteId) =>
      clienteId.trim().isEmpty
      ? const ErrorValidacion('Elige un cliente.', campo: 'clienteId')
      : null;

  ErrorValidacion? validar() => validarCliente(clienteId);

  Map<String, dynamic> aJson() => {
    'cliente_id': clienteId,
    'fecha_inicio': soloFecha(fechaInicio),
    'nombre_objetivo': nombreObjetivoNormalizado,
  };
}

/// Datos de alta y edicion de una sesion (CU-06, CU-10).
///
/// Sin fecha: la sesion se numera dentro del planning. El `orden` no lo escribe
/// el entrenador, lo propone el planning (`siguienteOrden`) y solo cambia si se
/// reordenan las sesiones.
class DatosSesion {
  const DatosSesion({
    required this.planningId,
    required this.orden,
    required this.nombre,
  });

  static const int longitudMaximaNombre = 120;

  final String planningId;
  final int orden;
  final String nombre;

  String get nombreNormalizado => nombre.trim();

  static ErrorValidacion? validarNombre(String nombre) {
    final valor = nombre.trim();
    if (valor.isEmpty) {
      return const ErrorValidacion(
        'Pon un nombre a la sesión (por ejemplo, "Empuje" o "Pierna").',
        campo: 'nombre',
      );
    }
    if (valor.length > longitudMaximaNombre) {
      return const ErrorValidacion(
        'El nombre no puede pasar de $longitudMaximaNombre caracteres.',
        campo: 'nombre',
      );
    }
    return null;
  }

  /// No puede haber dos sesiones con el mismo numero en el mismo planning. Lo
  /// garantiza un indice unico; esto evita el viaje de ida y vuelta.
  static ErrorValidacion? validarOrdenLibre({
    required int orden,
    required PlanningSemanal planning,
    String? idSesionQueSeEdita,
  }) {
    if (orden < 1) {
      return const ErrorValidacion('El día empieza en 1.', campo: 'orden');
    }
    final ocupado = planning.sesiones
        .where((s) => s.orden == orden && s.id != idSesionQueSeEdita)
        .firstOrNull;
    if (ocupado != null) {
      return ErrorValidacion(
        'El día $orden ya es "${ocupado.nombre}".',
        campo: 'orden',
      );
    }
    return null;
  }

  ErrorValidacion? validar({
    required PlanningSemanal planning,
    String? idSesionQueSeEdita,
  }) =>
      validarNombre(nombre) ??
      validarOrdenLibre(
        orden: orden,
        planning: planning,
        idSesionQueSeEdita: idSesionQueSeEdita,
      );

  Map<String, dynamic> aJson() => {
    'planning_id': planningId,
    'orden': orden,
    'nombre': nombreNormalizado,
  };
}

/// Datos de alta y edicion de un bloque (CU-07, CU-11).
class DatosBloque {
  const DatosBloque({
    required this.sesionId,
    required this.tipo,
    required this.orden,
    this.notas,
  });

  final String sesionId;
  final TipoBloque tipo;
  final int orden;
  final String? notas;

  String? get notasNormalizadas {
    final limpio = notas?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }

  /// No puede haber dos bloques con el mismo orden en la misma sesion.
  static ErrorValidacion? validarOrdenLibre({
    required int orden,
    required SesionEntrenamiento sesion,
    String? idBloqueQueSeEdita,
  }) {
    if (orden < 1) {
      return const ErrorValidacion('El orden empieza en 1.', campo: 'orden');
    }
    final ocupado = sesion.bloques
        .where((b) => b.orden == orden && b.id != idBloqueQueSeEdita)
        .firstOrNull;
    if (ocupado != null) {
      return ErrorValidacion(
        'Ya hay un bloque de ${ocupado.tipo.etiqueta} en la posición $orden.',
        campo: 'orden',
      );
    }
    return null;
  }

  ErrorValidacion? validar({
    required SesionEntrenamiento sesion,
    String? idBloqueQueSeEdita,
  }) => validarOrdenLibre(
    orden: orden,
    sesion: sesion,
    idBloqueQueSeEdita: idBloqueQueSeEdita,
  );

  Map<String, dynamic> aJson() => {
    'sesion_id': sesionId,
    'tipo': tipo.name,
    'orden': orden,
    'notas': notasNormalizadas,
  };
}

/// Con cuantas series nace un ejercicio de fuerza recien anadido a un bloque, y
/// con cuantas repeticiones cada una.
///
/// Volvio a **una** el 2026-10-14, a peticion de Aimar: estuvo en tres entre el
/// 12 y el 14 de octubre. Las series varian demasiado entre ejercicios como para
/// que tres sea el punto de partida util, y quitar las que sobran sale mas caro
/// que anadir la que falta.
///
/// Viven en el dominio y no en la pantalla porque son una regla de
/// planificacion, no un detalle de la interfaz: el dia que el criterio cambie,
/// se cambia aqui.
const int seriesPorDefecto = 1;
const int repeticionesPorDefecto = 8;

/// Una serie tal como se introduce en el formulario, antes de existir en la base
/// de datos.
class DatosSerie {
  const DatosSerie({
    required this.numeroSerie,
    required this.repeticiones,
    this.peso,
    this.rir,
    this.alFallo = false,
  });

  static const int rirMinimo = 0;
  static const int rirMaximo = 10;
  static const double pesoMaximo = 9999.99;
  static const int repeticionesMaximas = 999;

  final int numeroSerie;

  /// `null` si la serie es [alFallo]. Si no, obligatorias y mayores que cero.
  final int? repeticiones;
  final double? peso;
  final int? rir;

  /// Hasta el fallo: sin repeticiones, y con RIR 0 por definicion (la base de
  /// datos tambien lo comprueba).
  final bool alFallo;

  static ErrorValidacion? validarRepeticiones(int? repeticiones) {
    if (repeticiones == null || repeticiones <= 0) {
      return const ErrorValidacion(
        'Las repeticiones deben ser mayores que cero.',
        campo: 'repeticiones',
      );
    }
    if (repeticiones > repeticionesMaximas) {
      return const ErrorValidacion(
        'Revisa las repeticiones: el máximo es $repeticionesMaximas.',
        campo: 'repeticiones',
      );
    }
    return null;
  }

  static ErrorValidacion? validarPeso(double? peso) {
    if (peso == null) return null;
    if (peso <= 0) {
      return const ErrorValidacion(
        'El peso debe ser mayor que cero. Déjalo vacío si no aplica.',
        campo: 'peso',
      );
    }
    if (peso > pesoMaximo) {
      return const ErrorValidacion(
        'El peso no puede pasar de $pesoMaximo kg.',
        campo: 'peso',
      );
    }
    return null;
  }

  /// RIR (repeticiones en reserva) en escala 0-10.
  static ErrorValidacion? validarRir(int? rir) {
    if (rir == null) return null;
    if (rir < rirMinimo || rir > rirMaximo) {
      return const ErrorValidacion(
        'El RIR va de $rirMinimo a $rirMaximo.',
        campo: 'rir',
      );
    }
    return null;
  }

  ErrorValidacion? validar() =>
      (alFallo ? _validarAlFallo() : validarRepeticiones(repeticiones)) ??
      validarPeso(peso) ??
      validarRir(rir);

  ErrorValidacion? _validarAlFallo() {
    if (rir != null && rir != 0) {
      return const ErrorValidacion(
        'Una serie al fallo es RIR 0.',
        campo: 'rir',
      );
    }
    return null;
  }

  /// La forma que esperan las RPC que guardan series en una transaccion
  /// (`guardar_ejercicio_planificado` y `guardar_ejercicio_del_pack`). Las dos
  /// reciben el mismo jsonb, asi que el mapa vive aqui y no escrito a mano en
  /// cada repositorio.
  Map<String, dynamic> aJsonDeRpc() => {
    'numero_serie': numeroSerie,
    // Al fallo van vacias aunque el formulario guardara un numero de antes.
    'repeticiones': alFallo ? null : repeticiones,
    'peso': peso,
    'rir': alFallo ? 0 : rir,
    'al_fallo': alFallo,
  };

  Map<String, dynamic> aJson(String ejercicioPlanificadoId) => {
    'ejercicio_planificado_id': ejercicioPlanificadoId,
    'numero_serie': numeroSerie,
    'repeticiones_planificadas': alFallo ? null : repeticiones,
    'peso_planificado': peso,
    'rir_planificado': alFallo ? 0 : rir,
    'al_fallo': alFallo,
  };

  factory DatosSerie.desdeSerie(SeriePlanificada serie) => DatosSerie(
    numeroSerie: serie.numeroSerie,
    repeticiones: serie.repeticionesPlanificadas,
    peso: serie.pesoPlanificado,
    rir: serie.rirPlanificado,
    alFallo: serie.alFallo,
  );
}

/// Datos de alta y edicion de un ejercicio dentro de un bloque (CU-08, CU-12).
///
/// Aqui vive la regla central de la fase: **series y minutos son mutuamente
/// excluyentes**. La validacion no deja construir una combinacion imposible, y el
/// trigger `validar_tipo_ejercicio_planificado` la garantiza en la base de datos.
///
/// Lo que decide cual de los dos se usa es el [ModoPlanificacion] del tipo, no
/// el tipo: Fuerza y Fortalecimiento van por series, Cardio por minutos.
class DatosEjercicioPlanificado {
  const DatosEjercicioPlanificado({
    required this.bloqueId,
    required this.ejercicioId,
    required this.tipoEjercicio,
    required this.orden,
    this.descansoSeg,
    this.minutos,
    this.series = const [],
  });

  static const int descansoMaximoSeg = 3600;
  static const double minutosMaximos = 999.9;
  static const int seriesMaximas = 20;

  final String bloqueId;
  final String ejercicioId;

  /// Tipo del ejercicio de la biblioteca. Determina qué campos son validos.
  final TipoEjercicio tipoEjercicio;
  final int orden;

  /// Solo en los tipos que van por series.
  final int? descansoSeg;

  /// Solo Cardio.
  final double? minutos;

  /// Solo en los tipos que van por series.
  final List<DatosSerie> series;

  bool get vaPorSeries => tipoEjercicio.vaPorSeries;
  bool get vaPorMinutos => tipoEjercicio.vaPorMinutos;

  static ErrorValidacion? validarDescanso(int? segundos) {
    if (segundos == null) return null;
    if (segundos <= 0) {
      return const ErrorValidacion(
        'El descanso debe ser mayor que cero. Déjalo vacío si no aplica.',
        campo: 'descansoSeg',
      );
    }
    if (segundos > descansoMaximoSeg) {
      return const ErrorValidacion(
        'El descanso no puede pasar de una hora.',
        campo: 'descansoSeg',
      );
    }
    return null;
  }

  static ErrorValidacion? validarMinutos(double? minutos) {
    if (minutos == null) {
      return const ErrorValidacion(
        'Un ejercicio de cardio necesita minutos.',
        campo: 'minutos',
      );
    }
    if (minutos <= 0) {
      return const ErrorValidacion(
        'Los minutos deben ser mayores que cero.',
        campo: 'minutos',
      );
    }
    if (minutos > minutosMaximos) {
      return const ErrorValidacion(
        'Revisa los minutos: el máximo es $minutosMaximos.',
        campo: 'minutos',
      );
    }
    return null;
  }

  /// Valida la exclusion Fuerza/Cardio y lo que corresponda a cada tipo.
  ErrorValidacion? validar({BloqueEjercicio? bloque, String? idQueSeEdita}) {
    if (orden < 1) {
      return const ErrorValidacion('El orden empieza en 1.', campo: 'orden');
    }
    if (bloque != null) {
      final ocupado = bloque.ejercicios
          .where((e) => e.orden == orden && e.id != idQueSeEdita)
          .firstOrNull;
      if (ocupado != null) {
        return ErrorValidacion(
          'Ya hay un ejercicio en la posición $orden de este bloque.',
          campo: 'orden',
        );
      }
    }

    if (vaPorMinutos) {
      if (series.isNotEmpty) {
        return const ErrorValidacion(
          'Un ejercicio de cardio se planifica con minutos, no con series.',
          campo: 'series',
        );
      }
      if (descansoSeg != null) {
        return const ErrorValidacion(
          'El descanso entre series no aplica a un ejercicio de cardio.',
          campo: 'descansoSeg',
        );
      }
      return validarMinutos(minutos);
    }

    // Lo que va por series: Fuerza y Fortalecimiento.
    if (minutos != null) {
      return ErrorValidacion(
        'Un ejercicio de ${tipoEjercicio.etiqueta.toLowerCase()} se planifica '
        'con series, no con minutos.',
        campo: 'minutos',
      );
    }
    if (series.isEmpty) {
      return const ErrorValidacion(
        'Añade al menos una serie.',
        campo: 'series',
      );
    }
    if (series.length > seriesMaximas) {
      return const ErrorValidacion(
        'Como máximo $seriesMaximas series por ejercicio.',
        campo: 'series',
      );
    }
    final numeros = series.map((s) => s.numeroSerie).toList();
    if (numeros.toSet().length != numeros.length) {
      return const ErrorValidacion(
        'Hay dos series con el mismo número.',
        campo: 'series',
      );
    }
    for (final serie in series) {
      final error = serie.validar();
      if (error != null) return error;
    }
    return validarDescanso(descansoSeg);
  }

  /// Cuerpo del `insert`/`update` de `ejercicios_planificados`. Los campos del
  /// tipo que no aplica van explicitamente a `null`, para que una edicion que
  /// cambie de tipo los limpie en lugar de dejar restos.
  Map<String, dynamic> aJson() => {
    'bloque_id': bloqueId,
    'ejercicio_id': ejercicioId,
    'orden': orden,
    'descanso_planificado_seg': vaPorSeries ? descansoSeg : null,
    'minutos_planificados': vaPorMinutos ? minutos : null,
  };
}

/// `YYYY-MM-DD` para las columnas `date`, sin arrastrar hora ni zona horaria.
/// Lo que devuelve duplicar un planning.
///
/// Trae el recuento de ejercicios omitidos porque la copia **deja fuera los
/// dados de baja** (un ejercicio eliminado no se anade a bloques nuevos, y
/// duplicar es anadirlo). Callarselo dejaria bloques vacios sin explicacion.
class ResultadoDuplicado {
  const ResultadoDuplicado({
    required this.planningId,
    required this.ejerciciosOmitidos,
  });

  factory ResultadoDuplicado.desdeJson(Map<String, dynamic> json) =>
      ResultadoDuplicado(
        planningId: json['planning_id'] as String,
        ejerciciosOmitidos: (json['ejercicios_omitidos'] as num?)?.toInt() ?? 0,
      );

  final String planningId;
  final int ejerciciosOmitidos;

  bool get hayOmitidos => ejerciciosOmitidos > 0;
}

String soloFecha(DateTime fecha) =>
    '${fecha.year.toString().padLeft(4, '0')}-'
    '${fecha.month.toString().padLeft(2, '0')}-'
    '${fecha.day.toString().padLeft(2, '0')}';

/// Comprueba que una reordenacion es una permutacion completa de lo que hay
/// (CU-11, CU-12).
///
/// La funcion de Postgres rechaza igualmente una lista incompleta o con
/// repetidos, pero ese viaje sobra: si la pantalla manda algo asi es que ha
/// perdido el hilo de lo que muestra, y eso se ve mejor aqui que en un error del
/// servidor. Tambien evita la llamada cuando no hay nada que mover.
ErrorValidacion? validarReordenacion({
  required List<String> idsEnOrden,
  required List<String> idsActuales,
}) {
  if (idsEnOrden.length != idsActuales.length ||
      idsEnOrden.toSet().length != idsEnOrden.length ||
      !idsEnOrden.toSet().containsAll(idsActuales)) {
    return const ErrorValidacion(
      'La lista no coincide con lo que hay: recarga el planning.',
    );
  }
  return null;
}

/// La posicion que le toca a un elemento nuevo al final: **la mas alta + 1**, no
/// "cuantos hay + 1".
///
/// POR QUE (2026-10-21): quitar un ejercicio o un bloque no renumera los demas,
/// asi que puede haber huecos. Con 7 ejercicios, quitar el 6.o deja 1-5 y 7;
/// "cuantos hay + 1" daba 7, que sigue ocupado, y el indice unico de
/// `(bloque_id, orden)` rechazaba el ejercicio nuevo. Le paso a Aimar en
/// produccion.
int siguientePosicion(Iterable<int> ordenes) =>
    ordenes.fold<int>(0, (maximo, orden) => orden > maximo ? orden : maximo) +
    1;

/// Aplica un movimiento a una lista: saca el elemento de [desde] y lo mete en
/// [hasta], que es su posicion **final**.
///
/// Son los indices que da `FlechasDeOrden` (y antes `onReorderItem` de
/// `ReorderableListView`, con el mismo contrato). Con el `onReorder` antiguo
/// habria que restar uno al bajar, porque daba el destino contando el hueco
/// que deja el elemento movido.
List<T> reordenarLista<T>(List<T> original, int desde, int hasta) {
  final copia = [...original];
  if (desde < 0 || desde >= copia.length) return copia;
  final destino = hasta.clamp(0, copia.length - 1);
  copia.insert(destino, copia.removeAt(desde));
  return copia;
}
