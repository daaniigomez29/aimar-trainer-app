-- Series al fallo.
--
-- EL PROBLEMA: Aimar quiere pedir series "hasta el fallo": un peso, y tantas
-- repeticiones como salgan. Las repeticiones planificadas eran obligatorias y
-- mayores que cero, asi que ponia 100, y los clientes creian que tenian que
-- llegar a 100 (Daniel, 2026-12-01).
--
-- LA SOLUCION: `al_fallo` en la serie planificada y en la del pack. Al fallo,
-- las repeticiones van vacias (no 0: un 0 multiplicaria por cero el volumen en
-- cualquier calculo que no lo conociera) y el RIR es 0 o vacio, porque al fallo
-- es RIR 0 por definicion. Lo que registra el cliente no cambia: apunta sus
-- repeticiones como siempre, y la vista de progreso sabe si la serie era al
-- fallo cruzandola con su planificada.
--
-- Las funciones que copian series (guardar, duplicar, aplicar un pack) se
-- reescriben solo para llevar la columna; sin ella, una serie al fallo se
-- copiaria como normal y sin repeticiones, y el check la rechazaria.

-- ---------------------------------------------------------------------------
-- Las columnas
-- ---------------------------------------------------------------------------
alter table series_planificadas
  add column al_fallo boolean not null default false,
  alter column repeticiones_planificadas drop not null,
  drop constraint repeticiones_positivas,
  -- OJO con el `coalesce`: sin el, una serie normal sin repeticiones da
  -- `null > 0` = null, y un check que da null **pasa**. Probado en local.
  add constraint repeticiones_o_al_fallo check (
    case
      when al_fallo then repeticiones_planificadas is null
      else coalesce(repeticiones_planificadas > 0, false)
    end
  ),
  add constraint al_fallo_es_rir_cero check (
    not al_fallo or rir_planificado is null or rir_planificado = 0
  );

alter table pack_series
  add column al_fallo boolean not null default false,
  alter column repeticiones drop not null,
  drop constraint repeticiones_positivas,
  add constraint repeticiones_o_al_fallo check (
    case
      when al_fallo then repeticiones is null
      else coalesce(repeticiones > 0, false)
    end
  ),
  add constraint al_fallo_es_rir_cero check (
    not al_fallo or rir is null or rir = 0
  );

-- ---------------------------------------------------------------------------
-- Lo que Aimar ya habia planificado "al fallo" con 100 repeticiones
-- ---------------------------------------------------------------------------
--
-- Confirmado por Daniel (2026-12-01): 50 repeticiones o mas siempre fueron "al
-- fallo". Se convierten para que el plan diga lo que queria decir; lo que hizo
-- el cliente (`series_realizadas`) no se toca.
--
-- El trigger de "las semanas pasadas no se tocan" solo frena al entrenador
-- (`es_entrenador()`); una migracion corre como `postgres` y pasa.
update series_planificadas
set al_fallo = true,
    repeticiones_planificadas = null,
    rir_planificado = 0
where repeticiones_planificadas >= 50;

update pack_series
set al_fallo = true,
    repeticiones = null,
    rir = 0
where repeticiones >= 50;

-- ---------------------------------------------------------------------------
-- Guardar un ejercicio planificado (antes: 20261002100000)
-- ---------------------------------------------------------------------------
create or replace function guardar_ejercicio_planificado(
  -- `null` para crear; con valor, edita ese ejercicio.
  p_id uuid,
  p_bloque_id uuid,
  p_ejercicio_id uuid,
  p_orden integer,
  p_descanso_seg integer,
  p_minutos numeric,
  -- [{"numero_serie": 1, "repeticiones": 10, "peso": 60, "rir": 2,
  --   "al_fallo": false}, ...]. Al fallo, "repeticiones" va a null.
  -- Vacio para Cardio.
  p_series jsonb
) returns uuid
  language plpgsql
  security invoker
  set search_path = public, pg_temp
as $$
declare
  v_id uuid;
