import 'package:aimar_trainer_app/features/biblioteca_ejercicios/domain/tipo_ejercicio.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';

/// Lo registrado por un cliente en noviembre de 2026, para los tests de la
/// pantalla de Progreso.
///
/// - Press banca (fuerza): 01/11 a 60 kg y 15/11 a 65 kg: mejora un 8 %.
/// - Sentadilla (fuerza): una sola sesion, el 10/11.
/// - Cinta (cardio): 20 min el 05/11 y 25 min el 12/11: mejora un 25 %.
/// - Remo: hecho alguna vez, pero nada en el periodo.
const ejerciciosDePrueba = [
  EjercicioConRegistro(
    ejercicioId: 'press',
    ejercicioNombre: 'Press banca',
    ejercicioTipo: TipoEjercicio.fuerza,
  ),
  EjercicioConRegistro(
    ejercicioId: 'sent',
    ejercicioNombre: 'Sentadilla',
    ejercicioTipo: TipoEjercicio.fuerza,
  ),
  EjercicioConRegistro(
    ejercicioId: 'cinta',
    ejercicioNombre: 'Cinta',
    ejercicioTipo: TipoEjercicio.cardio,
  ),
  EjercicioConRegistro(
    ejercicioId: 'remo',
    ejercicioNombre: 'Remo',
    ejercicioTipo: TipoEjercicio.fuerza,
  ),
];

RegistroProgreso filaDePrueba(
  String ejercicioId,
  String sesion,
  DateTime fecha, {
  int? numero,
  int? reps,
  double? peso,
  double? minutos,
  String? nombre,
  TipoEjercicio tipo = TipoEjercicio.fuerza,
}) => RegistroProgreso(
  clienteId: 'c-1',
  ejercicioId: ejercicioId,
  ejercicioNombre: nombre ?? ejercicioId,
  ejercicioTipo: tipo,
  sesionId: sesion,
  fecha: fecha,
  numeroSerie: numero,
  repeticionesRealizadas: reps,
  pesoReal: peso,
  minutosRealizados: minutos,
);

final filasDePrueba = [
  filaDePrueba(
    'press',
    's1',
    DateTime(2026, 11, 1),
    numero: 1,
    reps: 10,
    peso: 60,
  ),
  filaDePrueba(
    'press',
    's1',
    DateTime(2026, 11, 1),
    numero: 2,
    reps: 8,
    peso: 60,
  ),
  filaDePrueba(
    'press',
    's4',
    DateTime(2026, 11, 15),
    numero: 2,
    reps: 10,
    peso: 62.5,
  ),
  filaDePrueba(
    'press',
    's4',
    DateTime(2026, 11, 15),
    numero: 1,
    reps: 8,
    peso: 65,
  ),
  filaDePrueba(
    'sent',
    's3',
    DateTime(2026, 11, 10),
    numero: 1,
    reps: 5,
    peso: 100,
  ),
  filaDePrueba(
    'cinta',
    's2',
    DateTime(2026, 11, 5),
    minutos: 20,
    tipo: TipoEjercicio.cardio,
  ),
  filaDePrueba(
    'cinta',
    's5',
    DateTime(2026, 11, 12),
    minutos: 25,
    tipo: TipoEjercicio.cardio,
  ),
];
