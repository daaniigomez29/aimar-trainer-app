import 'package:aimar_trainer_app/features/progreso/domain/medidas.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';

/// Lo que dice la tarjeta de una medida corporal: su ultimo valor, cuanto ha
/// cambiado en el periodo y la linea de la tendencia.
class ResumenMedida {
  const ResumenMedida({required this.metrica, required this.puntos});

  final MetricaCorporal metrica;

  /// Los registros del periodo que tienen esta medida, del mas antiguo al mas
  /// reciente. Nunca vacio.
  final List<PuntoProgreso> puntos;

  PuntoProgreso get ultimo => puntos.last;

  /// Del primer registro del periodo al ultimo, en la unidad de la medida
  /// (`-1,4 kg`), no en porcentaje: un 2 % de cintura no se entiende, 2 cm si.
  /// `null` con un solo registro.
  double? get cambio =>
      puntos.length < 2 ? null : puntos.last.valor - puntos.first.valor;
}

/// Una tarjeta por cada medida con algun registro en [registros], en el orden
/// del formulario del control (peso, pecho, cintura...). Las que el cliente no
/// mide no salen: el peso es obligatorio, el resto no.
List<ResumenMedida> resumirMedidas(List<RegistroMedidas> registros) => [
  for (final metrica in MetricaCorporal.values)
    if (serieCorporal(registros: registros, metrica: metrica) case final puntos
        when puntos.isNotEmpty)
      ResumenMedida(metrica: metrica, puntos: puntos),
];
