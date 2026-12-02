import 'package:flutter/material.dart';

import 'package:aimar_trainer_app/core/presentacion/widgets/avisos.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:aimar_trainer_app/core/enrutado/boton_atras.dart';
import 'package:aimar_trainer_app/core/enrutado/rutas.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/pantalla_con_navegacion.dart';

import 'package:aimar_trainer_app/core/plataforma/reproductor_video.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/componentes.dart';
import 'package:aimar_trainer_app/core/theme/tokens.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/video_ejemplo.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/presentation/widgets/miniatura_ejercicio.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/application/referencias_semana_anterior.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/planning.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/referencia_anterior.dart';
import 'package:aimar_trainer_app/features/progreso/application/controlador_registro_sesion.dart';
import 'package:aimar_trainer_app/features/progreso/domain/datos_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_sesion.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/informe/formato_informe.dart';

/// Registro del resultado de un ejercicio (CU-20, `docs/ui-design.md` 6.2).
///
/// Cada serie tiene su propio check. Confirmar una envia **la lista completa de
/// series confirmadas**, no solo esa: asi la llamada es idempotente y corregir
/// una serie anterior la actualiza en su sitio, no anade otra.
///
/// Lo planificado por el entrenador se pinta en ambar y no se puede editar aqui;
/// lo que el cliente escribe va en los campos. Son datos independientes por
/// regla de dominio, y el color es lo que lo hace evidente.
class PantallaRegistroEjercicio extends ConsumerStatefulWidget {
  const PantallaRegistroEjercicio({
    required this.ejercicio,
    required this.planningId,
    required this.clienteId,
    this.sesion,
    super.key,
  });

  final EjercicioPlanificado ejercicio;
  final String planningId;
  final String clienteId;

  /// Si llega, la cabecera puede decir "Ejercicio 2 de 5" y el CTA encadena con
  /// el siguiente. Sin ella la pantalla funciona igual, solo que suelta.
  final SesionEntrenamiento? sesion;

  @override
  ConsumerState<PantallaRegistroEjercicio> createState() =>
      _PantallaRegistroEjercicioState();
}

