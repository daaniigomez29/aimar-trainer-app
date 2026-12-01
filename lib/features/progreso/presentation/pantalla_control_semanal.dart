import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aimar_trainer_app/core/enrutado/rutas.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/componentes.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/navegacion.dart';
import 'package:aimar_trainer_app/core/theme/tokens.dart';
import 'package:aimar_trainer_app/features/clientes/application/controlador_clientes.dart';
import 'package:aimar_trainer_app/features/progreso/application/controlador_control_semanal.dart';
import 'package:aimar_trainer_app/features/progreso/application/controlador_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/datos_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/medidas.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/confirmacion_guardado.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/widgets/fotos_progreso.dart';

/// Control semanal en dos pasos (`docs/ui-design.md`, 6.3).
///
/// **Siguen siendo dos guardados independientes**, como manda el modelo de
/// dominio: "Continuar" guarda las medidas y pasa al check-in; el boton del
/// paso 2 guarda el check-in. Si el cliente abandona entre medias, lo del paso 1
/// ya esta guardado. Lo unico que cambia respecto a la version anterior es que
/// no se ven los dos formularios a la vez.
///
/// La flecha atras del paso 2 vuelve al 1 **sin perder nada**: los controladores
/// de texto viven en este estado, no en cada paso.
class PantallaControlSemanal extends ConsumerStatefulWidget {
  const PantallaControlSemanal({required this.clienteId, super.key});

  final String clienteId;

  @override
  ConsumerState<PantallaControlSemanal> createState() =>
      _PantallaControlSemanalState();
}

