-- Grand Prix de Noël : nouvelle base simplifiée.
-- À exécuter dans Supabase > SQL Editor sur le projet voulu.
-- IMPORTANT : ce script supprime les anciennes tables/fonctions GP connues.
create extension if not exists pgcrypto;

drop function if exists public.gp_get_state(text) cascade;
drop function if exists public.gp_save_prediction(text,text,integer,text,text,text) cascade;
drop function if exists public.gp_admin_check(text,text) cascade;
drop function if exists public.gp_set_result(text,integer,text,text,text) cascade;
drop function if exists public.gp_lock_course(text,integer,boolean) cascade;

drop table if exists public.gp_state cascade;
drop table if exists public.gp_predictions cascade;
drop table if exists public.gp_results cascade;
drop table if exists public.gp_participants cascade;
drop table if exists public.gp_config cascade;

create table public.gp_participants (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 1 and 40),
  created_at timestamptz not null default now()
);
create index gp_participants_name_idx on public.gp_participants (lower(name));

create table public.gp_predictions (
  participant_id uuid not null references public.gp_participants(id) on delete cascade,
  race_no integer not null check (race_no in (1,2)),
  first_place text not null,
  second_place text not null,
  third_place text not null,
  updated_at timestamptz not null default now(),
  primary key (participant_id,race_no),
  check (first_place <> second_place and first_place <> third_place and second_place <> third_place)
);
create table public.gp_results (
  race_no integer primary key check (race_no in (1,2)),
  first_place text not null,
  second_place text not null,
  third_place text not null,
  updated_at timestamptz not null default now(),
  check (first_place <> second_place and first_place <> third_place and second_place <> third_place)
);
create table public.gp_config (
  singleton boolean primary key default true check(singleton),
  admin_password_hash text not null
);
-- Change ce code après l'installation, dans ce script, avant exécution si tu le souhaites.
insert into public.gp_config(singleton,admin_password_hash)
values(true, crypt('NOEL2026', gen_salt('bf')));

alter table public.gp_participants enable row level security;
alter table public.gp_predictions enable row level security;
alter table public.gp_results enable row level security;
alter table public.gp_config enable row level security;
revoke all on public.gp_participants,public.gp_predictions,public.gp_results,public.gp_config from anon,authenticated;

create or replace function public.gp_list_participants()
returns table(id uuid,name text)
language sql security definer set search_path=public
as $$ select p.id,p.name from public.gp_participants p order by p.created_at; $$;

create or replace function public.gp_create_participant(p_name text)
returns table(id uuid,name text)
language plpgsql security definer set search_path=public
as $$
declare v_id uuid;
begin
  if p_name is null or char_length(trim(p_name)) not between 1 and 40 then
    raise exception 'Prénom invalide.';
  end if;
  insert into public.gp_participants(name) values(trim(regexp_replace(p_name,'\s+',' ','g'))) returning gp_participants.id into v_id;
  return query select p.id,p.name from public.gp_participants p where p.id=v_id;
end; $$;

create or replace function public.gp_get_predictions(p_participant_id uuid)
returns table(race_no integer,first_place text,second_place text,third_place text)
language sql security definer set search_path=public
as $$ select p.race_no,p.first_place,p.second_place,p.third_place from public.gp_predictions p where p.participant_id=p_participant_id order by p.race_no; $$;

create or replace function public.gp_save_prediction(p_participant_id uuid,p_race_no integer,p_first_place text,p_second_place text,p_third_place text)
returns void language plpgsql security definer set search_path=public
as $$
begin
  if p_race_no not in (1,2) or p_first_place is null or p_second_place is null or p_third_place is null
     or p_first_place=p_second_place or p_first_place=p_third_place or p_second_place=p_third_place then
    raise exception 'Podium invalide.';
  end if;
  if not exists(select 1 from public.gp_participants where id=p_participant_id) then raise exception 'Participant introuvable.'; end if;
  insert into public.gp_predictions(participant_id,race_no,first_place,second_place,third_place)
  values(p_participant_id,p_race_no,p_first_place,p_second_place,p_third_place)
  on conflict(participant_id,race_no) do update set first_place=excluded.first_place,second_place=excluded.second_place,third_place=excluded.third_place,updated_at=now();
