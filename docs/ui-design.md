# docs/ui-design.md — Guía de diseño de la interfaz (Aimar)
 
Especificación visual para implementar las pantallas de la app en Flutter,
derivada del prototipo diseñado en Claude Design. Este documento da los
valores exactos (colores, tipografía, espaciado) y la estructura de cada
pantalla; las capturas exportadas del canvas son la referencia visual y este
documento es la referencia de implementación. Úsalos juntos.
 
No copies la paginación HTML del prototipo: tradúcela a widgets nativos de
Flutter (`BottomNavigationBar`, `Card`, `Slider`, `ListView`, etc.) siguiendo
la estructura de carpetas y convenciones ya definidas en `AGENTS.md`.
 
## 1. Temas
 
La app usa **dos temas**, elegidos por rol, no por preferencia del sistema:
 
- **Tema oscuro** → todas las pantallas de **cliente** (Mi planning, Registro
  de ejercicio, Control semanal, Configuración, Biblioteca).
- **Tema oscuro también** para el **entrenador** (se igualó al del cliente
  para que la app se sienta como una sola pieza).
Define ambos como `ThemeData` (o `ColorScheme`) en `lib/core/theme/`, con un
único juego de tokens ya que ambos roles comparten el tema oscuro.
 
## 2. Tokens de color
 
| Token | Valor | Uso |
|---|---|---|
| `bg` | `#050404` | Fondo de pantalla |
| `surface` | `#121214` | Tarjetas, barras, inputs |
| `surface2` | `#1B1C1F` | Fondos secundarios (iconos, chips inactivos) |
| `surface3` | `#26282C` | Pistas de sliders, placeholders de imagen |
| `border` | `#2D2F33` | Bordes de tarjetas e inputs |
| `text` | `#F5F6F7` | Texto principal |
| `textMuted` | `#9CA2A9` | Texto secundario |
| `textFaint` | `#6C7278` | Texto terciario / deshabilitado |
| `accent` | `#1C85FF` | Color de marca: CTAs, foco, elementos activos |
| `accentInk` | `#FFFFFF` | Texto/iconos sobre fondo `accent` |
| `accentSoft` | `#1C85FF` al 16% opacidad | Fondos de estado activo/seleccionado |
| `secondary` | `#FFB136` (ámbar) | Dato "planificado" por el entrenador, distinto de lo que registra el cliente |
| `secondarySoft` | `#FFB136` al 16% opacidad | Chips/etiquetas secundarias |
| `success` | `#4ADE80` | Serie completada |
| `danger` | `#FF5A5F` | Errores / avisos |
 
Sombra estándar de tarjetas: `0 16px 32px rgba(0,0,0,0.45)` (puede
aproximarse con `BoxShadow` o un `elevation` moderado en Material).
 
## 3. Tipografía
 
- **Títulos / cifras destacadas**: Space Grotesk, 500–700. Úsala en nombres
  de ejercicio, títulos de pantalla y números grandes (ej. contador de
  series completadas).
- **Resto de la interfaz**: IBM Plex Sans, 400–600.
- Ambas están en Google Fonts; añade el paquete `google_fonts` o incrusta
  las fuentes como assets si se prefiere no depender de red.
Escala orientativa: 22–24px títulos de pantalla, 17–19px títulos de tarjeta,
14–15px cuerpo, 11–13px metadatos/etiquetas.
 
## 4. Espaciado y forma
 
- Radio de tarjetas grandes: 16–20px. Botones/CTAs: 14–16px. Chips/pastillas: 999px (circular).
- Padding exterior de pantalla: 20px horizontal.
- Separación entre bloques de una pantalla: 14–18px.
- Botones de acción principal (CTA): altura 52px, ancho completo, fondo `accent`, texto `accentInk`.
## 5. Patrones de componente
 
