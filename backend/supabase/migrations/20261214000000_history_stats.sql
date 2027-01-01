-- Statistik periode dihitung dari data mentah sensor_readings, bukan dari
-- bucket get_history: rata-rata bucket tidak berbobot, dan min/maks bucket
-- meredam puncak (mis. lonjakan gas), sedangkan jumlah data jadi jumlah bucket.
create function public.get_history_stats(p_subsystem text, p_days integer)
returns table (
  parameter_name text,
  sample_count   bigint,
  avg_value      double precision,
  min_value      double precision,
  max_value      double precision,
  last_at        timestamptz
)
language sql
stable
security invoker
set search_path = ''
as $$
  select r.parameter_name,
         count(*),
         round(avg(r.value)::numeric, 1)::double precision,
         min(r.value),
         max(r.value),
         max(r.recorded_at)
  from public.sensor_readings r
  where r.subsystem = p_subsystem
    and r.recorded_at >= now() - make_interval(days => least(greatest(p_days, 1), 30))
  group by r.parameter_name;
$$;

revoke execute on function public.get_history_stats(text, integer) from public, anon;
grant execute on function public.get_history_stats(text, integer) to authenticated;
