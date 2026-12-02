import 'package:aimar_trainer_app/features/autenticacion/domain/rol_usuario.dart';

/// Rutas de la aplicacion, en un unico sitio para evitar cadenas repetidas.
abstract final class Rutas {
  static const String login = '/login';
  static const String recuperarContrasena = '/recuperar-contrasena';
  static const String restablecerContrasena = '/restablecer-contrasena';

  /// Pantallas principales por rol (CU-01, paso 6).
  static const String inicioEntrenador = '/entrenador';
  static const String inicioCliente = '/cliente';
  static const String inicioAdministrador = '/administrador';

  /// Ruta de arranque: solo resuelve a donde ir mientras se carga la sesion.
  static const String cargando = '/';

  /// Biblioteca de ejercicios (CU-02 a CU-04 para el entrenador, solo lectura
  /// para el cliente). Cada rol la ve bajo su propia seccion, para que la
  /// redireccion por rol siga funcionando.
  static const String biblioteca = 'ejercicios';
  static const String bibliotecaEntrenador = '$inicioEntrenador/$biblioteca';
  static const String bibliotecaCliente = '$inicioCliente/$biblioteca';

  /// Planning del cliente con la sesion abierta (CU-23 desde su lado). Solo
  /// lectura: planificar es del entrenador, que llega a los plannings desde la
  /// ficha del cliente, no por ruta propia.
  static const String planning = 'planning';
  static const String planningCliente = '$inicioCliente/$planning';

  /// Progreso del cliente (CU-21) y control semanal de medidas y check-in. El
  /// entrenador los consulta desde la ficha de cada cliente, no por ruta propia.
  static const String progreso = 'progreso';
  static const String progresoCliente = '$inicioCliente/$progreso';
  static const String control = 'control';
  static const String controlCliente = '$inicioCliente/$control';

  /// Preferencias de aviso del cliente (CU-22).
  static const String avisos = 'avisos';
  static const String avisosCliente = '$inicioCliente/$avisos';

  /// Packs de entrenamiento (RF-25). Solo del entrenador: un cliente no los ve
  /// ni por ruta, porque RLS no le devuelve ninguno.
  static const String packs = 'packs';
  static const String packsEntrenador = '$inicioEntrenador/$packs';
  static const String unPack = ':packId';
  static String packConcreto(String packId) => '$packsEntrenador/$packId';

  /// El formulario de un ejercicio dentro de un pack. `nuevo` va antes que
  /// `:idPackEjercicio` por el mismo motivo que en la biblioteca: si no, se
  /// tomaria la palabra "nuevo" por un identificador.
  static const String ejercicioDelPack = ':idPackEjercicio';
  static String nuevoEjercicioDelPack(String packId) =>
      '${packConcreto(packId)}/$nuevo';
  static String editarEjercicioDelPack(String packId, String idEjercicio) =>
      '${packConcreto(packId)}/$idEjercicio';

  /// Gestion de clientes (CU-17 a CU-19). La ven el entrenador y el
  /// administrador; el cliente no tiene esta seccion.
  static const String clientes = 'clientes';
  static const String clientesEntrenador = '$inicioEntrenador/$clientes';
  static const String clientesAdministrador = '$inicioAdministrador/$clientes';

  /// Biblioteca de quien tiene la sesion abierta.
  static String bibliotecaSegunRol(RolUsuario rol) => switch (rol) {
    RolUsuario.entrenador => bibliotecaEntrenador,
    RolUsuario.cliente => bibliotecaCliente,
    // El administrador no gestiona la biblioteca: se queda en su panel.
    RolUsuario.administrador => inicioAdministrador,
  };

  static String inicioSegunRol(RolUsuario rol) => switch (rol) {
    RolUsuario.entrenador => inicioEntrenador,
    RolUsuario.cliente => inicioCliente,
    RolUsuario.administrador => inicioAdministrador,
  };

  /// Pantallas que cuelgan de la biblioteca y de clientes.
  ///
  /// POR QUE SON RUTAS Y NO `Navigator.push`: en web, un `push` imperativo no
  /// deja rastro en el historial del navegador, así que su botón de atrás
  /// retrocedía a la última ruta visitada (la planificación o los ajustes) en
  /// vez de a la pantalla anterior. Con rutas, el atrás del navegador y el gesto
  /// atrás del móvil funcionan, y la URL dice dónde estás.
  static const String nuevo = 'nuevo';
  static const String editar = 'editar';