- **Chip de filtro**: borde + fondo sutil cuando está activo (`accentSoft`/`accent`), texto `textMuted` cuando inactivo.
- **Tarjeta**: fondo `surface`, borde 1px `border`, radio 16px, sombra estándar.
- **Slider** (usado en Control semanal): pista fina `surface3`, relleno y pulgar en `accent`, valor numérico alineado a la derecha de la etiqueta.
- **Interruptor (toggle)**: pista `surface3` apagado / `accent` encendido, círculo blanco.
- **Barra de navegación inferior (cliente)**: 5 destinos — Mi planning, Progreso, Control semanal, Biblioteca, Configuración. Icono + etiqueta, color `accent` en el ítem activo, `textFaint` en el resto.
- **Navegación del entrenador**: barra lateral en escritorio (4 destinos: Planificación, Clientes, Biblioteca, Ajustes); en móvil, los mismos 4 destinos como barra inferior.
## 6. Pantallas
 
### 6.1 Mi planning (cliente, móvil — pantalla de entrada tras login)
Cabecera con saludo y avatar. Tira horizontal de 7 días (el día actual resaltado en `accent`). Tarjeta de la sesión de hoy: título, progreso circular (series completadas), lista de ejercicios con estado (hecho / en curso / pendiente). Fila de estadísticas rápidas (próximo control, sesiones de la semana). CTA "Continuar entrenamiento". Barra de navegación inferior.
 
La sesión del día se presenta **separada por bloques**, con su nombre ("BLOQUE 1 · CALENTAMIENTO") y la nota del entrenador encima de sus ejercicios. Es solo presentación: el orden lo decide el entrenador y el modelo no cambia.

### 6.2 Registro de ejercicio (cliente, móvil)
Cabecera con flecha atrás, contador "Ejercicio X de N" y puntos de progreso. Fila superior: imagen del ejercicio (100×100, de la entidad `Ejercicio`) a la izquierda + grupo muscular, nombre y, debajo, los botones "Vídeo" y, a su derecha, "Descripción" (la explicación del ejercicio, en una hoja inferior); cada uno solo si existe. Por cada serie: una tarjeta con lo **planificado** por el entrenador (etiqueta discreta en color secundario) y, debajo, los campos editables de **kg / reps / RIR** que rellena el cliente, más un botón de check para marcarla completada. Una serie **al fallo** dice "Plan: 60 kg · al fallo", llega con las repeticiones **en blanco** (con "Al fallo" de pista: un número de partida se tomaría como objetivo) y el RIR en 0. En la lista del planning, el resumen del ejercicio dice cuántas son al fallo ("4 series · 1 al fallo"). Aviso de descanso recomendado. Nota de texto del entrenador. CTA fijo "Guardar y siguiente ejercicio".
 
### 6.0 Navegación: flecha y transiciones
Las **secciones principales** (las de la barra: Progreso, Control, Biblioteca y Ajustes del cliente; Clientes, Biblioteca, Packs y Ajustes del entrenador) **no llevan flecha de atrás** y se cambia entre ellas sin animación: cambiar de pestaña no es entrar en nada. Lo que se abre **dentro** de una sección (un ejercicio de la biblioteca, la ficha de un cliente...) sí lleva flecha y **entra deslizándose desde la derecha** (unos 280 ms) y sale por la derecha al volver; **la barra de navegación no se mueve** durante la transición (ni la inferior ni la lateral de escritorio), mientras que el CTA fijo de una pantalla sí viaja con ella; con "reducir movimiento", sin animación. Lo hacen las rutas (`PaginaDeSeccion` para secciones y rutas raíz, `paginaDeVista` para todo lo demás, siempre con `pageBuilder`) y el tema (`TransicionDeslizante`), no cada pantalla.