class _PantallaRegistroEjercicioState
    extends ConsumerState<PantallaRegistroEjercicio> {
  /// Un juego de campos por serie, indexado por numero de serie.
  final Map<int, _CamposSerie> _campos = {};

  /// Series ya confirmadas en esta pantalla, por numero. Se rellena en
  /// `_prepararEjercicio`, no en la declaracion: al encadenar ejercicios hay
  /// que rehacerla.
  ///
  /// Es lo que enciende el check verde, y se **vacia al editar** esa serie: a
  /// partir de ahi lo que hay escrito ya no es lo guardado.
  final Map<int, DatosSerieRealizada> _confirmadas = {};

  /// Series que han llegado a guardarse alguna vez en esta pantalla.
  ///
  /// POR QUE NO VALE `_confirmadas` PARA ESTO: desde que el check se apaga al
  /// editar, "sin check" ya no significa "no registrada". Y lo que decide si
  /// una serie de mas se puede quitar es si existe en la base de datos, no si
  /// el check esta encendido: `series_realizadas` no tiene `delete`, asi que
  /// quitarla de la pantalla la dejaria registrada y sin verse.
  final Set<int> _guardadas = {};

  final _minutos = TextEditingController();

  /// Se registran minutos o series segun el modo del tipo, no segun el tipo:
  /// Fortalecimiento se registra como Fuerza.
  bool get _vaPorMinutos =>
      widget.ejercicio.ejercicio?.tipo.vaPorMinutos ?? false;

  /// Cuantas series se muestran: las planificadas, y al menos tantas como el
  /// cliente haya registrado ya. Lo realizado no tiene que coincidir con lo
  /// planificado.
  int get _totalSeries {
    var maximo = widget.ejercicio.series.length;
    for (final numero in {..._confirmadas.keys, ..._campos.keys}) {
      if (numero > maximo) maximo = numero;
    }
    return maximo;
  }

  @override
  void initState() {
    super.initState();
    _prepararEjercicio();
  }

  /// Rehace los campos cuando cambia el ejercicio **sin cambiar el `State`**.
  ///
  /// POR QUE PASA: al encadenar ejercicios con `context.go`, el widget ocupa el
  /// mismo sitio del arbol y Flutter reutiliza su `State`. Sin esto, el
  /// siguiente ejercicio heredaba los campos del anterior: ensenaba sus series
  /// con el plan del nuevo, y si el anterior era un cardio (que no crea
  /// ninguna) la pantalla reventaba al pedir una serie que no existia.
  ///
  /// El enrutador ademas le pone una clave por ejercicio, asi que normalmente
  /// el `State` se crea de cero; esto es para que la pantalla sea correcta
  /// tambien si alguien la monta sin ella.
  @override
  void didUpdateWidget(covariant PantallaRegistroEjercicio anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.ejercicio.id != widget.ejercicio.id) _prepararEjercicio();
  }

  void _prepararEjercicio() {
    for (final campos in _campos.values) {
      campos.dispose();
    }
    _campos.clear();

    _guardadas
      ..clear()
      ..addAll(widget.ejercicio.seriesRealizadas.map((s) => s.numeroSerie));

    _confirmadas
      ..clear()
      ..addEntries([
        for (final serie in widget.ejercicio.seriesRealizadas)
          MapEntry(
            serie.numeroSerie,
            DatosSerieRealizada(
              numeroSerie: serie.numeroSerie,
              repeticiones: serie.repeticionesRealizadas,
              peso: serie.pesoReal,
              rir: serie.rirReal,
            ),
          ),
      ]);

    for (var numero = 1; numero <= _totalSeries; numero++) {
      _campos[numero] = _CamposSerie.desde(
        confirmada: _confirmadas[numero],
        planificada: _planificadaDe(numero),
        anterior: _confirmadas[numero - 1],
      );
    }

    final minutos =
        widget.ejercicio.minutosRealizados ??
        widget.ejercicio.minutosPlanificados;
    _minutos.text = minutos == null ? '' : _numero(minutos);
  }

  /// Los campos de esa serie, creandolos si faltaran.
  ///
  /// Antes era `_campos[numero]!`, y cualquier desajuste entre lo que se pinta
  /// y lo que hay preparado se convertia en una pantalla roja a mitad del
  /// entrenamiento. Una serie sin campos es recuperable: se crea vacia.
  _CamposSerie _camposDe(int numero) => _campos.putIfAbsent(
    numero,
    () => _CamposSerie.desde(
      confirmada: _confirmadas[numero],
      planificada: _planificadaDe(numero),
      anterior: _confirmadas[numero - 1],
    ),
  );

  @override
  void dispose() {
    for (final campos in _campos.values) {
      campos.dispose();
    }
    _minutos.dispose();
    super.dispose();
  }

  SeriePlanificada? _planificadaDe(int numero) =>
      widget.ejercicio.series.where((s) => s.numeroSerie == numero).firstOrNull;

  /// Si en esa serie hay que poner el peso: cuando el entrenador lo
  /// planifico. En peso corporal no hay nada que pesar. Una serie de mas no
  /// tiene plan propio y sigue a la ultima planificada.
  bool _pesoObligatorio(int numero) {
    final plan =
        _planificadaDe(numero) ??
        (widget.ejercicio.series.isEmpty ? null : widget.ejercicio.series.last);
    return plan?.pesoPlanificado != null;
  }

  /// Lo escrito en esa serie, o el aviso de lo que le falta.
  ///
  /// Peticion de Aimar (2026-11-12): **reps y RIR siempre, y el peso si estaba
  /// planificado**. Sin uno de ellos el registro no sirve para comparar con lo
  /// planificado, que es para lo que se registra.
  ({DatosSerieRealizada? serie, String? aviso}) _leerSerie(int numero) {
    final campos = _camposDe(numero);
    final textoPeso = campos.peso.text.trim().replaceAll(',', '.');
    final repeticiones = int.tryParse(campos.repeticiones.text.trim());
    final rir = int.tryParse(campos.rir.text.trim());
    final peso = double.tryParse(textoPeso);

    final aviso = switch (()) {
      _ when repeticiones == null =>
        'Pon cuántas repeticiones hiciste en la serie $numero.',
      _ when rir == null => 'Pon el RIR de la serie $numero.',
      _ when rir < 0 || rir > 10 => 'El RIR de la serie $numero va de 0 a 10.',
      _ when peso == null && _pesoObligatorio(numero) =>
        'Pon el peso que usaste en la serie $numero.',
      _ when peso == null && textoPeso.isNotEmpty =>
        'El peso de la serie $numero no es un número.',
      _ => null,
    };
    if (aviso != null) return (serie: null, aviso: aviso);

    return (
      serie: DatosSerieRealizada(
        numeroSerie: numero,
        repeticiones: repeticiones!,
        peso: peso,
        rir: rir,
      ),
      aviso: null,
    );
  }

  /// Una fila sin nada escrito: la serie no se ha hecho.
  bool _filaVacia(int numero) {
    final campos = _camposDe(numero);
    return [
      campos.peso,
      campos.repeticiones,
      campos.rir,
    ].every((c) => c.text.trim().isEmpty);
  }

  Future<void> _confirmarSerie(int numero) async {
    final (:serie, :aviso) = _leerSerie(numero);
    if (serie == null) {
      _avisar(aviso!);
      return;
    }

    final pendientes = {..._confirmadas, numero: serie};

    final resultado = await ref
        .read(controladorRegistroSesionProvider.notifier)
        .registrarFuerza(
          ejercicioPlanificadoId: widget.ejercicio.id,
          series: pendientes.values.toList()
            ..sort((a, b) => a.numeroSerie.compareTo(b.numeroSerie)),
          planningId: widget.planningId,
        );
    if (!mounted || resultado.esFallo) return;

    // Que se note en la mano, no solo en la pantalla: mas fuerte si mejora.
    // En la web solo vibra en Android; en el resto no hace nada.
    if (_mejoraDe(serie) != null) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    setState(() {
      _confirmadas[numero] = serie;
      _guardadas.add(numero);
    });
  }

  /// Lo que hizo el cliente la ultima vez en este ejercicio, si la pantalla
  /// sabe de que sesion viene. Si no carga, simplemente no hay insignias.
  ReferenciaAnterior? get _ultimaVez {
    final sesion = widget.sesion;
    if (sesion == null) return null;
    return ref
        .watch(referenciasDeSesionProvider(widget.planningId, sesion.orden))
        .value?[widget.ejercicio.ejercicioId];
  }

  /// Si [serie] supera a la misma serie de la ultima vez.
  Mejora? _mejoraDe(DatosSerieRealizada serie) => mejoraDeLaSerie(
    ejercicio: widget.ejercicio.ejercicio?.nombre ?? '',
    repeticiones: serie.repeticiones,
    peso: serie.peso,
    anterior: _ultimaVez?.serieNumero(serie.numeroSerie),
    porLado: widget.ejercicio.ejercicio?.pesoPorLado ?? false,
    deLaSemanaPasada: _ultimaVez?.esSemanaAnterior ?? false,
    fechaAnterior: _ultimaVez?.fecha,
    alFallo: widget.ejercicio.series.any(
      (s) => s.numeroSerie == serie.numeroSerie && s.alFallo,
    ),
    anteriorAlFallo: _ultimaVez?.serieAlFallo(serie.numeroSerie) ?? false,
  );

  /// Apaga el check de una serie ya confirmada en cuanto se toca uno de sus
  /// campos.
  ///
  /// POR QUE: confirmar guarda, pero despues el cliente corrige un peso y el
  /// check seguia verde, diciendo que lo que se ve es lo que esta guardado
  /// cuando ya no lo era. Apagarlo es la senal de "esto lo has cambiado y falta
  /// confirmarlo". Lo guardado antes **no se pierde**: sigue en la base de
  /// datos hasta que se vuelva a confirmar, o se guarde con el boton de
  /// "Guardar y siguiente", que recoge lo escrito aunque no tenga check.
  void _alEditarSerie(int numero) {
    if (!_confirmadas.containsKey(numero)) return;
    setState(() => _confirmadas.remove(numero));
  }

  /// Guarda de golpe lo que haya escrito y pasa al siguiente ejercicio.
  ///
  /// POR QUE: el check verde de cada serie confirma una y deja ver que quedo
  /// guardada, pero no puede ser la **unica** forma de guardar. El cliente
  /// rellena las series, pulsa "Guardar y siguiente ejercicio" y da por hecho
  /// que con eso vale; si no, pierde el entrenamiento sin enterarse.
  ///
  /// Una fila vacia es una serie que no se ha hecho, y dejar un ejercicio a
  /// medias es valido: se salta. Una fila **a medias** no: se avisa de lo que
  /// le falta y no se sigue, igual que al confirmarla.
  Future<void> _guardarYSiguiente() async {
    final pendientes = <int, DatosSerieRealizada>{..._confirmadas};
    final numeros = _campos.keys.toList()..sort();
    for (final numero in numeros) {
      if (_confirmadas.containsKey(numero) || _filaVacia(numero)) continue;
      final (:serie, :aviso) = _leerSerie(numero);
      if (serie == null) {
        _avisar(aviso!);
        return;
      }
      pendientes[numero] = serie;
    }

    // Sin nada que guardar se pasa de largo: el cliente puede saltarse un
    // ejercicio, y avisar de un error aqui seria mentir.
    if (pendientes.isEmpty) {
      _siguiente();
      return;
    }

    final resultado = await ref
        .read(controladorRegistroSesionProvider.notifier)
        .registrarFuerza(
          ejercicioPlanificadoId: widget.ejercicio.id,
          series: pendientes.values.toList()
            ..sort((a, b) => a.numeroSerie.compareTo(b.numeroSerie)),
          planningId: widget.planningId,
        );
    if (!mounted || resultado.esFallo) return;

    setState(() {
      _confirmadas
        ..clear()
        ..addAll(pendientes);
      _guardadas.addAll(pendientes.keys);
    });
    _siguiente();
  }

  Future<void> _guardarCardio() async {
    final minutos = double.tryParse(_minutos.text.trim().replaceAll(',', '.'));
    final resultado = await ref
        .read(controladorRegistroSesionProvider.notifier)
        .registrarCardio(
          ejercicioPlanificadoId: widget.ejercicio.id,
          minutos: minutos,
          planningId: widget.planningId,
        );
    if (!mounted || resultado.esFallo) return;

    _siguiente();
  }

  /// Pasa al siguiente ejercicio de la sesion.
  ///
  /// Si era el ultimo, **celebra la sesion terminada** y desde ahi se vuelve
  /// al planning, no a la pantalla de la sesion: el cliente ha terminado y lo
  /// que quiere ver es lo que ha hecho y como queda su semana, no la lista de
  /// ejercicios que acaba de completar.
  void _siguiente() {
    final lista = _ejerciciosDeLaSesion;
    final indice = _indiceActual;
    if (lista == null || indice == null || indice + 1 >= lista.length) {
      final sesion = widget.sesion;
      context.go(
        sesion == null
            // Suelto, sin sesion que resumir: al planning. Al dia que se
            // acaba de terminar, no al siguiente: ver
            // `Rutas.inicioClienteEnDia`.
            ? Rutas.inicioClienteEnDia(null)
            : Rutas.sesionCompletada(widget.planningId, sesion.id),
      );
      return;
    }

    // Encadenar ejercicios no debe llenar el historial: el atras tiene que
    // llevar de vuelta a donde se empezo, no al ejercicio anterior. Por eso se
    // arrastra el origen de ruta en ruta.
    final sesion = widget.sesion;
    if (sesion == null) return;
    context.go(
      Rutas.conVuelta(
        Rutas.registroDeEjercicio(
          widget.planningId,
          sesion.id,
          lista[indice + 1].id,
        ),
        GoRouterState.of(context).uri.queryParameters[Rutas.paramVolver],
      ),
    );
  }

  List<EjercicioPlanificado>? get _ejerciciosDeLaSesion =>
      widget.sesion?.bloques.expand((b) => b.ejercicios).toList();

  /// El bloque al que salta el siguiente ejercicio, **solo si cambia de
  /// bloque**; `null` si sigue en el mismo o si ya no hay siguiente.
  ///
  /// POR QUE: el entrenamiento se piensa por bloques —calentar, luego fuerza—,
  /// y el cliente no tenia forma de saber que estaba cerrando uno. El boton lo
  /// dice antes de pulsarlo.
  BloqueEjercicio? get _bloqueQueEmpieza {
    final sesion = widget.sesion;
    final lista = _ejerciciosDeLaSesion;
    final indice = _indiceActual;
    if (sesion == null || lista == null || indice == null) return null;
    if (indice + 1 >= lista.length) return null;

    final siguiente = lista[indice + 1];
    if (siguiente.bloqueId == widget.ejercicio.bloqueId) return null;
    return sesion.bloques.where((b) => b.id == siguiente.bloqueId).firstOrNull;
  }

  int? get _indiceActual {
    final lista = _ejerciciosDeLaSesion;
    if (lista == null) return null;
    final indice = lista.indexWhere((e) => e.id == widget.ejercicio.id);
    return indice < 0 ? null : indice;
  }

  /// La nota que el entrenador dejo en el bloque de este ejercicio.
  ///
  /// El diseno la llama "Nota de Aimar". En el modelo no hay notas por
  /// ejercicio: las notas viven en el **bloque** (entidad 4), asi que es esa la
  /// que se muestra.
  String? get _notaDelBloque => widget.sesion?.bloques
      .where((b) => b.ejercicios.any((e) => e.id == widget.ejercicio.id))
      .map((b) => b.notas)
      .firstOrNull;

  void _avisar(String mensaje) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(duration: Avisos.duracion, content: Text(mensaje)));

  void _verVideo(String url) {
    final incrustada = VideoEjemplo.urlIncrustada(url);
    if (incrustada == null || !ReproductorVideo.estaSoportado) {
      _avisar('Ese vídeo no se puede reproducir aquí: $url');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(Tokens.margenPantalla),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: ReproductorVideo(url: incrustada),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(controladorRegistroSesionProvider);
    final lista = _ejerciciosDeLaSesion;
    final indice = _indiceActual;

    return PantallaConNavegacion(
      seccion: SeccionDeNavegacion.inicio,
      appBar: AppBar(
        leading: const BotonAtras(alternativa: Rutas.inicioCliente),
        titleSpacing: 0,
        title: Text(
          lista == null || indice == null
              ? widget.ejercicio.ejercicio?.nombre ?? 'Ejercicio'
              : '${widget.sesion!.nombre} · Ejercicio ${indice + 1} de '
                    '${lista.length}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        actions: [
          if (lista != null && indice != null)
            Padding(
              padding: const EdgeInsets.only(right: Tokens.margenPantalla),
              child: _PuntosDeProgreso(total: lista.length, actual: indice),
            ),
        ],
      ),
      cuerpo: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Tokens.margenPantalla,
            8,
            Tokens.margenPantalla,
            24,
          ),
          children: [
            _Encabezado(ejercicio: widget.ejercicio, onVerVideo: _verVideo),
            const SizedBox(height: Tokens.separacionBloques),
            if (_vaPorMinutos)
              _Cardio(
                controlador: _minutos,
                planificados: widget.ejercicio.minutosPlanificados,
                error: estado.errorDelCampo('minutos'),
              )
            else
              for (var numero = 1; numero <= _totalSeries; numero++) ...[
                _TarjetaSerie(
                  numero: numero,
                  campos: _camposDe(numero),
                  planificada: _planificadaDe(numero),
                  porLado: widget.ejercicio.ejercicio?.pesoPorLado ?? false,
                  confirmada: _confirmadas.containsKey(numero),
                  // Solo con el check encendido: lo que hay escrito sin
                  // confirmar todavia no es una marca.
                  mejora: switch (_confirmadas[numero]) {
                    final serie? => _mejoraDe(serie),
                    null => null,
                  },
                  habilitado: !estado.enCurso,
                  onEditar: () => _alEditarSerie(numero),
                  onConfirmar: () => _confirmarSerie(numero),
                  onQuitar: !estado.enCurso && _sePuedeQuitar(numero)
                      ? () => _quitarSerie(numero)
                      : null,
                ),
                const SizedBox(height: 10),
              ],
            if (!_vaPorMinutos) ...[
              TextButton.icon(
                key: const Key('boton_serie_extra'),
                onPressed: estado.enCurso ? null : _anadirSerieExtra,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Añadir una serie de más'),
              ),
              if (widget.ejercicio.descansoPlanificadoSeg case final descanso?)
                _Descanso(segundos: descanso),
            ],
            if (_notaDelBloque case final nota?) ...[
              const SizedBox(height: Tokens.separacionBloques),
              _NotaDelEntrenador(nota: nota),
            ],
            if (estado.errorGeneral case final mensaje?) ...[
              const SizedBox(height: 12),
              Text(
                mensaje,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Tokens.peligro),
              ),
            ],
          ],
        ),
      ),
      ctaInferior: SafeArea(
        top: false,
        child: BotonCta(
          key: Key(
            _vaPorMinutos
                ? 'boton_guardar_cardio'
                : 'boton_siguiente_ejercicio',
          ),
          etiqueta: _vaPorMinutos
              ? 'Guardar minutos'
              : switch ((
                  lista != null && indice != null && indice + 1 < lista.length,
                  _bloqueQueEmpieza,
                )) {
                  (true, final bloque?) =>
                    'Guardar y comenzar el bloque ${bloque.tipo.etiqueta}',
                  (true, _) => 'Guardar y siguiente ejercicio',
                  _ => 'Terminar ejercicio',
                },
          cargando: estado.enCurso,
          onPulsar: _vaPorMinutos ? _guardarCardio : _guardarYSiguiente,
        ),
      ),
    );
  }

  /// El cliente puede hacer una serie mas de las previstas: es un dato valido,
  /// no un error que haya que impedir.
  void _anadirSerieExtra() {
    final numero = _totalSeries + 1;
    final previa = _campos[numero - 1];
    setState(() {
      // Basta con crear sus campos: `_totalSeries` cuenta tambien las series
      // que solo existen en el mapa de campos.
      //
      // Se copia lo que hay escrito en la serie anterior, confirmado o no: una
      // serie de mas suele repetir el mismo peso, y lo contrario obliga a
      // teclearlo todo otra vez en mitad del entrenamiento.
      _campos[numero] = _CamposSerie(
        peso: TextEditingController(text: previa?.peso.text ?? ''),
        repeticiones: TextEditingController(
          text: previa?.repeticiones.text ?? '',
        ),
        rir: TextEditingController(text: previa?.rir.text ?? ''),
      );
    });
  }

  /// Si esa serie se puede quitar.
  ///
  /// Las **planificadas no**: las pone el entrenador y el cliente no decide que
  /// desaparezcan de su plan. Las de mas si, mientras no esten confirmadas: una
  /// vez registradas viven en `series_realizadas`, que a proposito no tiene
  /// `delete` (lo registrado es historico, se corrige y no se borra).
  ///
  /// Y solo la **ultima**: quitar una de en medio dejaria un hueco en la
  /// numeracion, y las series se recorren del 1 al total.
  bool _sePuedeQuitar(int numero) =>
      numero == _totalSeries &&
      numero > widget.ejercicio.series.length &&
      !_guardadas.contains(numero);

  void _quitarSerie(int numero) {
    setState(() => _campos.remove(numero)?.dispose());
  }
}