begin
  if p_id is null then
    insert into ejercicios_planificados (
      bloque_id, ejercicio_id, orden,
      descanso_planificado_seg, minutos_planificados
    ) values (
      p_bloque_id, p_ejercicio_id, p_orden,
      p_descanso_seg, p_minutos
    )
    returning id into v_id;
  else
    update ejercicios_planificados set
      bloque_id = p_bloque_id,
      ejercicio_id = p_ejercicio_id,
      orden = p_orden,
      descanso_planificado_seg = p_descanso_seg,
      minutos_planificados = p_minutos
    where id = p_id
    returning id into v_id;

    -- Cero filas con RLS activo no distingue "no existe" de "no puedes tocarla".
    if v_id is null then
      raise exception 'Ese ejercicio planificado ya no existe'
        using errcode = 'no_data_found';
    end if;

    -- Se reemplazan siempre, incluso por una lista vacia: al pasar de Fuerza a
    -- Cardio hay que dejar el ejercicio sin series.
    delete from series_planificadas where ejercicio_planificado_id = v_id;
  end if;

  if p_series is not null and jsonb_array_length(p_series) > 0 then
    insert into series_planificadas (
      ejercicio_planificado_id, numero_serie,
      repeticiones_planificadas, peso_planificado, rir_planificado, al_fallo
    )
    select
      v_id,
      (serie ->> 'numero_serie')::integer,
      (serie ->> 'repeticiones')::integer,
      (serie ->> 'peso')::numeric,
      (serie ->> 'rir')::integer,
      coalesce((serie ->> 'al_fallo')::boolean, false)
    from jsonb_array_elements(p_series) as serie;
  end if;

  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Guardar un ejercicio del pack (antes: 20261019090000)
-- ---------------------------------------------------------------------------
create or replace function guardar_ejercicio_del_pack(
  -- `null` para crear; con valor, edita ese.
  p_id uuid,
  p_pack_id uuid,
  p_ejercicio_id uuid,
  p_orden integer,
  p_descanso_seg integer,
  p_minutos numeric,
  -- [{"numero_serie": 1, "repeticiones": 10, "peso": 60, "rir": 2}, ...]
  -- Vacio tambien vale: las series son opcionales en un pack.
  p_series jsonb
) returns uuid
  language plpgsql
  security invoker
  set search_path = public, pg_temp
as $$
declare
  v_id uuid;
begin
  if p_id is null then
    insert into pack_ejercicios (
      pack_id, ejercicio_id, orden, descanso_seg, minutos
    )
    values (p_pack_id, p_ejercicio_id, p_orden, p_descanso_seg, p_minutos)
    returning id into v_id;
  else
    update pack_ejercicios
    set ejercicio_id = p_ejercicio_id,
        orden = p_orden,
        descanso_seg = p_descanso_seg,
        minutos = p_minutos
    where id = p_id
    returning id into v_id;

    -- Con RLS, un update prohibido no da error: no toca filas (trampa 8).
    if v_id is null then
      raise exception 'Ese ejercicio del pack ya no existe'
        using errcode = 'no_data_found';
    end if;

    delete from pack_series where pack_ejercicio_id = v_id;
  end if;

  insert into pack_series (
    pack_ejercicio_id, numero_serie, repeticiones, peso, rir, al_fallo
  )
  select
    v_id,
    (serie->>'numero_serie')::integer,
    (serie->>'repeticiones')::integer,
    (serie->>'peso')::numeric,
    (serie->>'rir')::integer,
    coalesce((serie->>'al_fallo')::boolean, false)
  from jsonb_array_elements(coalesce(p_series, '[]'::jsonb)) as serie;

  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Aplicar un pack a un bloque (antes: 20261021090000)
-- ---------------------------------------------------------------------------
create or replace function aplicar_pack_a_bloque(
  p_pack_id uuid,
  p_bloque_id uuid
) returns jsonb
  language plpgsql
  security invoker
  set search_path = public, pg_temp
as $$
declare
  v_orden integer;
  v_anadidos integer := 0;
  v_omitidos integer := 0;
  v_nuevo uuid;
  v_ejercicio record;
