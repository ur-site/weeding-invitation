-- =====================================================================
--  Invitation de mariage · base RSVP (Supabase / PostgreSQL 15+)
--  À exécuter une fois dans Supabase › SQL Editor.
--  Les invités n'accèdent jamais aux tables directement : tout passe par
--  les fonctions submit_rsvp / get_rsvp, qui valident côté serveur.
-- =====================================================================
create extension if not exists pgcrypto;

create table if not exists public.weddings (
  id            uuid primary key default gen_random_uuid(),
  slug          text not null unique,
  title         text not null,
  starts_at     timestamptz not null,
  timezone      text not null default 'Africa/Algiers',
  rsvp_deadline timestamptz,
  created_at    timestamptz not null default now()
);

create table if not exists public.wedding_events (
  id              uuid primary key default gen_random_uuid(),
  wedding_id      uuid not null references public.weddings(id) on delete cascade,
  code            text not null,
  name            text not null,
  starts_at       timestamptz,
  rsvp_selectable boolean not null default true,
  sort            int not null default 0,
  unique (wedding_id, code)
);

create table if not exists public.guest_invitations (
  id          uuid primary key default gen_random_uuid(),
  wedding_id  uuid not null references public.weddings(id) on delete cascade,
  invite_code text not null unique,
  guest_name  text not null,
  max_guests  int  not null default 2 check (max_guests between 1 and 10),
  created_at  timestamptz not null default now()
);

create table if not exists public.rsvp_responses (
  id                uuid primary key default gen_random_uuid(),
  wedding_id        uuid not null references public.weddings(id) on delete cascade,
  invitation_id     uuid references public.guest_invitations(id) on delete set null,
  edit_token        uuid not null unique default gen_random_uuid(),
  confirmation_code text not null unique,
  full_name         text not null check (char_length(full_name) between 2 and 120),
  attendance        text not null check (attendance in ('yes','no','later')),
  partner_name      text check (partner_name is null or char_length(partner_name) between 2 and 120),
  guests            int  not null default 1 check (guests between 1 and 10),
  main_course       text check (main_course is null or char_length(main_course) <= 60),
  drink             text check (drink is null or char_length(drink) <= 60),
  song              text check (song is null or char_length(song) <= 150),
  message           text check (message is null or char_length(message) <= 1000),
  submit_count      int  not null default 1,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);
create index if not exists rsvp_responses_wedding_idx on public.rsvp_responses(wedding_id);

create table if not exists public.rsvp_dietary (
  response_id uuid primary key references public.rsvp_responses(id) on delete cascade,
  details     text not null check (char_length(details) between 1 and 300)
);

create table if not exists public.rsvp_event_attendance (
  response_id uuid not null references public.rsvp_responses(id) on delete cascade,
  event_id    uuid not null references public.wedding_events(id) on delete cascade,
  primary key (response_id, event_id)
);

-- Aucun accès direct aux tables pour les visiteurs anonymes.
alter table public.weddings              enable row level security;
alter table public.wedding_events        enable row level security;
alter table public.guest_invitations     enable row level security;
alter table public.rsvp_responses        enable row level security;
alter table public.rsvp_dietary          enable row level security;
alter table public.rsvp_event_attendance enable row level security;
revoke all on public.weddings, public.wedding_events, public.guest_invitations,
              public.rsvp_responses, public.rsvp_dietary, public.rsvp_event_attendance
  from anon, authenticated;

-- ---------------------------------------------------------------------
--  Lecture d'une réponse par son jeton secret (pour « Modifier ma réponse »)
-- ---------------------------------------------------------------------
create or replace function public.rsvp_json(r public.rsvp_responses)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'token', r.edit_token, 'code', r.confirmation_code, 'full_name', r.full_name,
    'attendance', r.attendance, 'partner_name', r.partner_name, 'guests', r.guests,
    'main_course', r.main_course, 'drink', r.drink, 'song', r.song, 'message', r.message,
    'dietary', (select d.details from rsvp_dietary d where d.response_id = r.id),
    'events', coalesce((select jsonb_agg(e.code order by e.sort) from rsvp_event_attendance a
                        join wedding_events e on e.id = a.event_id where a.response_id = r.id), '[]'::jsonb),
    'updated_at', r.updated_at)