/// Campos de una serie. Se agrupan para poder crearlos y liberarlos juntos.
class _CamposSerie {
  _CamposSerie({
    required this.peso,
    required this.repeticiones,
    required this.rir,
  });

  /// Arranca con lo mejor que haya: lo ya registrado, si no lo planificado, y
  /// si no lo de la serie anterior. Teclear en el gimnasio cuesta.
  factory _CamposSerie.desde({
    required DatosSerieRealizada? confirmada,
    required SeriePlanificada? planificada,
    required DatosSerieRealizada? anterior,
  }) {
    if (confirmada != null) {
      return _CamposSerie(
        peso: TextEditingController(
          text: confirmada.peso == null ? '' : _numero(confirmada.peso!),
        ),
        repeticiones: TextEditingController(text: '${confirmada.repeticiones}'),
        rir: TextEditingController(
          text: confirmada.rir == null ? '' : '${confirmada.rir}',
        ),
      );
    }
    if (planificada != null) {
      return _CamposSerie(
        peso: TextEditingController(
          text: planificada.pesoPlanificado == null
              ? ''
              : _numero(planificada.pesoPlanificado!),
        ),
        // Al fallo, en blanco: rellenarlas con un numero seria volver al
        // problema del 100, que el cliente lo tome como objetivo. Las
        // repeticiones son obligatorias, asi que apuntara las que hizo.
        repeticiones: TextEditingController(
          text: planificada.alFallo
              ? ''
              : '${planificada.repeticionesPlanificadas}',
        ),
        rir: TextEditingController(
          text: planificada.alFallo
              ? '0'
              : planificada.rirPlanificado == null
              ? ''
              : '${planificada.rirPlanificado}',
        ),
      );
    }
    return _CamposSerie(
      peso: TextEditingController(
        text: anterior?.peso == null ? '' : _numero(anterior!.peso!),
      ),
      repeticiones: TextEditingController(
        text: anterior == null ? '' : '${anterior.repeticiones}',
      ),
      rir: TextEditingController(
        text: anterior?.rir == null ? '' : '${anterior!.rir}',
      ),
    );
  }