  /// `:idEjercicio` y `:idCliente` son los parámetros que leen las pantallas.
  static const String detalleEjercicio = ':idEjercicio';
  static const String detalleCliente = ':idCliente';

  static String ejercicioDeLaBiblioteca(RolUsuario rol, String id) =>
      '${bibliotecaSegunRol(rol)}/$id';
  static String nuevoEjercicio() => '$bibliotecaEntrenador/$nuevo';
  static String editarEjercicio(String id) =>
      '$bibliotecaEntrenador/$id/$editar';

  static String fichaDeCliente(String id) => '$clientesEntrenador/$id';
  static String nuevoCliente() => '$clientesEntrenador/$nuevo';
  static String editarCliente(String id) => '$clientesEntrenador/$id/$editar';

  /// Lo que se consulta desde la ficha de un cliente.
  static const String plannings = 'plannings';
  static const String controlDelCliente = 'control';
  static String planningsDeCliente(String id) =>
      '$clientesEntrenador/$id/$plannings';
  static String progresoDeCliente(String id) =>
      '$clientesEntrenador/$id/$progreso';

  /// El detalle de un ejercicio en Progreso: el del cliente, desde su pestaña,
  /// y el que ve el entrenador desde la ficha del cliente.
  static const String unEjercicioDeProgreso = ':idEjercicio';
  static String progresoEjercicioCliente(String idEjercicio) =>
      '$progresoCliente/$idEjercicio';
  static String progresoEjercicioDeCliente(
    String idCliente,
    String idEjercicio,
  ) => '${progresoDeCliente(idCliente)}/$idEjercicio';

  /// Periodo con el que abre el detalle de un ejercicio: un codigo de
  /// `PeriodoProgreso` (`3m`...) o, si se eligio a mano, dos fechas.
  static const String paramPeriodo = 'periodo';
  static const String paramDesde = 'desde';
  static const String paramHasta = 'hasta';
  static String controlDeCliente(String id) =>
      '$clientesEntrenador/$id/$controlDelCliente';

  /// Informe de progresion en PDF. Solo el entrenador.
  static const String informeDelCliente = 'informe';
  static String informeDeCliente(String id) =>
      '$clientesEntrenador/$id/$informeDelCliente';

  /// Un control concreto de un cliente. [fecha] va como `2026-10-19`.
  static const String unControl = ':fecha';
  static String controlDeClienteEnDia(String id, String fecha) =>
      '${controlDeCliente(id)}/$fecha';

  /// Un planning concreto. El cliente llega desde su historico; el entrenador,
  /// desde la ficha del cliente, por eso cuelgan de sitios distintos.
  static const String unPlanning = ':planningId';
  static String planningDelCliente(String planningId) =>
      '$planningCliente/$planningId';
  static String planningDeClienteConcreto(
    String idCliente,
    String planningId,
  ) => '${planningsDeCliente(idCliente)}/$planningId';

  /// Registro del resultado de una sesión (CU-20) y de un ejercicio suelto.
  static const String sesiones = 'sesiones';
  static const String unaSesion = ':idSesion';
  static const String ejerciciosDeSesion = 'ejercicios';
  static const String unEjercicioPlanificado = ':idEjercicioPlanificado';

  static String registroDeSesion(String planningId, String idSesion) =>
      '${planningDelCliente(planningId)}/$sesiones/$idSesion';

  /// La celebracion al terminar la sesion, antes de volver al planning.
  static const String completada = 'completada';
  static String sesionCompletada(String planningId, String idSesion) =>
      '${registroDeSesion(planningId, idSesion)}/$completada';

  static String registroDeEjercicio(
    String planningId,
    String idSesion,
    String idEjercicioPlanificado,
  ) =>
      '${registroDeSesion(planningId, idSesion)}/$ejerciciosDeSesion/'
      '$idEjercicioPlanificado';

