import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:aimar_trainer_app/core/theme/tokens.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/datos_planificacion.dart';

/// Los tres campos de texto de una serie, con su ciclo de vida.
///
/// Separado del widget que los pinta porque quien los crea es la pantalla: hay
/// que poder anadirlos, quitarlos y, sobre todo, **liberarlos** (`dispose`) sin
/// depender de que la fila este montada.
class CamposDeSerie {
  CamposDeSerie({
    required this.repeticiones,
    required this.peso,
    required this.rir,
    this.alFallo = false,
  });

  /// Una serie en blanco, salvo las repeticiones, que arrancan en lo habitual.
  factory CamposDeSerie.nueva({int? repeticiones}) => CamposDeSerie(
    repeticiones: TextEditingController(
      text: (repeticiones ?? repeticionesPorDefecto).toString(),
    ),
    peso: TextEditingController(),
    rir: TextEditingController(),
  );

  factory CamposDeSerie.desde(DatosSerie datos) => CamposDeSerie(
    repeticiones: TextEditingController(
      text: datos.repeticiones?.toString() ?? '',
    ),
    peso: TextEditingController(text: _comoTexto(datos.peso)),
    rir: TextEditingController(text: datos.rir?.toString() ?? ''),
    alFallo: datos.alFallo,
  );

  /// Copia lo escrito en otra serie.
  ///
  /// Las series de un mismo ejercicio casi siempre repiten peso y repeticiones:
  /// 4x8 a 60 kg se teclea una vez, no cuatro. Y si hay que variar, corregir
  /// encima es menos trabajo que rellenar de cero.
  ///
  /// El "al fallo" no se copia: lo normal es que solo lo sea la ultima, y una
  /// serie que se anade detras empieza siendo normal.
  factory CamposDeSerie.comoLaAnterior(CamposDeSerie anterior) => CamposDeSerie(
    repeticiones: TextEditingController(
      text: anterior.repeticiones.text.isEmpty
          ? '$repeticionesPorDefecto'
          : anterior.repeticiones.text,
    ),
    peso: TextEditingController(text: anterior.peso.text),
    rir: TextEditingController(text: anterior.alFallo ? '' : anterior.rir.text),
  );

  final TextEditingController repeticiones;
  final TextEditingController peso;
  final TextEditingController rir;

  /// Hasta el fallo. Lo escrito en repeticiones y RIR se conserva mientras
  /// tanto: si se desmarca, vuelve lo que habia.
  bool alFallo;

  /// Lo que se guarda: al fallo, sin repeticiones y con RIR 0.
  DatosSerie datos(int numeroSerie) => DatosSerie(
    numeroSerie: numeroSerie,
    repeticiones: alFallo ? null : (_entero(repeticiones.text) ?? 0),
    peso: _decimal(peso.text),
    rir: alFallo ? 0 : _entero(rir.text),
    alFallo: alFallo,
  );

  static int? _entero(String texto) => int.tryParse(texto.trim());
  static double? _decimal(String texto) =>
      double.tryParse(texto.trim().replaceAll(',', '.'));

  void dispose() {
    repeticiones.dispose();
    peso.dispose();
    rir.dispose();
  }

  static String _comoTexto(double? peso) {
    if (peso == null) return '';
    return peso == peso.roundToDouble()
        ? peso.toStringAsFixed(0)
        : peso.toStringAsFixed(2);
  }
}

/// Una fila de la tabla de series del formulario: numero, peso, reps y RIR.
///
/// Los mensajes de error solo se pintan en la **primera** fila: la validacion es
/// de la serie, pero repetir el mismo texto en cada una llenaria la pantalla de
/// rojo diciendo tres veces lo mismo.
class FilaDeSerie extends StatelessWidget {
  const FilaDeSerie({
    required this.numero,
    required this.campos,
    required this.habilitado,
    required this.onCambio,
    required this.onQuitar,
    required this.onAlFallo,
    this.errorPeso,
    this.errorRepeticiones,
    this.errorRir,
    super.key,
  });

  /// Numero de serie, empezando en 1.
  final int numero;
  final CamposDeSerie campos;
  final bool habilitado;
  final VoidCallback onCambio;

  /// Marca o desmarca la serie como al fallo. Lo cambia quien tiene el
  /// estado, que es quien puede repintar.
  final VoidCallback onAlFallo;

  /// `null` deshabilita el boton de quitar: siempre debe quedar una serie.
  final VoidCallback? onQuitar;

  final String? errorPeso;
  final String? errorRepeticiones;
  final String? errorRir;

  bool get _esLaPrimera => numero == 1;

