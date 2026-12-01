import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:aimar_trainer_app/core/errores/error_app.dart';
import 'package:aimar_trainer_app/core/errores/result.dart';
import 'package:aimar_trainer_app/core/plataforma/servicio_imagenes.dart';
import 'package:aimar_trainer_app/core/plataforma/servicio_imagenes_flutter.dart';
import 'package:aimar_trainer_app/features/progreso/application/controlador_control_semanal.dart';
import 'package:aimar_trainer_app/features/progreso/data/progreso_repositorio_supabase.dart';
import 'package:aimar_trainer_app/features/progreso/domain/datos_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/medidas.dart';
import 'package:aimar_trainer_app/features/progreso/domain/progreso_repositorio.dart';

class ProgresoFalso extends Mock implements ProgresoRepositorio {}

class ImagenesFalsas extends Mock implements ServicioImagenes {}

class _DatosFalsos extends Fake implements DatosRegistroMedidas {}

class _ImagenFalsa extends Fake implements ImagenParaSubir {}

/// POR QUE ESTE TEST: el boton de añadir foto solo aparecia con las medidas
/// del dia ya guardadas, y el cliente no lo veia hasta pulsar "Continuar" y
/// volver (lo vio Daniel, 2026-12-01). Ahora se puede añadir la primera foto
/// antes: se guardan las medidas y la foto va a ese registro. Lo que importa
/// es el orden: validar sin red, elegir la foto (Safari en iPhone solo abre el
/// selector en el mismo toque), y solo entonces guardar.
void main() {
  late ProgresoFalso repositorio;
  late ImagenesFalsas imagenes;
  late ProviderContainer contenedor;

  final fecha = DateTime(2026, 11, 29);
  final imagen = ImagenParaSubir(
    bytes: Uint8List(4),
    extension: 'jpg',
    tipoMime: 'image/jpeg',
  );
  final registroNuevo = RegistroMedidas(
    id: 'm-nuevo',
    clienteId: 'c-1',
    fecha: fecha,
    pesoKg: 80,
  );
  final foto = FotoProgreso(
    id: 'f-1',
    registroMedidasId: 'm-nuevo',
    rutaStorage: 'c-1/m-nuevo/f.jpg',
    subidaEn: DateTime(2026),
  );

  DatosRegistroMedidas medidas({double? peso = 80}) =>
      DatosRegistroMedidas(clienteId: 'c-1', fecha: fecha, pesoKg: peso);

  setUpAll(() {
    registerFallbackValue(_DatosFalsos());
    registerFallbackValue(_ImagenFalsa());
  });

  setUp(() {
    repositorio = ProgresoFalso();
    imagenes = ImagenesFalsas();
    when(() => repositorio.guardarMedidas(any()))
        .thenAnswer((_) async => Success(registroNuevo));
    when(
      () => repositorio.subirFoto(
        clienteId: any(named: 'clienteId'),
        registroMedidasId: any(named: 'registroMedidasId'),
        imagen: any(named: 'imagen'),
      ),
    ).thenAnswer((_) async => Success(foto));
    when(
      () => repositorio.medidasDelDia(
        clienteId: any(named: 'clienteId'),
        fecha: any(named: 'fecha'),
      ),
    ).thenAnswer((_) async => const Success(null));
    contenedor = ProviderContainer(
      overrides: [
        progresoRepositorioProvider.overrideWithValue(repositorio),
        servicioImagenesProvider.overrideWithValue(imagenes),
      ],
    );
    addTearDown(contenedor.dispose);
  });

  Future<Result<FotoProgreso?>> anadir({
    RegistroMedidas? registro,
    DatosRegistroMedidas? sinGuardar,
  }) => contenedor
      .read(controladorControlSemanalProvider.notifier)
      .anadirFoto(
        clienteId: 'c-1',
        fecha: fecha,
        registro: registro,
        medidasSinGuardar: sinGuardar,
      );

  test('sin medidas guardadas: guarda las medidas y sube la foto a ese '
      'registro', () async {
    when(() => imagenes.elegirFoto()).thenAnswer((_) async => Success(imagen));

    final resultado = await anadir(sinGuardar: medidas());

    expect(resultado, isA<Success<FotoProgreso?>>());
    verifyInOrder([
      () => imagenes.elegirFoto(),
      () => repositorio.guardarMedidas(any()),
      () => repositorio.subirFoto(
        clienteId: 'c-1',
        registroMedidasId: 'm-nuevo',
        imagen: imagen,
      ),
    ]);
  });

  test('sin peso no abre el selector: se dice antes de elegir nada', () async {
    final resultado = await anadir(sinGuardar: medidas(peso: null));

    expect(resultado, isA<Failure<FotoProgreso?>>());
    expect((resultado as Failure).error, isA<ErrorValidacion>());
    verifyNever(() => imagenes.elegirFoto());
    verifyNever(() => repositorio.guardarMedidas(any()));
  });

  test('si cancela el selector, no guarda las medidas', () async {
    when(() => imagenes.elegirFoto())
        .thenAnswer((_) async => const Success(null));

    final resultado = await anadir(sinGuardar: medidas());

    expect(resultado, isA<Success<FotoProgreso?>>());
    verifyNever(() => repositorio.guardarMedidas(any()));
  });

  test('con medidas ya guardadas no las vuelve a guardar', () async {
    when(() => imagenes.elegirFoto()).thenAnswer((_) async => Success(imagen));

    await anadir(registro: registroNuevo);

    verifyNever(() => repositorio.guardarMedidas(any()));
    verify(
      () => repositorio.subirFoto(
        clienteId: 'c-1',
        registroMedidasId: 'm-nuevo',
        imagen: imagen,
      ),
    ).called(1);
  });
}