### 6.2bis Sesión completada (cliente)
Al guardar el último ejercicio de una sesión, antes de volver al planning, una celebración breve (unos 2 s) que termina sola: un check que se dibuja (círculo y trazo) sobre un círculo verde que crece con un rebote, una ráfaga de confeti en los colores de la app que sube y cae, "¡Sesión completada!" con "Día N · nombre", y tarjetas cuyas cifras suben contando: series hechas (de las planificadas), volumen en kg (solo fuerza, por lado x2) y minutos de cardio (si los hay). Debajo, **"Has superado la última vez"**: una tarjeta por ejercicio mejorado (más peso en la mejor serie; a igual peso, más repeticiones; en cardio, más minutos) con "antes → ahora" y una pastilla verde "+2,5 kg". Si había una vez anterior y no hay mejoras, una línea sobria; si es la primera vez, nada. Un toque en cualquier sitio lleva todo al final; con "reducir movimiento" del sistema sale ya quieta. CTA fijo "Volver al planning", que lleva al día terminado.

**Al confirmar una serie** (registro de ejercicio): el check se llena de verde con un rebote corto (solo al pasar de apagado a encendido, no al abrir un ejercicio ya registrado) y vibra levemente en Android. Si la serie confirmada supera a **la misma serie de la última vez** (más peso, o igual peso con más repeticiones), aparece bajo la serie, en su propia línea, una etiqueta verde que dice respecto a qué y desde dónde: "Mejora: +2,5 kg respecto a la semana pasada (60 kg)". Si esa semana no hizo el ejercicio y se compara con un día anterior, "respecto al 01/10". Entra con un salto y la vibración es más fuerte. En "Sesión completada", cada mejora dice también "respecto a la semana pasada" o "al 01/10". Sin confirmar no hay insignia, y al corregir la serie desaparece con el check.

Reglas de las animaciones de la app: nativas de Flutter y `flutter_animate`, sin animaciones de diseñador (Lottie, Rive); breves, que terminan solas (nada en bucle), que se pueden saltar y que respetan "reducir movimiento".

**Campos del control semanal**: el nombre de cada campo va **encima**, siempre visible ("Peso (kg)", "Cintura (cm)", "Horas de sueño (media de la semana)", "Notas (opcional)"), y dentro, como pista, un ejemplo del dato ("Ej.: 78,5", "Ej.: 7,5"). Las horas de sueño son obligatorias: sin ellas, al guardar sale el error en el propio campo. Las medidas van en **cuadrícula** (2 columnas en el móvil, 3 a partir de 560 px) y las horas de sueño ocupan media fila. Los campos numéricos solo admiten cifras y separador decimal. Al pulsar "Continuar", "Añadir foto" o "Guardar check-in" se validan **todos** los campos a la vez y cada error sale bajo su campo ("Escribe solo un número…", "Como mucho 999,99 kg."); el de un campo se va al corregirlo.

**Confirmación de guardado** (check-in del control semanal): en el centro de la pantalla, sobre un velo oscuro, una tarjeta con el check verde que se dibuja (el mismo de "Sesión completada") y "Check-in guardado correctamente". Se va sola a los ~2 s o con un toque; con "reducir movimiento", el check sale ya dibujado. Sustituye al aviso pequeño de abajo, que pasaba desapercibido.

**Botones CTA** (`BotonCta`): solo texto, sin flecha ni check al lado.

### 6.3 Control semanal (cliente, móvil — flujo de 2 pasos, uno visible a la vez)
**Paso 1 — Medidas corporales**: fecha + "Cambiar día", campos de peso (obligatorio) y medidas opcionales (pecho, cintura, cadera, cuádriceps, brazos), botón "Continuar".
**Paso 2 — Check-in de recuperación**: sliders para horas de sueño, estrés, agujetas y fatiga (valor numérico a la derecha de cada uno), campo de notas opcional, botón "Guardar check-in". La flecha atrás del paso 2 regresa al paso 1 sin perder los datos introducidos.
 