class _PantallaControlSemanalState
    extends ConsumerState<PantallaControlSemanal> {
  // --- Paso 1: medidas ---
  final _peso = TextEditingController();
  final _pecho = TextEditingController();
  final _cintura = TextEditingController();
  final _cadera = TextEditingController();
  final _cuadriceps = TextEditingController();
  final _brazos = TextEditingController();

  // --- Paso 2: check-in ---
  final _horasSueno = TextEditingController();
  final _notas = TextEditingController();
  static const int _valorNeutro = 5;
  int _estres = _valorNeutro;
  int _agujetas = _valorNeutro;
  int _fatiga = _valorNeutro;

  int _paso = 0;
  DateTime? _fecha;

  /// De que registro se volcaron los campos, para no pisar lo que el cliente
  /// esta escribiendo cada vez que el provider emite.
  String? _idMedidas;
  String? _idCheckin;
  DateTime? _fechaCargada;

  /// Errores por campo, todos a la vez, y cada uno bajo su campo. Antes un
  /// valor mal escrito o fuera de rango salia como un unico aviso abajo del
  /// todo, sin decir que campo era, y obligaba a bajar para verlo.
  Map<String, String> _errores = const {};

  @override
  void dispose() {
    for (final controlador in [
      _peso,
      _pecho,
      _cintura,
      _cadera,
      _cuadriceps,
      _brazos,
      _horasSueno,
      _notas,
    ]) {
      controlador.dispose();
    }
    super.dispose();
  }

  void _volcarMedidas(RegistroMedidas? registro, DateTime fecha) {
    _idMedidas = registro?.id;
    _fechaCargada = fecha;
    _peso.text = registro == null ? '' : _numero(registro.pesoKg);
    _pecho.text = _opcional(registro?.pechoCm);
    _cintura.text = _opcional(registro?.cinturaCm);
    _cadera.text = _opcional(registro?.caderaCm);
    _cuadriceps.text = _opcional(registro?.cuadricepsCm);
    _brazos.text = _opcional(registro?.brazosCm);
  }

  void _volcarCheckin(CheckinRecuperacion? checkin) {
    _idCheckin = checkin?.id;
    _horasSueno.text = checkin == null ? '' : _numero(checkin.horasSueno);
    _notas.text = checkin?.notas ?? '';
    _estres = checkin?.estres ?? _valorNeutro;
    _agujetas = checkin?.agujetas ?? _valorNeutro;
    _fatiga = checkin?.fatiga ?? _valorNeutro;
  }

  Future<void> _elegirFecha(DateTime actual) async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: actual,
      firstDate: DateTime(actual.year - 2),
      lastDate: DateTime.now(),
      helpText: 'Día del control',
    );
    if (elegida != null && mounted) {
      setState(
        () => _fecha = DateTime(elegida.year, elegida.month, elegida.day),
      );
    }
  }

  /// Lo que hay escrito en las medidas de [fecha].
  /// Lo escrito en las medidas de [fecha], o `null` si algun campo esta mal,
  /// dejando marcados **todos** los que lo esten.
  ///
  /// Un campo con algo que no es un numero ya no pasa por vacio: antes las
  /// letras se descartaban sin avisar y el dato no se guardaba.
  DatosRegistroMedidas? _leerMedidas(DateTime fecha) {
    final errores = <String, String>{};
    double? numero(String campo, TextEditingController controlador) {
      final (:valor, :valido) = _leerNumero(controlador.text);
      if (!valido) errores[campo] = _noEsUnNumero;
      return valor;
    }

    final datos = DatosRegistroMedidas(
      clienteId: widget.clienteId,
      fecha: fecha,
      pesoKg: numero('pesoKg', _peso),
      pechoCm: numero('pechoCm', _pecho),
      cinturaCm: numero('cinturaCm', _cintura),
      caderaCm: numero('caderaCm', _cadera),
      cuadricepsCm: numero('cuadricepsCm', _cuadriceps),
      brazosCm: numero('brazosCm', _brazos),
    );
    for (final error in datos.errores()) {
      // Si no es un numero, ese es el error que cuenta, no "indica tu peso".
      errores.putIfAbsent(error.campo!, () => error.mensaje);
    }
    setState(() => _errores = errores);
    return errores.isEmpty ? datos : null;
  }

  static const String _noEsUnNumero = 'Escribe solo un número, p. ej. 78,5.';

  /// El numero de [texto]: vacio es `null` y valido; con algo que no se
  /// entiende como numero, `valido` es `false`.
  static ({double? valor, bool valido}) _leerNumero(String texto) {
    final limpio = texto.trim();
    if (limpio.isEmpty) return (valor: null, valido: true);
    final valor = double.tryParse(limpio.replaceAll(',', '.'));
    return (valor: valor, valido: valor != null);
  }

  /// Al tocar un campo marcado, su error se va: ya lo esta corrigiendo.
  void _alEditar(String campo) {
    if (!_errores.containsKey(campo)) return;
    setState(() => _errores = {..._errores}..remove(campo));
  }

  Future<void> _guardarMedidasYContinuar(DateTime fecha) async {
    final datos = _leerMedidas(fecha);
    if (datos == null) return;

    final resultado = await ref
        .read(controladorControlSemanalProvider.notifier)
        .guardarMedidas(datos);
    if (!mounted || resultado.esFallo) return;

    setState(() => _paso = 1);
  }

  Future<void> _guardarCheckin(DateTime fecha) async {
    final (:valor, :valido) = _leerNumero(_horasSueno.text);
    final error = valido
        ? DatosCheckin.validarHorasSueno(valor)?.mensaje
        : _noEsUnNumero.replaceFirst('78,5', '7,5');
    setState(() => _errores = {'horasSueno': ?error});
    if (error != null) return;

    final datos = DatosCheckin(
      clienteId: widget.clienteId,
      fecha: fecha,
      horasSueno: valor,
      estres: _estres,
      agujetas: _agujetas,
      fatiga: _fatiga,
      notas: _notas.text,
    );

    final resultado = await ref
        .read(controladorControlSemanalProvider.notifier)
        .guardarCheckin(datos);
    if (!mounted || resultado.esFallo) return;

    // En el centro y no un aviso abajo: con el aviso, el cliente creia que el
    // boton no habia hecho nada.
    await mostrarGuardadoConExito(
      context,
      texto: 'Check-in guardado correctamente',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ficha = ref.watch(clientePorIdProvider(widget.clienteId));

    return ficha.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('Mi control')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              mensajeDeErrorProgreso(error),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      data: (cliente) {
        // Por defecto, el ultimo dia de control que ha pasado: es el que el
        // cliente viene a rellenar.
        final fecha = _fecha ?? cliente.diaControlPreferido.ultimaFecha();
        final medidas = ref
            .watch(medidasDelDiaProvider(widget.clienteId, fecha))
            .value;
        final checkin = ref
            .watch(checkinDelDiaProvider(widget.clienteId, fecha))
            .value;

        // Se vuelca una sola vez por fecha y registro.
        if (_fechaCargada != fecha || _idMedidas != medidas?.id) {
          _volcarMedidas(medidas, fecha);
        }
        if (_idCheckin != checkin?.id) _volcarCheckin(checkin);

        final estado = ref.watch(controladorControlSemanalProvider);
        final cuerpo = _paso == 0
            ? _PasoMedidas(
                fecha: fecha,
                diaDeControl: cliente.diaControlPreferido.etiqueta,
                campos: _camposMedidas,
                registro: medidas,
                clienteId: widget.clienteId,
                medidasSinGuardar: () => _leerMedidas(fecha),
                errores: _errores,
                onEditar: _alEditar,
                onCambiarFecha: () => _elegirFecha(fecha),
              )
            : _PasoCheckin(
                horasSueno: _horasSueno,
                errorHorasSueno:
                    _errores['horasSueno'] ??
                    estado.errorDelCampo('horasSueno'),
                onEditarHoras: () => _alEditar('horasSueno'),
                notas: _notas,
                estres: _estres,
                agujetas: _agujetas,
                fatiga: _fatiga,
                onEstres: (v) => setState(() => _estres = v),
                onAgujetas: (v) => setState(() => _agujetas = v),
                onFatiga: (v) => setState(() => _fatiga = v),
              );

        return PantallaCliente(
          rutaActual: Rutas.controlCliente,
          appBar: AppBar(
            leading: _paso == 0
                ? null
                : BackButton(
                    key: const Key('boton_volver_a_medidas'),
                    // Vuelve al paso 1 sin perder lo escrito: los campos viven
                    // en este estado, no en el paso.
                    onPressed: () => setState(() => _paso = 0),
                  ),
            title: const Text('Mi control'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: Tokens.margenPantalla),
                child: _Pasos(actual: _paso),
              ),
            ],
          ),
          cuerpo: ListView(
            padding: const EdgeInsets.fromLTRB(
              Tokens.margenPantalla,
              8,
              Tokens.margenPantalla,
              24,
            ),
            children: [
              cuerpo,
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
          ctaInferior: _paso == 0
              ? BotonCta(
                  key: const Key('boton_guardar_medidas'),
                  etiqueta: 'Continuar',
                  cargando: estado.enCurso,
                  onPulsar: () => _guardarMedidasYContinuar(fecha),
                )
              : BotonCta(
                  key: const Key('boton_guardar_checkin'),
                  etiqueta: 'Guardar check-in',
                  cargando: estado.enCurso,
                  onPulsar: () => _guardarCheckin(fecha),
                ),
        );
      },
    );
  }

  /// Nombre (va encima del campo), campo del error, controlador, clave y un
  /// ejemplo del dato (va dentro, como pista).
  List<(String, String, TextEditingController, String, String)>
  get _camposMedidas => [
    // Sin "obligatorio": ya lo dice el texto de encima, y en una columna
    // estrecha partia la etiqueta en dos lineas y descuadraba la fila.
    ('Peso (kg)', 'pesoKg', _peso, 'peso', 'Ej.: 78,5'),
    ('Pecho (cm)', 'pechoCm', _pecho, 'pecho', 'Ej.: 98'),
    ('Cintura (cm)', 'cinturaCm', _cintura, 'cintura', 'Ej.: 82'),
    ('Cadera (cm)', 'caderaCm', _cadera, 'cadera', 'Ej.: 96'),
    ('Cuádriceps (cm)', 'cuadricepsCm', _cuadriceps, 'cuadriceps', 'Ej.: 55'),
    ('Brazos (cm)', 'brazosCm', _brazos, 'brazos', 'Ej.: 34'),
  ];

  static String _opcional(double? valor) => valor == null ? '' : _numero(valor);
}