  final TextEditingController peso;
  final TextEditingController repeticiones;
  final TextEditingController rir;

  void dispose() {
    peso.dispose();
    repeticiones.dispose();
    rir.dispose();
  }
}

class _Encabezado extends ConsumerWidget {
  const _Encabezado({required this.ejercicio, required this.onVerVideo});

  final EjercicioPlanificado ejercicio;
  final ValueChanged<String> onVerVideo;

  static const double lado = 100;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    final ficha = ejercicio.ejercicio;
    final descripcion = switch (ficha?.descripcion.trim()) {
      final texto? when texto.isNotEmpty => texto,
      _ => null,
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MiniaturaEjercicio(
          ejercicio: ficha,
          lado: lado,
          radio: Tokens.radioTarjeta,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ficha?.resumenMuscular case final musculatura?) ...[
                Pastilla(texto: musculatura, color: Tokens.secundario),
                const SizedBox(height: 8),
              ],
              Text(ficha?.nombre ?? 'Ejercicio', style: textos.titleLarge),
              // Video a la izquierda y descripcion a la derecha, cada uno solo
              // si existe: la descripcion es opcional y hay ejercicios sin
              // video. `Wrap` y no `Row`: junto a la miniatura, en un movil
              // estrecho los dos no siempre caben en una linea.
              if (ficha?.videoEjemploUrl != null || descripcion != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (ficha?.videoEjemploUrl case final url?)
                      _BotonEncabezado(
                        clave: const Key('boton_ver_video'),
                        icono: Icons.play_circle_outline,
                        texto: 'Vídeo',
                        onPulsar: () => onVerVideo(url),
                      ),
                    if (descripcion case final texto?)
                      _BotonEncabezado(
                        clave: const Key('boton_ver_descripcion'),
                        icono: Icons.notes_outlined,
                        texto: 'Descripción',
                        onPulsar: () => _verDescripcion(
                          context,
                          nombre: ficha?.nombre ?? 'Ejercicio',
                          descripcion: texto,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// La explicacion del ejercicio, la misma que "Cómo se ejecuta" en su ficha de
/// la biblioteca. En una hoja y no navegando a la ficha: el cliente esta a
/// mitad de registrar las series y tiene que volver a ellas sin perder nada.
void _verDescripcion(
  BuildContext context, {
  required String nombre,
  required String descripcion,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (contexto) {
      final textos = Theme.of(contexto).textTheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(contexto).height * 0.8,
          ),
          child: SingleChildScrollView(
            key: const Key('hoja_descripcion'),
            padding: const EdgeInsets.all(Tokens.margenPantalla),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: textos.titleLarge),
                const SizedBox(height: 4),
                Text('Cómo se ejecuta', style: textos.labelLarge),
                const SizedBox(height: 12),
                Text(descripcion, style: textos.bodyMedium),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _BotonEncabezado extends StatelessWidget {
  const _BotonEncabezado({
    required this.clave,
    required this.icono,
    required this.texto,
    required this.onPulsar,
  });

  final Key clave;
  final IconData icono;
  final String texto;
  final VoidCallback onPulsar;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: clave,
    onPressed: onPulsar,
    icon: Icon(icono, size: 18),
    label: Text(texto),
    // Mas bajos que los del tema (48): van junto al nombre, no son la accion
    // principal de la pantalla.
    style: OutlinedButton.styleFrom(
      foregroundColor: Tokens.acento,
      minimumSize: const Size(0, 38),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      visualDensity: VisualDensity.compact,
    ),
  );
}

class _TarjetaSerie extends StatelessWidget {
  const _TarjetaSerie({
    required this.numero,
    required this.campos,
    required this.planificada,
    required this.porLado,
    required this.confirmada,
    required this.habilitado,
    required this.onEditar,
    required this.onConfirmar,
    this.mejora,
    this.onQuitar,
  });

  final int numero;
  final _CamposSerie campos;

  /// Si esta serie, ya confirmada, supera a la de la ultima vez.
  final Mejora? mejora;
  final SeriePlanificada? planificada;

  /// Si el peso de este ejercicio se cuenta por lado. Solo cambia el texto del
  /// plan: lo que el cliente escribe es el peso de un lado, igual que el plan.
  final bool porLado;
  final bool confirmada;
  final bool habilitado;

  /// Se avisa en cuanto se toca cualquiera de los tres campos, para que la
  /// pantalla apague el check si estaba encendido.
  final VoidCallback onEditar;
  final VoidCallback onConfirmar;

  /// Solo llega en la serie de mas que todavia se puede deshacer; ver
  /// `_sePuedeQuitar`.
  final VoidCallback? onQuitar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Tarjeta(
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Serie $numero', style: textos.titleMedium),
              const Spacer(),
              // Lo planificado, en ambar y sin posibilidad de editarlo aqui.
              if (planificada case final plan?)
                Text(
                  _resumenPlan(plan, porLado: porLado),
                  style: textos.bodySmall?.copyWith(color: Tokens.secundario),
                ),
              if (onQuitar case final quitar?) ...[
                const SizedBox(width: 4),
                IconButton(
                  key: Key('quitar_serie_$numero'),
                  tooltip: 'Quitar esta serie',
                  icon: const Icon(Icons.close, size: 18),
                  visualDensity: VisualDensity.compact,
                  onPressed: quitar,
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _CampoSerie(
                  etiqueta: 'Kg',
                  controlador: campos.peso,
                  clave: Key('peso_serie_$numero'),
                  habilitado: habilitado,
                  onCambio: onEditar,
                  decimal: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CampoSerie(
                  etiqueta: 'Reps',
                  controlador: campos.repeticiones,
                  clave: Key('reps_serie_$numero'),
                  habilitado: habilitado,
                  onCambio: onEditar,
                  pista: planificada?.alFallo ?? false ? 'Al fallo' : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CampoSerie(
                  etiqueta: 'RIR',
                  controlador: campos.rir,
                  clave: Key('rir_serie_$numero'),
                  habilitado: habilitado,
                  onCambio: onEditar,
                ),
              ),
              const SizedBox(width: 10),
              _BotonCheck(
                clave: Key('confirmar_serie_$numero'),
                confirmada: confirmada,
                onPulsar: habilitado ? onConfirmar : null,
              ),
            ],
          ),
          // En su propia linea: dice respecto a que, y con el plan al lado
          // no cabria en un movil.
          if (mejora case final m?) ...[
            const SizedBox(height: 10),
            _InsigniaMejora(clave: Key('mejora_serie_$numero'), mejora: m),
          ],
        ],
      ),
    );
  }

  static String _resumenPlan(SeriePlanificada plan, {required bool porLado}) =>
      plan.alFallo
      // "Al fallo" ya dice RIR 0: repetirlo sobra.
      ? [
          'Plan: ',
          if (plan.pesoPlanificado case final peso?)
            '${_numero(peso)} kg${porLado ? ' por lado' : ''} · ',
          'al fallo',
        ].join()
      : [
          'Plan: ',
          if (plan.pesoPlanificado case final peso?)
            '${_numero(peso)} kg${porLado ? ' por lado' : ''} × ',
          '${plan.repeticionesPlanificadas}',
          if (plan.rirPlanificado case final rir?) ' · RIR $rir',
        ].join();
}

class _CampoSerie extends StatelessWidget {
  const _CampoSerie({
    required this.etiqueta,
    required this.controlador,
    required this.clave,
    required this.habilitado,
    required this.onCambio,
    this.decimal = false,
    this.pista,
  });

  final String etiqueta;
  final TextEditingController controlador;
  final Key clave;
  final bool habilitado;

  /// Lo que se ve con el campo vacio: "Al fallo" en una serie al fallo, que
  /// empieza en blanco.
  final String? pista;

  /// Se avisa en cada tecla: es lo que apaga el check de una serie ya
  /// confirmada.
  final VoidCallback onCambio;
  final bool decimal;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: textos.labelSmall),
        const SizedBox(height: 4),
        TextField(
          key: clave,
          controller: controlador,
          enabled: habilitado,
          onChanged: (_) => onCambio(),
          textAlign: TextAlign.center,
          style: textos.titleMedium,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              decimal ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]'),
            ),
          ],
          decoration: InputDecoration(
            isDense: true,
            hintText: pista,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 14,
              horizontal: 8,
            ),
          ),
        ),
      ],
    );
  }
}