### 6.3bis Progreso (cliente; el entrenador lo ve desde la ficha del cliente)
Arriba, *Ejercicios* | *Medidas corporales* y, debajo, el periodo en un botón discreto ("Últimos 3 meses ▾") que abre un menú: último mes, 3 meses —por defecto—, 6 meses, último año, todo el histórico y "Elegir fechas…". La pantalla se simplificó porque se veía saturada: lo poco usado (periodo, filtros, orden) va detrás de un botón. **Ejercicios**: arriba, una tarjeta con las cifras del periodo separadas por líneas: sesiones, ejercicios que mejoran ("2 de 3" y debajo "ejercicios mejoran") y racha de semanas seguidas entrenando (la semana en curso sin nada no la rompe; "8+" si llega al principio del periodo; a cero no sale). Debajo, el buscador y a su lado un botón de filtros con el número de los activos, que abre una hoja desde abajo con orden (*Recientes* / *A–Z* / *Más mejorados*), tipo y grupo muscular (solo los que devuelven algo), "Quitar filtros" y "Listo"; debajo, una tarjeta por ejercicio hecho alguna vez: miniatura, nombre, "Pecho · hace 3 días · 65 kg × 8", minigráfica de la tendencia y el cambio en el periodo (+8 % verde, -5 % rojo). Lo que no se hizo en el periodo va al final, "Sin registros en este periodo". En escritorio el contenido va centrado, como mucho a 1100 px, las pestañas a 480 px, y la lista en cuadrícula (dos columnas desde 700 px de contenido, tres desde 1000) con la tarjeta en vertical: miniatura, nombre y datos arriba; minigráfica a todo el ancho y el % debajo. Al tocar una tarjeta, el **detalle** (vista interna, con flecha): periodo, métrica en chips (Peso máximo, Volumen total, Repeticiones totales, RIR medio; en cardio, Minutos), gráfica con el cambio en el periodo (se dibuja de izquierda a derecha al aparecer y al cambiar de métrica o de periodo, no al tocar un punto; cada punto es un **día**: al tocarlo se marca con un anillo y una guía, y debajo sale una tarjeta con la fecha, el valor de la métrica y las series de ese día; se cierra con la ✕ o tocando el mismo punto), **Récords** de siempre con su fecha (peso máximo y 1RM estimado; sin peso, más repeticiones; en cardio, la sesión más larga; debajo del 1RM, la serie de la que sale y un "¿Qué es?" que explica la fórmula de Epley con esa serie, porque casi nunca coincide con el peso de ese día) e historial **por sesión** ("15/11/2026 · 65 × 8 · 62,5 × 10"; una serie al fallo lleva "(al fallo)"). Los días con alguna serie al fallo son **puntos huecos** en la gráfica, con una leyenda debajo: cuentan igual, pero el pico de volumen o de repeticiones de ese día tiene explicación. **Medidas corporales**: cuadrícula (2 columnas; 3 en pantallas anchas) con una tarjeta por medida apuntada en el periodo: último valor, cambio desde el primer registro en su unidad ("-1,4 kg"), en gris porque subir o bajar no es bueno ni malo por sí mismo, y minigráfica. La tocada se resalta y debajo sale su gráfica con la lista de valores; tocar un punto lo marca en las dos. La gráfica se dibuja de izquierda a derecha al tocar otra medida. Sin medidas en el periodo, un aviso de que se apuntan en el control semanal.

### 6.4 Biblioteca (cliente, móvil)
Buscador y, debajo, los **filtros principales**, excluyentes: Todos, Fuerza, Cardio, Fortalecimiento y, solo para el entrenador, Dados de baja. **Solo con Fuerza o Fortalecimiento** aparece el filtro muscular en dos niveles: una fila con los grupos (Pierna, Pecho…, más "Sin clasificar" si hay alguno) y, al elegir uno, otra con sus músculos; los grupos y músculos salen de lo que hay en la biblioteca, no de la taxonomía completa. Fuerza y Fortalecimiento **comparten** el músculo elegido (pecho en Fuerza y luego Fortalecimiento da el fortalecimiento de pecho); al pasar a Todos, Cardio o Dados de baja se suelta, porque ahí no se ve. La lista muestra miniatura, nombre, "Grupo · Músculo principal", tipo (Fuerza / Cardio / Fortalecimiento) e indicador de vídeo; al filtrar por un músculo, los que solo lo trabajan de secundario van detrás y lo dicen.
 