class _PasoMedidas extends ConsumerWidget {
  const _PasoMedidas({
    required this.fecha,
    required this.diaDeControl,
    required this.campos,
    required this.registro,
    required this.clienteId,
    required this.medidasSinGuardar,
    required this.errores,
    required this.onEditar,
    required this.onCambiarFecha,
  });

  final DateTime fecha;
  final String diaDeControl;
  final List<(String, String, TextEditingController, String, String)> campos;
  final RegistroMedidas? registro;
  final String clienteId;
  final DatosRegistroMedidas? Function() medidasSinGuardar;

  /// Por campo (`pesoKg`, `pechoCm`...).
  final Map<String, String> errores;
  final ValueChanged<String> onEditar;
  final VoidCallback onCambiarFecha;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textos = Theme.of(context).textTheme;
    final estado = ref.watch(controladorControlSemanalProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_comoFecha(fecha), style: textos.headlineMedium),
                  const SizedBox(height: 2),
                  Text(
                    'Día de control: $diaDeControl',
                    style: textos.bodySmall,
                  ),
                ],
              ),
            ),
            TextButton.icon(
              key: const Key('boton_cambiar_fecha_control'),
              onPressed: onCambiarFecha,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: const Text('Cambiar día'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Icon(Icons.straighten, size: 18, color: Tokens.acento),
            const SizedBox(width: 8),
            Text('Medidas corporales', style: textos.titleMedium),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Solo el peso es obligatorio. Deja en blanco lo que no te hayas medido.',
          style: textos.bodySmall,
        ),
        const SizedBox(height: 14),
        // En cuadricula: son numeros de 2 o 3 cifras, y a todo el ancho
        // obligaban a bajar para verlos todos.
        _Cuadricula(
          children: [
            for (final (etiqueta, campo, controlador, clave, ejemplo) in campos)
              _CampoConNombre(
                nombre: etiqueta,
                child: TextField(
                  key: Key('medida_$clave'),
                  controller: controlador,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [_soloNumeros],
                  onChanged: (_) => onEditar(campo),
                  decoration: InputDecoration(
                    hintText: ejemplo,
                    errorText: errores[campo] ?? estado.errorDelCampo(campo),
                    errorMaxLines: 3,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const SizedBox(height: 6),
        // Las fotos no estan en el prototipo, pero si en el dominio (entidad 9):
        // quitarlas seria perder una funcionalidad ya entregada.
        FotosProgreso(
          clienteId: clienteId,
          registro: registro,
          soloLectura: false,
          medidasSinGuardar: medidasSinGuardar,
        ),
      ],
    );
  }
}

class _PasoCheckin extends StatelessWidget {
  const _PasoCheckin({
    required this.horasSueno,
    required this.notas,
    required this.estres,
    required this.agujetas,
    required this.fatiga,
    required this.onEstres,
    required this.onAgujetas,
    required this.onFatiga,
    this.errorHorasSueno,
    this.onEditarHoras,
  });

  final TextEditingController horasSueno;

  /// Las horas de sueño son obligatorias (tambien en la base de datos). Sin
  /// mostrar el error aqui, guardar sin ellas no hacia nada visible.
  final String? errorHorasSueno;
  final VoidCallback? onEditarHoras;
  final TextEditingController notas;
  final int estres;
  final int agujetas;
  final int fatiga;
  final ValueChanged<int> onEstres;
  final ValueChanged<int> onAgujetas;
  final ValueChanged<int> onFatiga;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.self_improvement, size: 18, color: Tokens.acento),
            const SizedBox(width: 8),
            Text('Check-in de recuperación', style: textos.titleMedium),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Cómo ha ido la semana al margen del entrenamiento.',
          style: textos.bodySmall,
        ),
        const SizedBox(height: 16),
        // Media fila: es un numero de una o dos cifras.
        _Cuadricula(
          children: [
            _CampoConNombre(
              nombre: 'Horas de sueño (media de la semana)',
              child: TextField(
                key: const Key('campo_horas_sueno'),
                controller: horasSueno,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [_soloNumeros],
                onChanged: (_) => onEditarHoras?.call(),
                decoration: InputDecoration(
                  hintText: 'Ej.: 7,5',
                  suffixText: 'h',
                  errorText: errorHorasSueno,
                  errorMaxLines: 3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // Escala 1-10, no 0-10: aqui el 1 ya es "nada", al contrario que en el
        // RIR, donde el 0 significa fallo muscular.
        SliderConValor(
          key: const Key('escala_estres'),
          etiqueta: 'Estrés',
          valor: estres.toDouble(),
          minimo: 1,
          maximo: 10,
          divisiones: 9,
          onCambio: (v) => onEstres(v.round()),
        ),
        SliderConValor(
          key: const Key('escala_agujetas'),
          etiqueta: 'Agujetas',
          valor: agujetas.toDouble(),
          minimo: 1,
          maximo: 10,
          divisiones: 9,
          onCambio: (v) => onAgujetas(v.round()),
        ),
        SliderConValor(
          key: const Key('escala_fatiga'),
          etiqueta: 'Fatiga',
          valor: fatiga.toDouble(),
          minimo: 1,
          maximo: 10,
          divisiones: 9,
          onCambio: (v) => onFatiga(v.round()),
        ),
        const SizedBox(height: 10),
        _CampoConNombre(
          nombre: 'Notas (opcional)',
          child: TextField(
            key: const Key('campo_notas_checkin'),
            controller: notas,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Ej.: esta semana he viajado y he dormido peor.',
            ),
          ),
        ),
      ],
    );
  }
}

/// Los dos trazos de la cabecera: en que paso del flujo esta.
class _Pasos extends StatelessWidget {
  const _Pasos({required this.actual});

  final int actual;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 2; i++)
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Container(
            width: 24,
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

String _comoFecha(DateTime fecha) =>
    '${fecha.day.toString().padLeft(2, '0')}/'
    '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';

/// Un campo con su nombre **encima**, siempre a la vista.
///
/// POR QUE: el nombre iba como pista dentro del campo y desaparecia al
/// escribir; con todo relleno ya no se sabia que era cada numero. La pista
/// queda para un ejemplo del dato.
class _CampoConNombre extends StatelessWidget {
  const _CampoConNombre({required this.nombre, required this.child});

  final String nombre;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(nombre, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      child,
    ],
  );
}

/// Solo cifras y separador decimal: las letras ni se pueden escribir.
final _soloNumeros = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));

/// Campos en columnas: 2 en el movil, 3 en pantallas mas anchas.
class _Cuadricula extends StatelessWidget {
  const _Cuadricula({required this.children});

  final List<Widget> children;

  static const double _separacion = 12;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) {
      final columnas = limites.maxWidth >= 560 ? 3 : 2;
      final ancho =
          (limites.maxWidth - _separacion * (columnas - 1)) / columnas;
      return Wrap(
        spacing: _separacion,
        runSpacing: _separacion,
        children: [
          for (final hijo in children) SizedBox(width: ancho, child: hijo),
        ],
      );
    },
  );
}
