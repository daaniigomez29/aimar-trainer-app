import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:aimar_trainer_app/core/enrutado/paginas.dart';
import 'package:aimar_trainer_app/core/enrutado/rutas.dart';
import 'package:aimar_trainer_app/core/presentacion/widgets/pantalla_con_navegacion.dart';
import 'package:aimar_trainer_app/core/presentacion/pantallas/pantalla_cargando.dart';
import 'package:aimar_trainer_app/core/presentacion/pantallas/pantalla_inicio_administrador.dart';
import 'package:aimar_trainer_app/features/autenticacion/application/controlador_sesion.dart';
import 'package:aimar_trainer_app/features/autenticacion/application/estado_sesion.dart';
import 'package:aimar_trainer_app/features/autenticacion/presentation/pantalla_login.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/presentation/pantalla_biblioteca.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/presentation/pantalla_detalle_ejercicio.dart';
import 'package:aimar_trainer_app/features/biblioteca_ejercicios/presentation/pantalla_formulario_ejercicio.dart';
import 'package:aimar_trainer_app/features/clientes/presentation/pantalla_detalle_cliente.dart';
import 'package:aimar_trainer_app/features/clientes/presentation/pantalla_formulario_cliente.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/presentation/pantalla_plannings_cliente.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/domain/planning.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/presentation/pantalla_formulario_ejercicio_planificado.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/presentation/pantalla_planning.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/presentation/widgets/resolver_del_planning.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_registro_ejercicio.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_registro_sesion.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_progreso_ejercicio.dart';
import 'package:aimar_trainer_app/features/progreso/domain/metricas_progreso.dart';
import 'package:aimar_trainer_app/features/progreso/domain/resumen_ejercicios.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_controles_cliente.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_informe_progresion.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_sesion_completada.dart';
import 'package:aimar_trainer_app/features/clientes/presentation/pantalla_clientes.dart';
import 'package:aimar_trainer_app/core/presentacion/pantallas/pantalla_ajustes_entrenador.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/presentation/pantalla_mi_planning.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/presentation/pantalla_planificacion_entrenador.dart';
import 'package:aimar_trainer_app/features/planificacion_semanal/presentation/pantalla_mis_plannings.dart';
import 'package:aimar_trainer_app/features/notificaciones/presentation/pantalla_preferencias_notificacion.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_mi_control.dart';
import 'package:aimar_trainer_app/features/progreso/presentation/pantalla_mi_progreso.dart';
import 'package:aimar_trainer_app/features/packs/application/controlador_packs.dart';
import 'package:aimar_trainer_app/features/packs/presentation/pantalla_formulario_ejercicio_pack.dart';
import 'package:aimar_trainer_app/features/packs/presentation/pantalla_pack.dart';
import 'package:aimar_trainer_app/features/packs/presentation/pantalla_packs.dart';
import 'package:aimar_trainer_app/features/autenticacion/presentation/pantalla_recuperar_contrasena.dart';
import 'package:aimar_trainer_app/features/autenticacion/presentation/pantalla_restablecer_contrasena.dart';

part 'enrutador.g.dart';