end; $$;

create or replace function public.gp_get_results()
returns table(race_no integer,first_place text,second_place text,third_place text)
language sql security definer set search_path=public
as $$ select r.race_no,r.first_place,r.second_place,r.third_place from public.gp_results r order by r.race_no; $$;

create or replace function public.gp_get_leaderboard()
returns table(participant_name text,points integer)
language sql security definer set search_path=public
as $$
  select p.name,
    coalesce(sum(case
      when pr.race_no is null then 0
      else (case when pr.first_place=res.first_place then 10 when pr.first_place in (res.first_place,res.second_place,res.third_place) then 3 else 0 end)
         + (case when pr.second_place=res.second_place then 10 when pr.second_place in (res.first_place,res.second_place,res.third_place) then 3 else 0 end)
         + (case when pr.third_place=res.third_place then 10 when pr.third_place in (res.first_place,res.second_place,res.third_place) then 3 else 0 end)
    end),0)::integer
  from public.gp_participants p
  left join public.gp_predictions pr on pr.participant_id=p.id
  left join public.gp_results res on res.race_no=pr.race_no
  group by p.id,p.name order by 2 desc,p.name asc;
$$;

create or replace function public.gp_admin_check(p_admin_code text)
returns boolean language sql security definer set search_path=public
as $$ select crypt(coalesce(p_admin_code,''),c.admin_password_hash)=c.admin_password_hash from public.gp_config c where c.singleton=true; $$;

create or replace function public.gp_set_result(p_admin_code text,p_race_no integer,p_first_place text,p_second_place text,p_third_place text)
returns void language plpgsql security definer set search_path=public
as $$
declare v_hash text;
begin
  select admin_password_hash into v_hash from public.gp_config where singleton=true;
  if v_hash is null or crypt(coalesce(p_admin_code,''),v_hash)<>v_hash then raise exception 'Code administrateur incorrect.'; end if;
  if p_race_no not in (1,2) or p_first_place is null or p_second_place is null or p_third_place is null
     or p_first_place=p_second_place or p_first_place=p_third_place or p_second_place=p_third_place then raise exception 'Podium invalide.'; end if;
  insert into public.gp_results(race_no,first_place,second_place,third_place)
  values(p_race_no,p_first_place,p_second_place,p_third_place)
  on conflict(race_no) do update set first_place=excluded.first_place,second_place=excluded.second_place,third_place=excluded.third_place,updated_at=now();
end; $$;

revoke all on function public.gp_list_participants() from public;
revoke all on function public.gp_create_participant(text) from public;
revoke all on function public.gp_get_predictions(uuid) from public;
revoke all on function public.gp_save_prediction(uuid,integer,text,text,text) from public;
revoke all on function public.gp_get_results() from public;
revoke all on function public.gp_get_leaderboard() from public;
revoke all on function public.gp_admin_check(text) from public;
revoke all on function public.gp_set_result(text,integer,text,text,text) from public;
grant execute on function public.gp_list_participants() to anon,authenticated;
grant execute on function public.gp_create_participant(text) to anon,authenticated;
grant execute on function public.gp_get_predictions(uuid) to anon,authenticated;
grant execute on function public.gp_save_prediction(uuid,integer,text,text,text) to anon,authenticated;
grant execute on function public.gp_get_results() to anon,authenticated;
grant execute on function public.gp_get_leaderboard() to anon,authenticated;
grant execute on function public.gp_admin_check(text) to anon,authenticated;
grant execute on function public.gp_set_result(text,integer,text,text,text) to anon,authenticated;