begin
  -- Los dos `select` pasan por RLS: si el pack o el bloque no son visibles para
  -- quien llama, esto sale por "ya no existe" sin distinguir de "no puedes".
  if not exists (select 1 from packs where id = p_pack_id) then
    raise exception 'Ese pack ya no existe' using errcode = 'no_data_found';
  end if;
  if not exists (select 1 from bloques_ejercicio where id = p_bloque_id) then
    raise exception 'Ese bloque ya no existe' using errcode = 'no_data_found';
  end if;

  select coalesce(max(orden), 0) into v_orden
  from ejercicios_planificados where bloque_id = p_bloque_id;

  select count(*) into v_omitidos
  from pack_ejercicios pe
  join ejercicios e on e.id = pe.ejercicio_id
  where pe.pack_id = p_pack_id and e.estado <> 'activo';

  for v_ejercicio in
    select pe.id, pe.ejercicio_id, pe.descanso_seg, pe.minutos,
           planifica_con_minutos(e.tipo) as por_minutos
    from pack_ejercicios pe
    join ejercicios e on e.id = pe.ejercicio_id
    where pe.pack_id = p_pack_id and e.estado = 'activo'
    order by pe.orden
  loop
    v_orden := v_orden + 1;

    insert into ejercicios_planificados (
      bloque_id, ejercicio_id, orden, descanso_planificado_seg,
      minutos_planificados
    )
    values (
      p_bloque_id,
      v_ejercicio.ejercicio_id,
      v_orden,
      v_ejercicio.descanso_seg,
      case when v_ejercicio.por_minutos then v_ejercicio.minutos end
    )
    returning id into v_nuevo;

    insert into series_planificadas (
      ejercicio_planificado_id, numero_serie,
      repeticiones_planificadas, peso_planificado, rir_planificado, al_fallo
    )
    select v_nuevo, ps.numero_serie, ps.repeticiones, ps.peso, ps.rir,
           ps.al_fallo
    from pack_series ps
    where ps.pack_ejercicio_id = v_ejercicio.id
    order by ps.numero_serie;

    v_anadidos := v_anadidos + 1;
  end loop;

  if v_anadidos = 0 and v_omitidos = 0 then
    raise exception 'Ese pack no tiene ejercicios'
      using errcode = 'check_violation';
  end if;

  return jsonb_build_object(
    'ejercicios_anadidos', v_anadidos,
    'ejercicios_omitidos', v_omitidos
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Duplicar un planning (antes: 20261011100000)
-- ---------------------------------------------------------------------------
create or replace function duplicar_planning(
  p_origen uuid,
  p_fecha_inicio date
) returns jsonb
  language plpgsql
  security invoker
  set search_path = public, pg_temp
as $$
declare
  v_cliente uuid;
  v_objetivo text;
  v_nuevo uuid;
  v_sesion_nueva uuid;
  v_bloque_nuevo uuid;
  v_ejercicio_nuevo uuid;
  v_orden integer;
  v_omitidos integer := 0;
  v_sesion record;
  v_bloque record;
  v_ejercicio record;
begin
  if semana_pasada(p_fecha_inicio) then
    raise exception 'No se puede duplicar sobre una semana que ya ha pasado'
      using errcode = 'check_violation';
  end if;

  select cliente_id, nombre_objetivo into v_cliente, v_objetivo
  from plannings_semanales
  where id = p_origen;

  if v_cliente is null then
    raise exception 'Ese planning ya no existe'
      using errcode = 'no_data_found';
  end if;

  insert into plannings_semanales (cliente_id, fecha_inicio, nombre_objetivo)
  values (v_cliente, p_fecha_inicio, v_objetivo)
  returning id into v_nuevo;

  for v_sesion in
    select id, nombre, orden
    from sesiones_entrenamiento
    where planning_id = p_origen
    order by orden
  loop
    insert into sesiones_entrenamiento (planning_id, nombre, orden)
    values (v_nuevo, v_sesion.nombre, v_sesion.orden)
    returning id into v_sesion_nueva;

    for v_bloque in
      select id, tipo, orden, notas
      from bloques_ejercicio
      where sesion_id = v_sesion.id
      order by orden
    loop
      insert into bloques_ejercicio (sesion_id, tipo, orden, notas)
      values (v_sesion_nueva, v_bloque.tipo, v_bloque.orden, v_bloque.notas)
      returning id into v_bloque_nuevo;

      v_omitidos := v_omitidos + (
        select count(*)
        from ejercicios_planificados ep
        join ejercicios e on e.id = ep.ejercicio_id
        where ep.bloque_id = v_bloque.id and e.estado <> 'activo'
      );

      v_orden := 0;
      for v_ejercicio in
        select ep.id, ep.ejercicio_id, ep.descanso_planificado_seg,
               ep.minutos_planificados
        from ejercicios_planificados ep
        join ejercicios e on e.id = ep.ejercicio_id
        where ep.bloque_id = v_bloque.id and e.estado = 'activo'
        order by ep.orden
      loop
        v_orden := v_orden + 1;

        insert into ejercicios_planificados (
          bloque_id, ejercicio_id, orden,
          descanso_planificado_seg, minutos_planificados
        )
        values (
          v_bloque_nuevo, v_ejercicio.ejercicio_id, v_orden,
          v_ejercicio.descanso_planificado_seg, v_ejercicio.minutos_planificados
        )
        returning id into v_ejercicio_nuevo;

        insert into series_planificadas (
          ejercicio_planificado_id, numero_serie,
          repeticiones_planificadas, peso_planificado, rir_planificado,
          al_fallo
        )
        select
          v_ejercicio_nuevo, sp.numero_serie,
          sp.repeticiones_planificadas, sp.peso_planificado, sp.rir_planificado,
          sp.al_fallo
        from series_planificadas sp
        where sp.ejercicio_planificado_id = v_ejercicio.id
        order by sp.numero_serie;
      end loop;
    end loop;
  end loop;

  return jsonb_build_object(
    'planning_id', v_nuevo,
    'ejercicios_omitidos', v_omitidos
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- La vista de progreso dice si cada serie era al fallo
-- ---------------------------------------------------------------------------
--
-- Para que Progreso no trate como normal una serie de 30 repeticiones al fallo
-- (1RM disparado, RIR medio arrastrado a 0). Va al final: `create or replace
-- view` solo deja anadir columnas detras de las que ya hay.
create or replace view vista_progreso_ejercicios
with (security_invoker = on) as
select
  p.cliente_id,
  ep.ejercicio_id,
  e.nombre as ejercicio_nombre,
  e.tipo as ejercicio_tipo,
  s.id as sesion_id,
  s.fecha_realizada as fecha,
  sr.numero_serie,
  sr.repeticiones_realizadas,
  sr.peso_real,
  sr.rir_real,
  null::numeric as minutos_realizados,
  e.peso_por_lado,
  coalesce(sp.al_fallo, false) as al_fallo
from series_realizadas sr
join ejercicios_planificados ep on ep.id = sr.ejercicio_planificado_id
-- `left`: el cliente puede hacer mas series de las planificadas, y esas no
-- tienen planificada con la que cruzarse; cuentan como normales.
left join series_planificadas sp
  on sp.ejercicio_planificado_id = sr.ejercicio_planificado_id
 and sp.numero_serie = sr.numero_serie
join ejercicios e on e.id = ep.ejercicio_id
join bloques_ejercicio b on b.id = ep.bloque_id
join sesiones_entrenamiento s on s.id = b.sesion_id
join plannings_semanales p on p.id = s.planning_id
where s.fecha_realizada is not null

union all

select
  p.cliente_id,
  ep.ejercicio_id,
  e.nombre,
  e.tipo,
  s.id,
  s.fecha_realizada,
  null::integer,
  null::integer,
  null::numeric,
  null::integer,
  ep.minutos_realizados,
  e.peso_por_lado,
  false
from ejercicios_planificados ep
join ejercicios e on e.id = ep.ejercicio_id
join bloques_ejercicio b on b.id = ep.bloque_id
join sesiones_entrenamiento s on s.id = b.sesion_id
join plannings_semanales p on p.id = s.planning_id
where ep.minutos_realizados is not null and s.fecha_realizada is not null;