### 6.5 Configuración (cliente, móvil)
Sección "Cómo te avisamos": notificaciones en el dispositivo (interruptor) y correo electrónico (siempre activo, de respaldo). Texto explicativo de cuándo se notifica.

Debajo, **"Instalar la app en el móvil"**: desplegable (plegado por defecto) con los pasos para iPhone —obligatorio Safari— y para Android. Va justo después de los avisos porque en iOS el push **no existe** hasta que la app está en la pantalla de inicio. El mismo bloque está en los ajustes del entrenador.
 
### 6.5bis Packs — entrenador
Quinto destino de su navegación, debajo de Biblioteca. Lista de packs con sus etiquetas de tipo ("Fuerza + Cardio", con un icono por tipo), cuántos ejercicios tiene cada uno y un aviso en ámbar en los vacíos ("Sin ejercicios · no se puede aplicar"). Dentro, la ficha: sus ejercicios en orden, con lo que tengan preparado debajo, y **flechas arriba/abajo** para moverlos —no se arrastra—. El formulario de añadir reutiliza el buscador y el filtro de la biblioteca, **sin restringir el tipo** (las etiquetas del pack son descriptivas), y enseña la tabla de series o el campo de minutos según el ejercicio elegido. El diálogo del pack elige sus etiquetas con chips, al menos una.

### 6.5ter Formularios de ejercicio en escritorio — entrenador
Por encima de 1000 px, los tres formularios largos aprovechan el ancho: el formulario crece hasta 720 px y a su derecha va un **panel fijo** de 400 px, que se desplaza por su cuenta. Al añadir un ejercicio a un bloque o a un pack, el panel es la biblioteca (buscador, tipos, filtro muscular ya abierto y lista); sigue a la vista después de elegir, con el elegido marcado, para cambiar de un toque. Al crear o editar un ejercicio, el panel son los **músculos secundarios**, y a la izquierda queda el resumen de los elegidos. En móvil no cambia nada: una columna, con eso entre los campos.

**Elegir ejercicio en escritorio (bloque y pack).** El panel de biblioteca se queda con todo el ancho que no necesita el formulario (que se mueve entre 500 y 768 px). Si el panel llega a 640 px, va en dos columnas con scroll propio: a la izquierda buscador, tipos y todos los músculos a la vista, a un clic, y el nombre del grupo filtra el grupo entero; a la derecha los ejercicios, en varias columnas si caben, que vuelven arriba con cada filtro nuevo. Con menos ancho sigue la columna única con el filtro plegable. Al añadir, el cursor empieza en el buscador; al editar, no.

### 6.5quater Control semanal del cliente — entrenador (solo consulta)
Desde la ficha del cliente: lista de los días con control, **por meses**, con flechas para viajar de uno a otro hasta donde haya controles; abre en el mes del último. Cada fila dice el día y un resumen (peso, sueño, estrés, agujetas, fatiga), o lo que falta ("Sin check-in"), porque medidas y check-in son guardados independientes. Al pulsar un día, su detalle en una sola pantalla: medidas, fotos y check-in, sin campos. Atrás vuelve a la lista en el mismo mes.

Las fotos de progreso, aquí y en el control del cliente, son miniaturas cuadradas y recortadas: al tocarlas se abren enteras a pantalla completa, sobre negro, con zoom.

