-- GRAND PRIX DE NOËL — Supabase
-- À coller dans Supabase > SQL Editor > New query, puis Run.
-- Remplace les deux codes ci-dessous par des codes personnels AVANT l'exécution.
-- Ne partage pas le code administrateur avec les participants.

create extension if not exists pgcrypto;

create table if not exists public.gp_state (
  id integer primary key check (id = 1),
  group_code_hash text not null,
  admin_code_hash text not null,
  predictions jsonb not null default '[]'::jsonb,
  results jsonb not null default '{}'::jsonb,
  locked jsonb not null default '{"1":false,"2":false}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.gp_state enable row level security;
revoke all on public.gp_state from anon, authenticated;
drop policy if exists "no direct access" on public.gp_state;

-- Initialisation : remplace les codes avant d'exécuter.
insert into public.gp_state (id, group_code_hash, admin_code_hash)
values (1, crypt('NOEL2026', gen_salt('bf')), crypt('ADMIN-CHANGE-MOI', gen_salt('bf')))
on conflict (id) do nothing;

create or replace function public.gp_get_state(p_access_code text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.gp_state%rowtype;
begin
  select * into s from public.gp_state where id=1;
  if s.id is null or s.group_code_hash <> crypt(p_access_code, s.group_code_hash) then
    raise exception 'Code du groupe incorrect';
  end if;
  return jsonb_build_object('predictions',s.predictions,'results',s.results,'locked',s.locked,'updated_at',s.updated_at);
end; $$;

create or replace function public.gp_admin_check(p_access_code text,p_admin_code text)
returns boolean language plpgsql security definer set search_path = public, extensions as $$
declare s public.gp_state%rowtype;
begin
  select * into s from public.gp_state where id=1;
  if s.id is null or s.group_code_hash <> crypt(p_access_code,s.group_code_hash) or s.admin_code_hash <> crypt(p_admin_code,s.admin_code_hash) then
    raise exception 'Code administrateur incorrect';
  end if;
  return true;
end; $$;

create or replace function public.gp_save_prediction(p_access_code text,p_participant text,p_course integer,p_first text,p_second text,p_third text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.gp_state%rowtype; arr jsonb; item jsonb;
begin
  if p_participant not in ('Mathieu','Maëlle','Florian','Axel','Fanny','Didier','Marine','François','Milan','Brice','Énora','Céline','Renald')
    or p_course not in (1,2) or p_first=p_second or p_first=p_third or p_second=p_third then
    raise exception 'Pronostic invalide';
  end if;
  select * into s from public.gp_state where id=1 for update;
  if s.group_code_hash <> crypt(p_access_code,s.group_code_hash) then raise exception 'Code du groupe incorrect'; end if;
  if coalesce((s.locked->>p_course::text)::boolean,false) then raise exception 'Cette course est verrouillée'; end if;
  arr := coalesce(s.predictions,'[]'::jsonb);
  select coalesce(jsonb_agg(x),'[]'::jsonb) into arr from jsonb_array_elements(arr) x
    where not (x->>'participant'=p_participant and (x->>'course')::integer=p_course);
  item := jsonb_build_object('participant',p_participant,'course',p_course,'first',p_first,'second',p_second,'third',p_third);
  arr := arr || jsonb_build_array(item);
  update public.gp_state set predictions=arr,updated_at=now() where id=1;
  return item;
end; $$;

create or replace function public.gp_set_result(p_access_code text,p_admin_code text,p_course integer,p_first text,p_second text,p_third text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.gp_state%rowtype; r jsonb;
begin
  if p_course not in (1,2) or p_first=p_second or p_first=p_third or p_second=p_third then raise exception 'Résultat invalide'; end if;
  select * into s from public.gp_state where id=1 for update;
  if s.group_code_hash <> crypt(p_access_code,s.group_code_hash) or s.admin_code_hash <> crypt(p_admin_code,s.admin_code_hash) then raise exception 'Accès administrateur refusé'; end if;
  if coalesce((s.locked->>p_course::text)::boolean,false) then raise exception 'Course déjà verrouillée'; end if;
  r:=jsonb_build_object('first',p_first,'second',p_second,'third',p_third);
  update public.gp_state set results=jsonb_set(coalesce(results,'{}'::jsonb),array[p_course::text],r,true),updated_at=now() where id=1;
  return r;
end; $$;

create or replace function public.gp_lock_course(p_access_code text,p_admin_code text,p_course integer)
returns boolean language plpgsql security definer set search_path = public, extensions as $$
declare s public.gp_state%rowtype;
begin
  if p_course not in (1,2) then raise exception 'Course invalide'; end if;
  select * into s from public.gp_state where id=1 for update;
  if s.group_code_hash <> crypt(p_access_code,s.group_code_hash) or s.admin_code_hash <> crypt(p_admin_code,s.admin_code_hash) then raise exception 'Accès administrateur refusé'; end if;
  if not (s.results ? p_course::text) then raise exception 'Enregistre le résultat avant de verrouiller'; end if;
  update public.gp_state set locked=jsonb_set(coalesce(locked,'{}'::jsonb),array[p_course::text],'true'::jsonb,true),updated_at=now() where id=1;
  return true;
end; $$;

revoke all on function public.gp_get_state(text) from public;
revoke all on function public.gp_admin_check(text,text) from public;
revoke all on function public.gp_save_prediction(text,text,integer,text,text,text) from public;
revoke all on function public.gp_set_result(text,text,integer,text,text,text) from public;
revoke all on function public.gp_lock_course(text,text,integer) from public;

grant execute on function public.gp_get_state(text) to anon, authenticated;
grant execute on function public.gp_admin_check(text,text) to anon, authenticated;
grant execute on function public.gp_save_prediction(text,text,integer,text,text,text) to anon, authenticated;
grant execute on function public.gp_set_result(text,text,integer,text,text,text) to anon, authenticated;
grant execute on function public.gp_lock_course(text,text,integer) to anon, authenticated;

-- Pour changer les codes plus tard, réexécuter en mettant à jour les hash :
-- update public.gp_state set group_code_hash=crypt('NOUVEAU-CODE-GROUPE',gen_salt('bf')),
-- admin_code_hash=crypt('NOUVEAU-CODE-ADMIN',gen_salt('bf')) where id=1;
