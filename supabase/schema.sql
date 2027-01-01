-- Base de datos de Mi dashboard (Supabase).
-- Una tabla con todos los apuntes, cada uno visible solo para su dueño.

create table if not exists public.docs (
  user_id    uuid not null default auth.uid() references auth.users on delete cascade,
  kind       text not null,          -- tareas, movs, deporte, eventos, secciones, cfg, objetivos, inversiones
  id         text not null,
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind, id)
);
alter table public.docs enable row level security;
drop policy if exists "cada uno lo suyo" on public.docs;
create policy "cada uno lo suyo" on public.docs for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
alter table public.docs replica identity full;
do $$ begin
  alter publication supabase_realtime add table public.docs;
exception when duplicate_object then null; end $$;

-- Clave privada para el atajo de Apple Pay
create table if not exists public.ap_tokens (
  user_id uuid primary key default auth.uid() references auth.users on delete cascade,
  token   text not null unique check (length(token) >= 24)
);
alter table public.ap_tokens enable row level security;
drop policy if exists "cada uno su clave" on public.ap_tokens;
create policy "cada uno su clave" on public.ap_tokens for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Categoría sugerida a partir del comercio (igual que en la web)
create or replace function public.cat_sugerida(c text) returns text
language sql immutable set search_path = '' as $$
  select case
    when c ~* '(chivi|silvia|novia)' then 'pareja'
    when c ~* '(apuesta|winamax|bet365|codere|sportium|bwin|pokerstars|luckia|retabet|betfair|888|casino|quiniela|porra)' then 'apuestas'
    when c ~* '(regalo|amigo invisible)' then 'regalos'
    when c ~* '(mercadona|carrefour|lidl|alcampo|eroski|aldi|ahorram|supermerc|\mdia\M|ikea)' then 'casa'
    when c ~* '(glovo|uber ?eats|just ?eat)' then 'comer'
    when c ~* '(repsol|cepsa|galp|shell|\mbp\M|plenoil|ballenoil|petroprix|gasolin|gasoil|carburante|parking|aparcam|peaje|itv|taller|neum[aá]tic|lavado)' then 'coche'
    when c ~* '(renfe|metro|cercan[ií]as|alsa|cabify|uber|bolt|taxi|abono|transporte|billete|bicimad)' then 'transporte'
    when c ~* '(p[aá]del|golf|gimnas|\mgym|decathlon|surf)' then 'deporte'
    when c ~* '(ryanair|iberia|vueling|airbnb|booking|hotel)' then 'viajes'
    when c ~* '(zara|primark|mango|pull|bershka|massimo|peluquer|perfum|druni|sephora|ropa|pantal|camis|zapat|abrigo|vinted)' then 'ropa'
    when c ~* '(farmac|dentist|hospital|cl[ií]nica|[oó]ptica)' then 'salud'
    when c ~* '(cine|teatro|loter|entradas|ticketmaster|netflix|spotify)' then 'ocio'
    when c ~* '(apple\.com|icloud|claude|anthropic|google one|openai)' then 'suscrip'
    when c ~* '(restaur|bar\M|caf[eé]|cerve|birra|copa|cena|comida|burger|mcdonald|kfc|telepizza|domino|starbucks|glovo|uber ?eats|just ?eat|tapas|sushi|kebab|pizza|poke)' then 'comer'
    else 'otros' end
$$;

-- Lo que llama el atajo de Apple Pay del iPhone
drop function if exists public.apple_pay(text, text, text);
create or replace function public.apple_pay(t text, comercio text, importe text, nombre text default null)
returns text language plpgsql security definer set search_path = '' as $$
declare
  u uuid; v numeric; s text; n timestamp := now() at time zone 'Europe/Madrid';
  id text := 'ap-' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISSMS') || floor(random()*1000)::int;
  com text := nullif(trim(coalesce(comercio, '')), '');
  nom text := nullif(trim(coalesce(nombre, '')), '');
  con text; ct text;
