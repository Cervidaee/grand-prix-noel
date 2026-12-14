-- Grand Prix de Noël 2026
-- À exécuter dans Supabase > SQL Editor.
-- Attention : ce script supprime les anciennes tables gp_* de ce projet.

create extension if not exists pgcrypto;

drop function if exists public.gp_find_players(text);
drop function if exists public.gp_create_player(text);
drop function if exists public.gp_get_player_predictions(uuid);
drop function if exists public.gp_save_predictions(uuid, integer[], integer[]);
drop function if exists public.gp_get_leaderboard();
drop function if exists public.gp_get_official_results();
drop function if exists public.gp_admin_check(text);
drop function if exists public.gp_admin_save_results(text, jsonb);

drop table if exists public.gp_predictions cascade;
drop table if exists public.gp_official_results cascade;
drop table if exists public.gp_players cascade;
drop table if exists public.gp_settings cascade;

create table public.gp_players (
  id uuid primary key default gen_random_uuid(),
  display_name text not null,
  created_at timestamptz not null default now()
);
create index gp_players_name_idx on public.gp_players (lower(display_name));

create table public.gp_predictions (
  player_id uuid primary key references public.gp_players(id) on delete cascade,
  race1 integer[] not null,
  race2 integer[] not null,
  updated_at timestamptz not null default now(),
  constraint race1_valid check (cardinality(race1)=3 and race1[1] between 0 and 12 and race1[2] between 0 and 12 and race1[3] between 0 and 12 and race1[1]<>race1[2] and race1[1]<>race1[3] and race1[2]<>race1[3]),
  constraint race2_valid check (cardinality(race2)=3 and race2[1] between 0 and 12 and race2[2] between 0 and 12 and race2[3] between 0 and 12 and race2[1]<>race2[2] and race2[1]<>race2[3] and race2[2]<>race2[3])
);
create table public.gp_official_results (
  race_no integer primary key check (race_no in (1,2)),
  podium integer[] not null,
  updated_at timestamptz not null default now(),
  constraint podium_valid check (cardinality(podium)=3 and podium[1] between 0 and 12 and podium[2] between 0 and 12 and podium[3] between 0 and 12 and podium[1]<>podium[2] and podium[1]<>podium[3] and podium[2]<>podium[3])
);
create table public.gp_settings (
  setting_key text primary key,
  setting_value text not null
);
insert into public.gp_settings(setting_key,setting_value)
values ('admin_password_hash', crypt('NOEL2026', gen_salt('bf')));

alter table public.gp_players enable row level security;
alter table public.gp_predictions enable row level security;
alter table public.gp_official_results enable row level security;
alter table public.gp_settings enable row level security;

-- Aucune lecture/écriture directe des tables depuis le navigateur.
revoke all on public.gp_players, public.gp_predictions, public.gp_official_results, public.gp_settings from anon, authenticated;

create or replace function public.gp_find_players(p_name text)
returns table(id uuid, display_name text)
language sql security definer set search_path=public
as $$
  select p.id,p.display_name from public.gp_players p
  where lower(trim(p.display_name))=lower(trim(p_name))
  order by p.created_at;
$$;

create or replace function public.gp_create_player(p_name text)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_id uuid; v_name text;
begin
  v_name:=trim(p_name);
  if v_name is null or length(v_name)<1 or length(v_name)>40 then raise exception 'Prénom invalide.'; end if;
  if now() > timestamptz '2026-12-18 23:59:00+01' then raise exception 'Les votes sont clôturés.'; end if;
  insert into public.gp_players(display_name) values(v_name) returning id,display_name into v_id,v_name;
  return jsonb_build_object('id',v_id,'display_name',v_name);
end $$;

create or replace function public.gp_get_player_predictions(p_player_id uuid)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare r public.gp_predictions%rowtype;
begin
  select * into r from public.gp_predictions where player_id=p_player_id;
  if not found then return jsonb_build_object('race1','[]'::jsonb,'race2','[]'::jsonb); end if;
  return jsonb_build_object('race1',to_jsonb(r.race1),'race2',to_jsonb(r.race2));
end $$;