$$;

create or replace function public.get_rsvp(p_token uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select rsvp_json(r) from rsvp_responses r where r.edit_token = p_token
$$;

-- ---------------------------------------------------------------------
--  Envoi / mise à jour d'une réponse (validation côté serveur)
--  Erreurs : message 'validation:<champ>:<texte>' ou 'deadline' / 'unknown_wedding'
-- ---------------------------------------------------------------------
create or replace function public.submit_rsvp(p_wedding_slug text, p_payload jsonb, p_token uuid default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  w        weddings;
  r        rsvp_responses;
  v_name   text := btrim(coalesce(p_payload->>'full_name',''));
  v_att    text := p_payload->>'attendance';
  v_with   boolean := coalesce((p_payload->>'with_partner')::boolean, false);
  v_part   text := nullif(btrim(coalesce(p_payload->>'partner_name','')),'');
  v_guests int;
  v_main   text := nullif(btrim(coalesce(p_payload->>'main_course','')),'');
  v_drink  text := nullif(btrim(coalesce(p_payload->>'drink','')),'');
  v_song   text := nullif(btrim(coalesce(p_payload->>'song','')),'');
  v_msg    text := nullif(btrim(coalesce(p_payload->>'message','')),'');
  v_diet   text := nullif(btrim(coalesce(p_payload->>'dietary','')),'');
  v_events text[] := coalesce(array(select jsonb_array_elements_text(coalesce(p_payload->'events','[]'::jsonb))), '{}');
  v_bad    text;
begin
  select * into w from weddings where slug = p_wedding_slug;
  if not found then raise exception 'unknown_wedding'; end if;
  if w.rsvp_deadline is not null and now() > w.rsvp_deadline then raise exception 'deadline'; end if;

  if char_length(v_name) < 2 or char_length(v_name) > 120 then raise exception 'validation:full_name:Indiquez votre nom complet.'; end if;
  if v_att is null or v_att not in ('yes','no','later') then raise exception 'validation:attendance:Choisissez une réponse.'; end if;
  if v_msg is not null and char_length(v_msg) > 1000 then raise exception 'validation:message:Message trop long (1000 caractères max).'; end if;

  if v_att = 'yes' then
    begin v_guests := coalesce((p_payload->>'guests')::int, 1);
    exception when others then raise exception 'validation:guests:Nombre de personnes invalide.'; end;
    if v_guests < 1 or v_guests > 10 then raise exception 'validation:guests:Entre 1 et 10 personnes.'; end if;
    if v_with and (v_part is null or char_length(v_part) < 2) then raise exception 'validation:partner_name:Indiquez le nom de votre accompagnant(e).'; end if;
    if v_main is null then raise exception 'validation:main_course:Choisissez votre plat.'; end if;
    if char_length(v_main) > 60 or coalesce(char_length(v_drink),0) > 60 then raise exception 'validation:main_course:Choix invalide.'; end if;
    if coalesce(char_length(v_song),0) > 150 then raise exception 'validation:song:150 caractères maximum.'; end if;
    if coalesce(char_length(v_diet),0) > 300 then raise exception 'validation:dietary:300 caractères maximum.'; end if;
    if cardinality(v_events) = 0 then raise exception 'validation:events:Cochez au moins un moment.'; end if;
    select string_agg(x, ',') into v_bad from unnest(v_events) x
      where not exists (select 1 from wedding_events e where e.wedding_id = w.id and e.code = x and e.rsvp_selectable);
    if v_bad is not null then raise exception 'validation:events:Moment inconnu (%).', v_bad; end if;
  else
    v_guests := 1; v_part := null; v_main := null; v_drink := null; v_song := null; v_diet := null; v_events := '{}'; v_with := false;
  end if;
  if not v_with then v_part := null; end if;

  if p_token is not null then
    select * into r from rsvp_responses where edit_token = p_token and wedding_id = w.id for update;
  end if;

  if r.id is null then
    insert into rsvp_responses (wedding_id, edit_token, confirmation_code, full_name, attendance, partner_name, guests, main_course, drink, song, message)
    values (w.id, coalesce(p_token, gen_random_uuid()),
            upper(left(regexp_replace(w.slug,'[^a-zA-Z]','','g'),2)) || '-' || upper(encode(gen_random_bytes(3),'hex')),
            v_name, v_att, v_part, v_guests, v_main, v_drink, v_song, v_msg)
    returning * into r;
  else
    update rsvp_responses set full_name = v_name, attendance = v_att, partner_name = v_part, guests = v_guests,
           main_course = v_main, drink = v_drink, song = v_song, message = v_msg,
           submit_count = submit_count + 1, updated_at = now()
     where id = r.id returning * into r;
  end if;

  delete from rsvp_dietary where response_id = r.id;
  if v_diet is not null then insert into rsvp_dietary(response_id, details) values (r.id, v_diet); end if;
  delete from rsvp_event_attendance where response_id = r.id;
  insert into rsvp_event_attendance(response_id, event_id)
    select r.id, e.id from wedding_events e where e.wedding_id = w.id and e.code = any(v_events);

  return rsvp_json(r);
end $$;

revoke all on function public.submit_rsvp(text, jsonb, uuid), public.get_rsvp(uuid), public.rsvp_json(public.rsvp_responses) from public;
grant execute on function public.submit_rsvp(text, jsonb, uuid), public.get_rsvp(uuid) to anon, authenticated;

-- Vue pratique pour la famille (Supabase › Table editor › rsvp_overview) — non exposée aux invités
create or replace view public.rsvp_overview with (security_invoker = true) as
select r.confirmation_code, r.full_name, r.attendance, r.partner_name, r.guests, r.main_course, r.drink,
       d.details as dietary, r.song, r.message,
       (select string_agg(e.name, ', ' order by e.sort) from rsvp_event_attendance a join wedding_events e on e.id = a.event_id where a.response_id = r.id) as moments,
       r.submit_count, r.created_at, r.updated_at, w.slug as wedding
from rsvp_responses r join weddings w on w.id = r.wedding_id left join rsvp_dietary d on d.response_id = r.id;
revoke all on public.rsvp_overview from anon, authenticated;

-- ---------------------------------------------------------------------
--  Données du mariage (adaptez si vous changez CONFIG dans index.html)
-- ---------------------------------------------------------------------
insert into public.weddings (slug, title, starts_at, timezone, rsvp_deadline)
values ('yasmine-2026', 'Mariage de Yasmine Akoubache', '2026-12-23 18:00+01', 'Africa/Algiers', '2026-12-15 23:59+01')
on conflict (slug) do update set title = excluded.title, starts_at = excluded.starts_at, rsvp_deadline = excluded.rsvp_deadline;

insert into public.wedding_events (wedding_id, code, name, starts_at, rsvp_selectable, sort)
select w.id, e.code, e.name, e.starts_at::timestamptz, e.sel, e.sort
from public.weddings w, (values
  ('accueil','Accueil des invités','2026-12-23 18:00+01',true ,1),
  ('entree' ,'Entrée de la mariée','2026-12-23 19:30+01',false,2),
  ('diner'  ,'Dîner'              ,'2026-12-23 21:00+01',true ,3),
  ('gateau' ,'Gâteau & danse'     ,'2026-12-23 22:30+01',false,4)) as e(code,name,starts_at,sel,sort)
where w.slug = 'yasmine-2026'
on conflict (wedding_id, code) do update set name = excluded.name, starts_at = excluded.starts_at, rsvp_selectable = excluded.rsvp_selectable, sort = excluded.sort;