  @override
  Widget build(BuildContext context) {
    // Las claves van por indice desde 0, como estaban antes de extraer la fila.
    final indice = numero - 1;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(
                '$numero',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ),
          Expanded(
            child: _Campo(
              clave: Key('campo_peso_$indice'),
              controlador: campos.peso,
              etiqueta: 'Peso',
              decimal: true,
              habilitado: habilitado,
              onCambio: onCambio,
              error: _esLaPrimera ? errorPeso : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: campos.alFallo
                ? CeldaFija(
                    clave: Key('campo_reps_$indice'),
                    texto: 'Al fallo',
                    etiqueta: 'Reps',
                    sufijo: BotonAlFallo(
                      clave: Key('al_fallo_$indice'),
                      activo: true,
                      onPulsar: habilitado ? onAlFallo : null,
                    ),
                  )
                : _Campo(
                    clave: Key('campo_reps_$indice'),
                    controlador: campos.repeticiones,
                    etiqueta: 'Reps *',
                    habilitado: habilitado,
                    onCambio: onCambio,
                    error: _esLaPrimera ? errorRepeticiones : null,
                    sufijo: BotonAlFallo(
                      clave: Key('al_fallo_$indice'),
                      activo: false,
                      onPulsar: habilitado ? onAlFallo : null,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: campos.alFallo
                // Al fallo es RIR 0 por definicion: no se escribe.
                ? CeldaFija(
                    clave: Key('campo_rir_$indice'),
                    texto: '0',
                    etiqueta: 'RIR',
                  )
                : _Campo(
                    clave: Key('campo_rir_$indice'),
                    controlador: campos.rir,
                    etiqueta: 'RIR',
                    habilitado: habilitado,
                    onCambio: onCambio,
                    error: _esLaPrimera ? errorRir : null,
                    ayuda: _esLaPrimera ? '0-10' : null,
                  ),
          ),
          IconButton(
            key: Key('quitar_serie_$indice'),
            tooltip: 'Quitar serie',
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            onPressed: habilitado ? onQuitar : null,
          ),
        ],
      ),
    );
  }
}

class _Campo extends StatelessWidget {
  const _Campo({
    required this.clave,
    required this.controlador,
    required this.etiqueta,
    required this.habilitado,
    required this.onCambio,
    this.decimal = false,
    this.error,
    this.ayuda,
    this.sufijo,
  });

  final Key clave;
  final TextEditingController controlador;
  final String etiqueta;
  final bool habilitado;
  final VoidCallback onCambio;
  final bool decimal;
  final String? error;
  final String? ayuda;
  final Widget? sufijo;

  @override
  Widget build(BuildContext context) => TextField(
    key: clave,
    controller: controlador,
    enabled: habilitado,
    keyboardType: decimal
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.number,
    inputFormatters: [
      decimal
          ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
          : FilteringTextInputFormatter.digitsOnly,
    ],
    onChanged: (_) => onCambio(),
    decoration: InputDecoration(
      labelText: etiqueta,
      isDense: true,
      helperText: ayuda,
      errorText: error,
      suffixIcon: sufijo,
      suffixIconConstraints: _restriccionesSufijo,
    ),
  );
}

const _restriccionesSufijo = BoxConstraints(minWidth: 32, minHeight: 32);

/// El boton que marca una serie como **al fallo**: tantas repeticiones como
/// salgan, con el peso que se ponga. Va dentro de la celda de repeticiones,
/// porque es eso lo que sustituye, y en **cada serie**: lo habitual es "3 × 8 y
/// la ultima al fallo", no todas (Daniel, 2026-12-01).
///
/// Antes se escribia 100 y los clientes creian que tenian que llegar a 100.
class BotonAlFallo extends StatelessWidget {
  const BotonAlFallo({
    required this.clave,
    required this.activo,
    required this.onPulsar,
    super.key,
  });

  final Key clave;
  final bool activo;

  /// `null` lo deshabilita (semana pasada, guardando...).
  final VoidCallback? onPulsar;

  @override
  Widget build(BuildContext context) => IconButton(
    key: clave,
    tooltip: activo
        ? 'Quitar "al fallo" y poner repeticiones'
        : 'Al fallo: tantas repeticiones como salgan',
    onPressed: onPulsar,
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: _restriccionesSufijo,
    iconSize: 18,
    isSelected: activo,
    icon: const Icon(Icons.all_inclusive, color: Tokens.textoTenue),
    selectedIcon: const Icon(Icons.all_inclusive, color: Tokens.acento),
  );
}

/// Una celda con el aspecto de un campo, pero que no se escribe: "Al fallo" en
/// las repeticiones y "0" en el RIR de una serie al fallo.
class CeldaFija extends StatelessWidget {
  const CeldaFija({
    required this.clave,
    required this.texto,
    this.etiqueta,
    this.sufijo,
    this.centrado = false,
    super.key,
  });

  final Key clave;
  final String texto;

  /// La etiqueta flotante de los formularios; la cuadricula no la lleva.
  final String? etiqueta;
  final Widget? sufijo;
  final bool centrado;

  @override
  Widget build(BuildContext context) => InputDecorator(
    key: clave,
    isEmpty: false,
    decoration: InputDecoration(
      labelText: etiqueta,
      isDense: true,
      enabled: false,
      contentPadding: etiqueta == null
          ? const EdgeInsets.symmetric(vertical: 10, horizontal: 6)
          : null,
      suffixIcon: sufijo,
      suffixIconConstraints: _restriccionesSufijo,
    ),
    child: Text(
      texto,
      textAlign: centrado ? TextAlign.center : TextAlign.start,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

/// "8 reps", o "al fallo" si la serie lo es. En todas las pantallas que
/// ensenan una serie planificada, para que ninguna diga "null reps".
String textoRepeticionesPlanificadas(
  int? repeticiones, {
  required bool alFallo,
}) => alFallo ? 'al fallo' : '$repeticiones reps';