create or replace function public.gp_save_predictions(p_player_id uuid,p_race1 integer[],p_race2 integer[])
returns boolean language plpgsql security definer set search_path=public
as $$
begin
  if now() > timestamptz '2026-12-18 23:59:00+01' then raise exception 'Les votes sont clôturés.'; end if;
  if not exists(select 1 from public.gp_players where id=p_player_id) then raise exception 'Joueur introuvable.'; end if;
  insert into public.gp_predictions(player_id,race1,race2,updated_at)
  values(p_player_id,p_race1,p_race2,now())
  on conflict(player_id) do update set race1=excluded.race1,race2=excluded.race2,updated_at=now();
  return true;
end $$;

create or replace function public.gp_get_official_results()
returns jsonb language sql security definer set search_path=public
as $$
  select jsonb_build_object(
    'race1',coalesce((select to_jsonb(podium) from public.gp_official_results where race_no=1),'[]'::jsonb),
    'race2',coalesce((select to_jsonb(podium) from public.gp_official_results where race_no=2),'[]'::jsonb)
  );
$$;

create or replace function public.gp_get_leaderboard()
returns jsonb language sql security definer set search_path=public
as $$
with scores as (
 select p.id,p.display_name,
   coalesce((select sum(case when a.pick=o.actual then 10 when a.pick=any(o.podium) then 3 else 0 end)
     from unnest(pr.race1) with ordinality a(pick,pos)
     cross join lateral (select podium, podium[a.pos] as actual from public.gp_official_results where race_no=1) o),0)::int as r1,
   coalesce((select sum(case when a.pick=o.actual then 10 when a.pick=any(o.podium) then 3 else 0 end)
     from unnest(pr.race2) with ordinality a(pick,pos)
     cross join lateral (select podium, podium[a.pos] as actual from public.gp_official_results where race_no=2) o),0)::int as r2
 from public.gp_players p left join public.gp_predictions pr on pr.player_id=p.id
), ranked as (
 select *,r1+r2 total,rank() over(order by r1+r2 desc) as rk from scores
)
select jsonb_build_object(
 'leaderboard',coalesce((select jsonb_agg(jsonb_build_object('rank',rk,'player_name',display_name,'race1_points',r1,'race2_points',r2,'total_points',total) order by total desc,lower(display_name)) from ranked),'[]'::jsonb),
 'official_results',public.gp_get_official_results()
);
$$;

create or replace function public.gp_admin_check(p_password text)
returns boolean language sql security definer set search_path=public
as $$
 select crypt(p_password,(select setting_value from public.gp_settings where setting_key='admin_password_hash')) =
        (select setting_value from public.gp_settings where setting_key='admin_password_hash');
$$;

create or replace function public.gp_admin_save_results(p_password text,p_results jsonb)
returns boolean language plpgsql security definer set search_path=public
as $$
declare n integer; arr integer[];
begin
 if not public.gp_admin_check(p_password) then raise exception 'Code administrateur incorrect.'; end if;
 for n in 1..2 loop
   select array_agg(value::integer order by ordinality) into arr
   from jsonb_array_elements_text(p_results->('race'||n)) with ordinality;
   if cardinality(arr)<>3 or arr[1] not between 0 and 12 or arr[2] not between 0 and 12 or arr[3] not between 0 and 12
      or arr[1]=arr[2] or arr[1]=arr[3] or arr[2]=arr[3] then
     raise exception 'Podium invalide pour la course %.',n;
   end if;
   insert into public.gp_official_results(race_no,podium,updated_at)
   values(n,arr,now()) on conflict(race_no) do update set podium=excluded.podium,updated_at=now();
 end loop;
 return true;
end $$;

grant execute on function public.gp_find_players(text) to anon, authenticated;
grant execute on function public.gp_create_player(text) to anon, authenticated;
grant execute on function public.gp_get_player_predictions(uuid) to anon, authenticated;
grant execute on function public.gp_save_predictions(uuid,integer[],integer[]) to anon, authenticated;
grant execute on function public.gp_get_leaderboard() to anon, authenticated;
grant execute on function public.gp_get_official_results() to anon, authenticated;
grant execute on function public.gp_admin_check(text) to anon, authenticated;
grant execute on function public.gp_admin_save_results(text,jsonb) to anon, authenticated;