/// El check de una serie. Al confirmarla, se llena de verde con un rebote:
/// la serie hecha se celebra en pequeño. Solo al pasar de apagado a
/// encendido, no al abrir un ejercicio ya registrado.
class _BotonCheck extends StatefulWidget {
  const _BotonCheck({
    required this.clave,
    required this.confirmada,
    required this.onPulsar,
  });

  final Key clave;
  final bool confirmada;
  final VoidCallback? onPulsar;

  @override
  State<_BotonCheck> createState() => _BotonCheckState();
}

class _BotonCheckState extends State<_BotonCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rebote = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  late final Animation<double> _escala = TweenSequence([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.18,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.18,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.elasticOut)),
      weight: 65,
    ),
  ]).animate(_rebote);

  @override
  void didUpdateWidget(covariant _BotonCheck anterior) {
    super.didUpdateWidget(anterior);
    if (!anterior.confirmada &&
        widget.confirmada &&
        !MediaQuery.disableAnimationsOf(context)) {
      _rebote.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _rebote.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final confirmada = widget.confirmada;
    return ScaleTransition(
      scale: _escala,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: confirmada ? Tokens.exito : Tokens.superficie2,
          borderRadius: BorderRadius.circular(Tokens.radioBoton),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: widget.clave,
            onTap: widget.onPulsar,
            borderRadius: BorderRadius.circular(Tokens.radioBoton),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (hijo, animacion) =>
                  ScaleTransition(scale: animacion, child: hijo),
              child: Icon(
                Icons.check,
                // Clave distinta por estado: si no, el switcher no ve cambio.
                key: ValueKey(confirmada),
                color: confirmada ? const Color(0xFF05240F) : Tokens.textoTenue,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Mejora: +2,5 kg respecto a la semana pasada (60 kg)", bajo la serie
/// confirmada que supera a la de la ultima vez. Dice respecto a que y desde
/// donde se parte: el cliente no tiene por que recordar lo que hizo.
class _InsigniaMejora extends StatelessWidget {
  const _InsigniaMejora({required this.clave, required this.mejora});

  final Key clave;
  final Mejora mejora;

  @override
  Widget build(BuildContext context) {
    final unidad = unidadDe(mejora);
    final insignia = Container(
      key: clave,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Tokens.exito.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(Tokens.radioBoton),
        border: Border.all(color: Tokens.exito.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.trending_up, size: 16, color: Tokens.exito),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Mejora: +${kg(mejora.diferencia)} $unidad respecto '
              '${respectoA(mejora)} (${kg(mejora.antes)} $unidad)',
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: Tokens.exito),
            ),
          ),
        ],
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return insignia;
    return insignia
        .animate()
        .fadeIn(duration: 200.ms)
        .scaleXY(begin: 0.85, duration: 450.ms, curve: Curves.elasticOut);
  }
}

class _Descanso extends StatelessWidget {
  const _Descanso({required this.segundos});

  final int segundos;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.schedule, size: 16, color: Tokens.textoTenue),
        const SizedBox(width: 6),
        Text(
          'Descanso recomendado: $segundos s entre series',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class _NotaDelEntrenador extends StatelessWidget {
  const _NotaDelEntrenador({required this.nota});

  final String nota;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Tarjeta(
      hijo: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: Tokens.acentoSuave,
            child: const Text(
              'A',
              style: TextStyle(color: Tokens.acento, fontSize: 12),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: textos.bodyMedium,
                children: [
                  const TextSpan(
                    text: 'Nota del entrenador: ',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(
                    text: nota,
                    style: const TextStyle(color: Tokens.textoSuave),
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

class _Cardio extends StatelessWidget {
  const _Cardio({
    required this.controlador,
    required this.planificados,
    required this.error,
  });

  final TextEditingController controlador;
  final double? planificados;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Tarjeta(
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Minutos', style: textos.titleMedium),
              const Spacer(),
              if (planificados case final previstos?)
                Text(
                  'Plan: ${_numero(previstos)} min',
                  style: textos.bodySmall?.copyWith(color: Tokens.secundario),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('campo_minutos'),
            controller: controlador,
            textAlign: TextAlign.center,
            style: textos.headlineSmall,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            decoration: InputDecoration(suffixText: 'min', errorText: error),
          ),
        ],
      ),
    );
  }
}

/// Puntos de progreso de la cabecera: uno por ejercicio de la sesion.
class _PuntosDeProgreso extends StatelessWidget {
  const _PuntosDeProgreso({required this.total, required this.actual});

  final int total;
  final int actual;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < total; i++)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Container(
            width: i <= actual ? 16 : 10,
            height: 4,
            decoration: BoxDecoration(
              color: i <= actual ? Tokens.acento : Tokens.superficie3,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
    ],
  );
}

String _numero(double valor) => valor == valor.roundToDouble()
    ? valor.toStringAsFixed(0)
    : valor.toStringAsFixed(1);