begin
  if t is null or length(t) < 24 then raise exception 'clave no válida'; end if;
  select user_id into u from public.ap_tokens where token = t;
  if u is null then raise exception 'clave no válida'; end if;
  s := regexp_replace(coalesce(importe, ''), '[^0-9,.\-]', '', 'g');
  if s ~ ',' then s := replace(replace(s, '.', ''), ',', '.'); end if;
  v := abs(nullif(s, '')::numeric);
  if v is null or v = 0 or v > 100000 then raise exception 'importe no válido'; end if;
  con := coalesce(nom, com, 'Apple Pay');
  con := upper(left(con, 1)) || substr(con, 2);
  ct := public.cat_sugerida(con);
  if ct = 'otros' and com is not null then ct := public.cat_sugerida(com); end if;
  insert into public.docs (user_id, kind, id, data) values (u, 'movs', id, jsonb_strip_nulls(jsonb_build_object(
    'tipo', 'Gasto', 'concepto', left(con, 120),
    'importe', round(v, 2), 'mes', extract(month from n)::int, 'anio', extract(year from n)::int,
    't', (extract(epoch from clock_timestamp()) * 1000)::bigint,
    'cat', ct, 'ap', true, 'com', case when nom is not null and com is not null and lower(nom) <> lower(com) then left(com, 120) end)));
  return 'Apuntado: ' || left(con, 60) || ' · ' || replace(to_char(round(v, 2), 'FM999990.00'), '.', ',') || ' €';
end $$;
revoke all on function public.apple_pay(text, text, text, text) from public;
grant execute on function public.apple_pay(text, text, text, text) to anon, authenticated;

-- Lo que llama el atajo de Siri: «pantalones 50 euros, cervezas 30 euros» → varios gastos
create or replace function public.dictado(t text, texto text)
returns text language plpgsql security definer set search_path = '' as $$
declare
  u uuid; m text[]; c text; tp text; v numeric; k int := 0; res text := '';
  n timestamp := now() at time zone 'Europe/Madrid';
begin
  if t is null or length(t) < 24 then raise exception 'clave no válida'; end if;
  select user_id into u from public.ap_tokens where token = t;
  if u is null then raise exception 'clave no válida'; end if;
  for m in select regexp_matches(coalesce(texto, ''), '([^0-9]*)([0-9]+(?:[.,][0-9]{1,2})?)[[:space:]]*(?:€|euros?)', 'gi') loop
    c := regexp_replace(m[1], '^[[:space:],.;:]*((y|e|luego|también)[[:space:]]+)?', '', 'i');
    c := btrim(regexp_replace(c, '[[:space:],.;:]+$', ''));
    tp := 'Gasto';
    if c ~* '^ingreso' then tp := 'Ingreso'; c := btrim(regexp_replace(c, '^ingreso[[:space:],:]*', '', 'i'));
    elsif c ~* '^inversi[oó]n' then tp := 'Inversión'; c := btrim(regexp_replace(c, '^inversi[oó]n[[:space:],:]*', '', 'i'));
    elsif c ~* '^gasto' then c := btrim(regexp_replace(c, '^gasto[[:space:],:]*', '', 'i')); end if;
    v := replace(m[2], ',', '.')::numeric;
    if v <= 0 or v > 100000 then continue; end if;
    if c = '' then c := 'Sin concepto'; end if;
    c := upper(left(c, 1)) || substr(c, 2);
    k := k + 1;
    insert into public.docs (user_id, kind, id, data) values (u, 'movs',
      'sr-' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISSMS') || k,
      jsonb_strip_nulls(jsonb_build_object('tipo', tp, 'concepto', left(c, 120), 'importe', round(v, 2),
        'mes', extract(month from n)::int, 'anio', extract(year from n)::int,
        't', (extract(epoch from clock_timestamp()) * 1000)::bigint + k,
        'cat', case when tp = 'Gasto' then public.cat_sugerida(c) when tp = 'Ingreso' then (case when c ~* '(apuesta|winamax|bet365|codere|sportium|bwin|pokerstars|luckia|retabet|betfair|888|casino|quiniela|porra)' then 'apuestas' when c ~* 'n[oó]mina|sueldo|salario' then 'nomina' when c ~* 'pap[aá]|mam[aá]|familia|abuel' then 'familia' when c ~* 'inter[eé]s|dividend|saveback' then 'intereses' else 'oingresos' end) end, 'siri', true)));
    res := res || case when k > 1 then ', ' else '' end || c || ' ' || replace(to_char(round(v, 2), 'FM999990.00'), '.', ',') || ' €';
  end loop;
  if k = 0 then return 'No he entendido ningún importe. Di, por ejemplo: gasolina 40 euros.'; end if;
  return 'Apuntado: ' || res;
end $$;
revoke all on function public.dictado(text, text) from public;
grant execute on function public.dictado(text, text) to anon, authenticated;