### 6.5quinquies Informe de progresión en PDF — entrenador
Desde la ficha del cliente, "Informe de progresión". El periodo se elige con tres desplegables: **desde la semana del**, con un calendario: vale cualquier día, el informe empieza el lunes de su semana, y no deja elegir antes de su primera semana planificada ni después de hoy, **durante** N semanas (de partida 8) y **mesociclos de** N semanas (de partida 4; o "Sin dividir"). El reparto lo hace la app, **por fecha y hacia delante**: con 8 semanas y mesociclos de 4, las 4 primeras son el mesociclo 1 y las 4 siguientes el 2; con mesociclos de 2, cada pareja de semanas es uno. Una semana sin planificar no corre a las demás de mesociclo. Debajo, una tarjeta de solo lectura dice el periodo, cuántas semanas tienen planning y qué semanas caen en cada mesociclo. Debajo, una vista previa con las cifras (sesiones y series hechas, volumen medio, RIR) y las mayores mejoras, para comprobar que las semanas son las que se querían. Si la mitad o más de las series hechas son idénticas al plan, un aviso en ámbar que **no** sale en el PDF. Después, el texto libre de Aimar (vacío, no aparece): "Resumen del periodo", "Valoración del entrenador", "Foco principal" e "Hitos" de cada mesociclo y "Próximos pasos". En todos, una línea en blanco separa párrafos y una línea que empieza por "-" es un punto de lista, con lo que va antes de ":" en negrita. Al final, "Descargar PDF".

El PDF, en A4 y sobre blanco: cabecera azul con la marca "A I M A R   T R A I N E R" (dos palabras espaciadas, con más aire entre ellas), cliente, periodo, semanas, mesociclos y fecha; el resumen de Aimar como texto corrido y después las cuatro cifras; valoración en recuadro; gráfica de barras de volumen planificado frente a real por semana y su tabla, con el mesociclo de cada semana; el análisis por mesociclos (fechas, cifras de cada uno, foco e hitos); en página aparte, la progresión de cargas (barras de inicio frente a final de los que más mejoran y una tabla por grupo muscular con inicio, final, diferencia y 1RM estimado); próximos pasos; y una nota de cómo leerlo.

### 6.6 Planificación semanal — entrenador, escritorio
Barra superior: marca, selector de cliente, navegación de semana, botón "Guardar cambios". Barra lateral de navegación. Área principal: pestañas de día, bloques de ejercicios con series editables (kg/reps/RIR) en cuadrícula. Cada celda de repeticiones lleva dentro un botón **∞ "al fallo"**, por serie (lo habitual es que solo lo sea la última): marcada, la celda dice "Al fallo", el RIR pasa a un 0 que no se escribe, y al desmarcarla vuelve lo que había; una serie que se añade detrás nace normal. Igual en el formulario del ejercicio y en el de los packs. Panel fijo a la derecha para añadir a la sesión, con dos pestañas: **Biblioteca** (buscador, filtros, lista con botón "+") y **Packs** (lista de packs con su "+", que copia el pack entero al bloque que se elija; los vacíos salen con el "+" apagado). Bloques y ejercicios se reordenan con **flechas arriba/abajo** en su cabecera, no arrastrando.

El buscador de ejercicios lleva una **X para borrar lo escrito**, que solo aparece cuando hay algo que borrar.

Cada ejercicio de la cuadrícula tiene debajo **"Añadir serie"**: la fila nueva hereda lo de la anterior y queda pendiente de guardar.

Las **pestañas de día no se desplazan con el contenido**: quedan fijas arriba, sobre fondo opaco y con una línea de separación. Son el mando con el que se cambia de día, y un día con varios bloques es más largo que la pantalla: si se van con el scroll, hay que subir del todo para pasar al Día 2.
 
### 6.7 Planificación semanal — entrenador, móvil
Misma información que la vista de escritorio en una sola columna. El panel de biblioteca **no se muestra inline**: un botón flotante "+" abre un modal (hoja inferior) con buscador, filtros y lista de ejercicios para añadir. Barra de navegación inferior del entrenador.