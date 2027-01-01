-- Smart House 1 — tambah notifikasi saat subsistem kembali online.
-- Jalankan sekali di Supabase SQL Editor, SETELAH 20261216000000_alerts_and_chart.sql.

create or replace function public.detect_alerts()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  new_gas     numeric := (new.readings ->> 'gas_ppm')::numeric;
  new_flame   boolean := coalesce((new.readings ->> 'flame')::boolean, false);
  old_flame   boolean := coalesce((old.readings ->> 'flame')::boolean, false);
  new_battery numeric := (new.readings ->> 'battery_pct')::numeric;
begin
  if new.type = 'safety' then
    -- Sekali per kejadian: gas_high baru menyala lagi setelah gas < ambang - 10.
    if new.gas_high and not old.gas_high then
      perform public.push_alert(
        'high_gas',
        'Peringatan Kadar Gas Tinggi!',
        format(
          'Sensor keamanan membaca kadar gas %s ppm (> %s ppm).',
          round(new_gas),
          public.gas_alert_ppm()
        ),
        'safety',
        'critical'
      );
    end if;
    if new_flame and not old_flame then
      perform public.push_alert(
        'flame',
        'Api Terdeteksi!',
        'Sensor api pada subsistem keamanan mendeteksi nyala api.',
        'safety',
        'critical'
      );
    end if;
  end if;

  if new.type = 'energy' and new.has_alert and not old.has_alert then
    perform public.push_alert(
      'low_battery',
      'Kapasitas Baterai Rendah',
      format('Baterai sistem berada di %s%%. Periksa pengisian panel surya.', round(new_battery)),
      'energy',
      'warning'
    );
  end if;

  if old.is_online and not new.is_online then
    perform public.push_alert(
      new.type || '_offline',
      format('Subsistem %s Offline', new.title),
      'Perangkat ESP32 subsistem ini tidak merespons koneksi.',
      new.type,
      'warning'
    );
  elsif not old.is_online and new.is_online then
    perform public.push_alert(
      new.type || '_online',
      format('Subsistem %s Kembali Online', new.title),
      'Perangkat ESP32 subsistem ini kembali terhubung.',
      new.type,
      'info'
    );
  end if;

  return null;
end;
$$;