  /// Formulario de un ejercicio dentro de un bloque (CU-08 y CU-12). Cuelga del
  /// planning porque el bloque solo existe dentro de él.
  static const String bloques = 'bloques';
  static const String unBloque = ':idBloque';
  static const String ejercicioDelBloque = 'ejercicio';
  static String nuevoEjercicioEnBloque(
    String rutaDelPlanning,
    String idBloque,
  ) => '$rutaDelPlanning/$bloques/$idBloque/$ejercicioDelBloque';
  static String editarEjercicioDelBloque(
    String rutaDelPlanning,
    String idBloque,
    String idEjercicioPlanificado,
  ) =>
      '${nuevoEjercicioEnBloque(rutaDelPlanning, idBloque)}/'
      '$idEjercicioPlanificado';

  /// El planning que el entrenador edita en su pantalla de entrada: no se llega
  /// a él por una lista, pero el formulario de un ejercicio sí necesita ruta.
  static String planningEnEdicion(String planningId) =>
      '$inicioEntrenador/$plannings/$planningId';

  /// Los resultados de un dia, abiertos **desde el editor** ("Visualizar
  /// resultados de la sesion"), en el dia que se estaba planificando.
  ///
  /// POR QUE CUELGA DEL EDITOR y no de la ficha del cliente: la pila de una
  /// ruta anidada son sus padres. Colgando de la ficha, atras llevaba a la lista
  /// de semanas del cliente, por la que no se habia pasado, y se perdia el
  /// editor con su cliente, su semana, su dia y lo que hubiera sin guardar.
  /// Colgando de aqui, el editor sigue vivo debajo: es lo mismo que hace el
  /// formulario de un ejercicio.
  static const String resultadosDelPlanning = 'resultados';
  static String resultadosDesdeElEditor({
    required String planningId,
    required int orden,
  }) =>
      '${planningEnEdicion(planningId)}/$resultadosDelPlanning?$paramDia=$orden';

  /// Nombre del parametro que dice **de donde se venia**.
  static const String paramVolver = 'volver';

  /// Nombre del parametro que dice **en que dia abrir** el inicio del cliente.
  static const String paramDia = 'dia';

  /// El inicio del cliente, abierto en el dia [orden].
  ///
  /// POR QUE HACE FALTA: sin el, el inicio abre por la primera sesion sin
  /// terminar. Justo despues de acabar un dia, esa es la **siguiente**, asi
  /// que al cliente le desaparecia de la vista lo que acababa de hacer y se
  /// encontraba el dia de despues. Al terminar se vuelve al dia terminado.
  ///
  /// En la URL y no en `extra`, por lo mismo que [conVuelta]: asi sobrevive a
  /// una recarga.
  static String inicioClienteEnDia(int? orden) =>
      orden == null ? inicioCliente : '$inicioCliente?$paramDia=$orden';

  /// Anade a [ruta] el sitio al que debe volver la flecha de atras.
  ///
  /// POR QUE HACE FALTA: con rutas anidadas, `context.go` a una ruta profunda
  /// monta la pila entera, asi que la flecha automatica lleva al **padre**. Si
  /// el cliente entra a un ejercicio desde su inicio, el padre es la pantalla de
  /// registrar sesion, por la que no ha pasado nunca.
  ///
  /// POR QUE EN LA URL y no en `extra`: asi sobrevive a una recarga, que en web
  /// pasa constantemente, y el atras sigue funcionando igual.
  static String conVuelta(String ruta, String? origen) {
    if (origen == null || origen.isEmpty) return ruta;
    final separador = ruta.contains('?') ? '&' : '?';
    return '$ruta$separador$paramVolver=${Uri.encodeComponent(origen)}';
  }

  /// Ajustes del entrenador: cuarto destino de su navegacion.
  static const String ajustes = 'ajustes';
  static const String ajustesEntrenador = '$inicioEntrenador/$ajustes';

  /// Rutas accesibles sin sesion.
  /// Rutas que se pintan **sin sesion**.
  ///
  /// `restablecerContrasena` esta aqui porque es donde aterriza el enlace del
  /// correo, y ese enlace puede llegar ya gastado: sin sesion, esa pantalla es
  /// la que lo explica y ofrece pedir otro. Mandarla al login dejaba sin salida
  /// a un cliente invitado, que alli no tiene ninguna contrasena que escribir.
  /// No abre nada: fijar la contrasena sigue exigiendo la sesion del enlace.
  static const Set<String> publicas = {
    login,
    recuperarContrasena,
    restablecerContrasena,
  };
}