@Riverpod(keepAlive: true)
GoRouter enrutador(Ref ref) {
  // go_router necesita un Listenable para reevaluar los `redirect`; este puente
  // lo alimenta con los cambios de `ControladorSesion`.
  final notificador = _NotificadorDeSesion();
  ref.listen(controladorSesionProvider, (_, _) => notificador.notificar());
  ref.onDispose(notificador.dispose);

  return GoRouter(
    initialLocation: Rutas.cargando,
    refreshListenable: notificador,
    redirect: (context, estadoRuta) {
      final estadoSesion = ref.read(controladorSesionProvider);
      return _destino(estadoSesion, estadoRuta.matchedLocation);
    },
    routes: [
      GoRoute(
        path: Rutas.cargando,
        pageBuilder: (context, state) => PaginaDeSeccion(
          key: state.pageKey,
          child: const PantallaCargando(),
        ),
      ),
      GoRoute(
        path: Rutas.login,
        pageBuilder: (context, state) =>
            PaginaDeSeccion(key: state.pageKey, child: const PantallaLogin()),
      ),
      GoRoute(
        path: Rutas.recuperarContrasena,
        pageBuilder: (context, state) => PaginaDeSeccion(
          key: state.pageKey,
          child: const PantallaRecuperarContrasena(),
        ),
      ),
      GoRoute(
        path: Rutas.restablecerContrasena,
        pageBuilder: (context, state) => PaginaDeSeccion(
          key: state.pageKey,
          child: const PantallaRestablecerContrasena(),
        ),
      ),
      GoRoute(
        path: Rutas.inicioEntrenador,
        // La pantalla de entrada del entrenador es la planificacion semanal
        // (ui-design 6.6), no un panel de accesos.
        pageBuilder: (context, state) => PaginaDeSeccion(
          key: state.pageKey,
          child: const PantallaPlanificacionEntrenador(),
        ),
        routes: [
          GoRoute(
            path: Rutas.biblioteca,
            pageBuilder: (context, state) => PaginaDeSeccion(
              key: state.pageKey,
              child: const PantallaBiblioteca(),
            ),
            routes: [
              // `nuevo` va antes que `:idEjercicio`: si no, se tomaría
              // "nuevo" por un identificador.
              GoRoute(
                path: Rutas.nuevo,
                pageBuilder: (context, state) =>
                    paginaDeVista(state, const PantallaFormularioEjercicio()),
              ),
              GoRoute(
                path: Rutas.detalleEjercicio,
                pageBuilder: (context, state) => paginaDeVista(
                  state,
                  PantallaDetalleEjercicio(
                    idEjercicio: state.pathParameters['idEjercicio']!,
                  ),
                ),
                routes: [
                  GoRoute(
                    path: Rutas.editar,
                    pageBuilder: (context, state) => paginaDeVista(
                      state,
                      PantallaFormularioEjercicio(
                        idEjercicio: state.pathParameters['idEjercicio'],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: Rutas.clientes,
            pageBuilder: (context, state) => PaginaDeSeccion(
              key: state.pageKey,
              child: const PantallaClientes(),
            ),
            routes: [
              GoRoute(
                path: Rutas.nuevo,
                pageBuilder: (context, state) =>
                    paginaDeVista(state, const PantallaFormularioCliente()),
              ),
              GoRoute(
                path: Rutas.detalleCliente,
                pageBuilder: (context, state) => paginaDeVista(
                  state,
                  PantallaDetalleCliente(
                    idCliente: state.pathParameters['idCliente']!,
                  ),
                ),
                routes: [
                  GoRoute(
                    path: Rutas.editar,
                    pageBuilder: (context, state) => paginaDeVista(
                      state,
                      PantallaFormularioCliente(
                        idCliente: state.pathParameters['idCliente'],
                      ),
                    ),
                  ),
                  GoRoute(
                    path: Rutas.plannings,
                    pageBuilder: (context, state) => paginaDeVista(
                      state,
                      PantallaPlanningsCliente(
                        clienteId: state.pathParameters['idCliente']!,
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: Rutas.unPlanning,
                        pageBuilder: (context, state) => paginaDeVista(
                          state,
                          PantallaPlanning(
                            planningId: state.pathParameters['planningId']!,
                          ),
                        ),
                        routes: [
                          GoRoute(
                            path:
                                '${Rutas.bloques}/${Rutas.unBloque}/'
                                '${Rutas.ejercicioDelBloque}',
                            pageBuilder: (context, state) => paginaDeVista(
                              state,
                              _formularioDeEjercicio(state),
                            ),
                          ),
                          GoRoute(
                            path:
                                '${Rutas.bloques}/${Rutas.unBloque}/'
                                '${Rutas.ejercicioDelBloque}/'
                                '${Rutas.unEjercicioPlanificado}',
                            pageBuilder: (context, state) => paginaDeVista(
                              state,
                              _formularioDeEjercicio(state),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: Rutas.progreso,
                    pageBuilder: (context, state) => paginaDeVista(
                      state,
                      PantallaProgreso(
                        clienteId: state.pathParameters['idCliente']!,
                        titulo: state.uri.queryParameters['nombre'],
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: Rutas.unEjercicioDeProgreso,
                        pageBuilder: (context, state) => paginaDeVista(
                          state,
                          PantallaProgresoEjercicio(
                            clienteId: state.pathParameters['idCliente']!,
                            ejercicioId: state.pathParameters['idEjercicio']!,
                            periodoInicial: _periodoDe(state),
                            rangoInicial: _rangoDe(state),
                            esElEntrenador: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: Rutas.informeDelCliente,
                    pageBuilder: (context, state) => paginaDeVista(
                      state,
                      PantallaInformeProgresion(
                        clienteId: state.pathParameters['idCliente']!,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: Rutas.controlDelCliente,
                    pageBuilder: (context, state) => paginaDeVista(
                      state,
                      PantallaControlesCliente(
                        clienteId: state.pathParameters['idCliente']!,
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: Rutas.unControl,
                        pageBuilder: (context, state) => paginaDeVista(
                          state,
                          PantallaDetalleControl(
                            clienteId: state.pathParameters['idCliente']!,
                            // Sin hora: es la misma clave con la que se piden las
                            // medidas y el check-in de ese dia.
                            fecha:
                                DateTime.tryParse(
                                  state.pathParameters['fecha'] ?? '',
                                ) ??
                                DateTime(0),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // El entrenador edita el planning en su pantalla de entrada, así que
          // estas rutas solo existen para lo que se abre encima: el formulario
          // de un ejercicio dentro de un bloque.
          //
          // Añadir y editar son **hermanas**, no una dentro de otra: anidadas,
          // cerrar el formulario de editar dejaba al entrenador en el de
          // añadir, vacío, en vez de volver al planning.
          GoRoute(
            path:
                '${Rutas.plannings}/${Rutas.unPlanning}/${Rutas.bloques}/'
                '${Rutas.unBloque}/${Rutas.ejercicioDelBloque}',
            pageBuilder: (context, state) =>
                paginaDeVista(state, _formularioDeEjercicio(state)),
          ),
          GoRoute(
            path:
                '${Rutas.plannings}/${Rutas.unPlanning}/${Rutas.bloques}/'
                '${Rutas.unBloque}/${Rutas.ejercicioDelBloque}/'
                '${Rutas.unEjercicioPlanificado}',
            pageBuilder: (context, state) =>
                paginaDeVista(state, _formularioDeEjercicio(state)),
          ),
          // Los resultados abiertos desde el editor: cuelgan de el para que atras
          // vuelva a el tal como estaba (ver `Rutas.resultadosDesdeElEditor`).
          GoRoute(
            path:
                '${Rutas.plannings}/${Rutas.unPlanning}/'
                '${Rutas.resultadosDelPlanning}',
            pageBuilder: (context, state) => paginaDeVista(
              state,
              PantallaPlanning(
                planningId: state.pathParameters['planningId']!,
                seccion: SeccionDeNavegacion.inicio,
                // `?dia=`: el que se estaba planificando.
                diaInicial: int.tryParse(
                  state.uri.queryParameters[Rutas.paramDia] ?? '',
                ),
              ),
            ),
          ),
          GoRoute(
            path: Rutas.packs,
            pageBuilder: (context, state) => PaginaDeSeccion(
              key: state.pageKey,
              child: const PantallaPacks(),
            ),
            routes: [
              GoRoute(
                path: Rutas.unPack,
                pageBuilder: (context, state) => paginaDeVista(
                  state,
                  PantallaPack(packId: state.pathParameters['packId']!),
                ),
                routes: [
                  // `nuevo` antes que `:idPackEjercicio`: si no, se tomaria la
                  // palabra por un identificador.
                  GoRoute(
                    path: Rutas.nuevo,
                    pageBuilder: (context, state) =>
                        paginaDeVista(state, _formularioDePack(state)),
                  ),
                  GoRoute(
                    path: Rutas.ejercicioDelPack,
                    pageBuilder: (context, state) =>
                        paginaDeVista(state, _formularioDePack(state)),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: Rutas.ajustes,
            pageBuilder: (context, state) => PaginaDeSeccion(
              key: state.pageKey,
              child: const PantallaAjustesEntrenador(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: Rutas.inicioCliente,
        // La pantalla de entrada del cliente es su planning (ui-design 6.1), no
        // un panel de accesos: lo primero que ve es lo que toca hoy.
        pageBuilder: (context, state) => PaginaDeSeccion(
          key: state.pageKey,
          child: PantallaMiPlanning(
            // Al terminar un dia se vuelve aqui con `?dia=N` para quedarse en el
            // que se acaba de hacer; ver `Rutas.inicioClienteEnDia`.
            diaInicial: int.tryParse(
              state.uri.queryParameters[Rutas.paramDia] ?? '',
            ),
          ),
        ),
        routes: [
          GoRoute(
            path: Rutas.biblioteca,
            pageBuilder: (context, state) => PaginaDeSeccion(
              key: state.pageKey,
              child: const PantallaBiblioteca(),
            ),
            routes: [
              GoRoute(
                path: Rutas.detalleEjercicio,
                pageBuilder: (context, state) => paginaDeVista(
                  state,
                  PantallaDetalleEjercicio(
                    idEjercicio: state.pathParameters['idEjercicio']!,
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: Rutas.planning,
            pageBuilder: (context, state) =>
                paginaDeVista(state, const PantallaMisPlannings()),
            routes: [
              GoRoute(
                path: Rutas.unPlanning,
                pageBuilder: (context, state) => paginaDeVista(
                  state,
                  PantallaPlanning(
                    planningId: state.pathParameters['planningId']!,
                  ),
                ),
                routes: [
                  GoRoute(
                    path: '${Rutas.sesiones}/${Rutas.unaSesion}',
                    pageBuilder: (context, state) =>
                        paginaDeVista(state, _registroDeSesion(state)),
                    routes: [
                      GoRoute(
                        path: Rutas.completada,
                        pageBuilder: (context, state) =>
                            paginaDeVista(state, _sesionCompletada(state)),
                      ),
                      GoRoute(
                        path:
                            '${Rutas.ejerciciosDeSesion}/'
                            '${Rutas.unEjercicioPlanificado}',
                        pageBuilder: (context, state) =>
                            paginaDeVista(state, _registroDeEjercicio(state)),
                      ),
                    ],
                  ),
                  GoRoute(
                    path:
                        '${Rutas.bloques}/${Rutas.unBloque}/'
                        '${Rutas.ejercicioDelBloque}',
                    pageBuilder: (context, state) =>
                        paginaDeVista(state, _formularioDeEjercicio(state)),
                  ),
                  GoRoute(
                    path:
                        '${Rutas.bloques}/${Rutas.unBloque}/'
                        '${Rutas.ejercicioDelBloque}/'
                        '${Rutas.unEjercicioPlanificado}',
                    pageBuilder: (context, state) =>
                        paginaDeVista(state, _formularioDeEjercicio(state)),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: Rutas.progreso,
            pageBuilder: (context, state) => PaginaDeSeccion(
              key: state.pageKey,
              child: const PantallaMiProgreso(),
            ),
            routes: [
              GoRoute(
                path: Rutas.unEjercicioDeProgreso,
                pageBuilder: (context, state) => paginaDeVista(
                  state,
                  PantallaMiProgresoEjercicio(
                    ejercicioId: state.pathParameters['idEjercicio']!,
                    periodo: _periodoDe(state),
                    rango: _rangoDe(state),
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: Rutas.control,
            pageBuilder: (context, state) => PaginaDeSeccion(
              key: state.pageKey,
              child: const PantallaMiControl(),
            ),
          ),
          GoRoute(
            path: Rutas.avisos,
            pageBuilder: (context, state) => PaginaDeSeccion(
              key: state.pageKey,
              child: const PantallaPreferenciasNotificacion(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: Rutas.inicioAdministrador,
        pageBuilder: (context, state) => PaginaDeSeccion(
          key: state.pageKey,
          child: const PantallaInicioAdministrador(),
        ),
        routes: [
          GoRoute(
            path: Rutas.clientes,
            pageBuilder: (context, state) =>
                paginaDeVista(state, const PantallaClientes()),
          ),
        ],
      ),
    ],
  );
}

/// El formulario de un ejercicio dentro de un bloque. El bloque y, si se edita,
/// el ejercicio, se resuelven desde el planning: por la URL solo llegan ids.
Widget _formularioDeEjercicio(GoRouterState state) {
  final planningId = state.pathParameters['planningId']!;
  final idBloque = state.pathParameters['idBloque']!;
  final idEjercicio = state.pathParameters['idEjercicioPlanificado'];

  return ResolverDelPlanning<BloqueEjercicio>(
    planningId: planningId,
    buscar: (planning) => bloquePorId(planning, idBloque),
    noEncontrado: 'Ese bloque ya no existe.',
    construir: (planning, bloque) => PantallaFormularioEjercicioPlanificado(
      bloque: bloque,
      planningId: planningId,
      ejercicioPlanificado: idEjercicio == null
          ? null
          : ejercicioPlanificadoPorId(planning, idEjercicio),
    ),
  );
}

/// El formulario de un ejercicio de un pack (RF-25.1).
///
/// El pack se resuelve aqui y no dentro de la pantalla por el mismo motivo que
/// en el planning: asi el formulario recibe el pack **ya cargado** y no tiene
/// que lidiar con el estado de carga ni con que se haya borrado mientras tanto.
Widget _formularioDePack(GoRouterState state) {
  final packId = state.pathParameters['packId']!;
  final idEjercicio = state.pathParameters['idPackEjercicio'];

  return Consumer(
    builder: (context, ref, _) => ref
        .watch(packCompletoProvider(packId))
        .when(
          data: (pack) => PantallaFormularioEjercicioPack(
            pack: pack,
            ejercicioDelPack: idEjercicio == null
                ? null
                : pack.ejercicios.where((e) => e.id == idEjercicio).firstOrNull,
          ),
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (error, _) => Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(mensajeDeErrorPacks(error))),
          ),
        ),
  );
}

/// El periodo con el que abre el detalle de un ejercicio de Progreso.
PeriodoProgreso? _periodoDe(GoRouterState state) =>
    PeriodoProgreso.deCodigo(state.uri.queryParameters[Rutas.paramPeriodo]);

/// O, si se eligio a mano, las dos fechas. `null` si falta alguna.
RangoFechas? _rangoDe(GoRouterState state) {
  final desde = DateTime.tryParse(
    state.uri.queryParameters[Rutas.paramDesde] ?? '',
  );
  final hasta = DateTime.tryParse(
    state.uri.queryParameters[Rutas.paramHasta] ?? '',
  );
  if (desde == null || hasta == null) return null;
  return RangoFechas(desde: desde, hasta: hasta);
}

/// Registro del resultado de una sesión (CU-20).
Widget _registroDeSesion(GoRouterState state) {
  final planningId = state.pathParameters['planningId']!;
  final idSesion = state.pathParameters['idSesion']!;

  return ResolverDelPlanning<SesionEntrenamiento>(
    planningId: planningId,
    buscar: (planning) => sesionPorId(planning, idSesion),
    noEncontrado: 'Esa sesión ya no existe.',
    construir: (planning, sesion) => PantallaRegistroSesion(
      planningId: planningId,
      sesionId: sesion.id,
      clienteId: planning.clienteId,
    ),
  );
}

/// La celebracion de fin de sesion. Resuelve la sesion del planning recien
/// recargado, asi que el resumen ya cuenta lo ultimo que se guardo.
Widget _sesionCompletada(GoRouterState state) {
  final planningId = state.pathParameters['planningId']!;
  final idSesion = state.pathParameters['idSesion']!;

  return ResolverDelPlanning<SesionEntrenamiento>(
    planningId: planningId,
    buscar: (planning) => sesionPorId(planning, idSesion),
    noEncontrado: 'Esa sesión ya no existe.',
    construir: (planning, sesion) =>
        PantallaSesionCompletada(planningId: planningId, sesion: sesion),
  );
}

/// Registro de un ejercicio suelto dentro de una sesión.
Widget _registroDeEjercicio(GoRouterState state) {
  final planningId = state.pathParameters['planningId']!;
  final idSesion = state.pathParameters['idSesion']!;
  final idEjercicio = state.pathParameters['idEjercicioPlanificado']!;

  return ResolverDelPlanning<EjercicioPlanificado>(
    planningId: planningId,
    buscar: (planning) => ejercicioPlanificadoPorId(planning, idEjercicio),
    noEncontrado: 'Ese ejercicio ya no está en la sesión.',
    construir: (planning, ejercicio) => PantallaRegistroEjercicio(
      // Clave por ejercicio: al encadenar ejercicios con `context.go`, el
      // widget ocupa el mismo sitio del arbol y Flutter **reutiliza su
      // `State`**. Sin esto, la pantalla del siguiente ejercicio se queda con
      // los campos del anterior: ensena sus series (y revienta con "Unexpected
      // null value" si el anterior era cardio y no creo ninguna).
      key: ValueKey(ejercicio.id),
      ejercicio: ejercicio,
      planningId: planningId,
      clienteId: planning.clienteId,
      sesion: sesionPorId(planning, idSesion),
    ),
  );
}

/// Ruta a la que redirigir, o `null` para dejar la actual.
///
/// Funcion pura y de nivel superior para poder probarla sin montar un widget.
@visibleForTesting
String? destinoDeLaRedireccion(EstadoSesion estado, String rutaActual) =>
    _destino(estado, rutaActual);

String? _destino(EstadoSesion estado, String rutaActual) {
  switch (estado) {
    case SesionDesconocida():
      // Sesion sin resolver: se espera en la pantalla de carga, salvo que el
      // usuario venga del enlace del correo (no hay que interrumpirlo).
      return rutaActual == Rutas.restablecerContrasena ? null : Rutas.cargando;

    // El enlace del correo ya no vale. Se va a la pantalla de fijar la
    // contrasena, que es la que lo cuenta y ofrece pedir otro, **aunque no haya
    // sesion**. La URL con la que ha llegado no sirve de ruta: GoTrue redirige
    // con el error en el fragmento (`#error=...`), que para el enrutador no es
    // ninguna ruta conocida.
    case SesionEnlaceInvalido():
      return rutaActual == Rutas.restablecerContrasena
          ? null
          : Rutas.restablecerContrasena;

    // Invitacion aceptada sin contrasena y recuperacion acaban en la misma
    // pantalla; solo cambia el texto que se muestra.
    case SesionDebeFijarContrasena():
    case SesionRecuperandoContrasena():
      return rutaActual == Rutas.restablecerContrasena
          ? null
          : Rutas.restablecerContrasena;

    case SesionCerrada():
      if (Rutas.publicas.contains(rutaActual)) return null;
      // Tras restablecer la contrasena sin sesion valida se vuelve al login.
      return Rutas.login;

    case SesionActiva(:final perfil):
      final inicio = Rutas.inicioSegunRol(perfil.rol);
      // Con sesion activa no se vuelve al login ni a la pantalla de carga, y
      // cada rol solo entra en su propia seccion (y en las subrutas que se
      // anadiran dentro de ella en fases posteriores).
      if (rutaActual == inicio || rutaActual.startsWith('$inicio/')) {
        return null;
      }
      return inicio;
  }
}

class _NotificadorDeSesion extends ChangeNotifier {
  void notificar() => notifyListeners();
}
