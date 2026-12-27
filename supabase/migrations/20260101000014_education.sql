-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 14 — Eğitim: dersler, canlı seminerler, uzmana sor
--
--  • courses / course_lessons : personelin düzenlediği dersler (metin ve / veya video bağlantısı)
--  • webinars                 : canlı seminer takvimi (personel girer; kayıt olana hatırlatma gider)
--  • questions / answers      : üyelerin soruları ve yanıtlar (uzman yanıtı rozetlidir)
-- ════════════════════════════════════════════════════════════════════════════

-- ── Dersler ────────────────────────────────────────────────────────────────
create table public.courses (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  title text not null check (char_length(title) between 3 and 120),
  category text not null check (char_length(category) between 2 and 40),
  level text not null default 'Başlangıç' check (level in ('Başlangıç', 'Orta', 'İleri')),
  summary text check (summary is null or char_length(summary) <= 600),
  cover text check (cover is null or char_length(cover) <= 300),
  sort_order smallint not null default 0,
  is_published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.courses is 'Dersler (PERSONEL düzenler).';
comment on column public.courses.cover is '"asset:<yol>" uygulamayla gelen görsel; aksi hâlde content-media kovasındaki yol.';
create index courses_list_idx on public.courses (sort_order) where is_published;
select private.setup_content_table('public.courses');

create table public.course_lessons (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses (id) on delete cascade,
  "position" smallint not null default 0,
  title text not null check (char_length(title) between 3 and 160),
  body text check (body is null or char_length(body) <= 20000),
  video_url text check (video_url is null or video_url ~ '^https://'),
  minutes smallint not null default 3 check (minutes between 1 and 600),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (body is not null or video_url is not null)
);
comment on table public.course_lessons is 'Bir dersin bölümleri: metin ve / veya video bağlantısı (PERSONEL düzenler).';
create index course_lessons_course_idx on public.course_lessons (course_id, "position");
select private.setup_content_table('public.course_lessons');

create table public.course_enrollments (
  user_id uuid not null references public.profiles (id) on delete cascade,
  course_id uuid not null references public.courses (id) on delete cascade,
  done_lessons uuid[] not null default '{}',
  created_at timestamptz not null default now(),
  primary key (user_id, course_id)
);
comment on table public.course_enrollments is 'Üyenin ders listesi ve tamamladığı bölümler.';
create index course_enrollments_course_idx on public.course_enrollments (course_id);

create or replace function private.course_json(c public.courses, p_full boolean default false)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', c.id, 'slug', c.slug, 'title', c.title, 'category', c.category, 'level', c.level, 'summary', c.summary, 'cover', c.cover,
    'lesson_count', count(l.id), 'minutes', coalesce(sum(l.minutes), 0),
    'enrolled', bool_or(e.user_id is not null), 'done_count', coalesce(max(cardinality(e.done_lessons)), 0),
    'lessons', coalesce(jsonb_agg(
      jsonb_build_object('id', l.id, 'title', l.title, 'minutes', l.minutes, 'has_video', l.video_url is not null,
                         'done', coalesce(l.id = any (e.done_lessons), false))
      || case when p_full then jsonb_build_object('body', l.body, 'video_url', l.video_url) else '{}'::jsonb end
      order by l."position", l.created_at) filter (where l.id is not null), '[]'::jsonb))
  from (select 1) x
  left join public.course_lessons l on l.course_id = c.id
  left join public.course_enrollments e on e.course_id = c.id and e.user_id = (select auth.uid())
$$;

create or replace function public.list_courses()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.course_json(c) order by c.sort_order, c.created_at), '[]'::jsonb)
  from public.courses c
  where c.is_published and exists (select 1 from public.course_lessons l where l.course_id = c.id)
$$;

create or replace function public.get_course(p_slug text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  c public.courses;
begin
  select * into c from public.courses x where x.slug = p_slug and (x.is_published or private.is_staff());
  if not found then
    perform private.raise_error('not_found', 'Ders bulunamadı.', 'PT404');
  end if;
  return private.course_json(c, true);
end
$$;

create or replace function public.set_course_enrollment(p_course_id uuid, p_enrolled boolean)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
begin
  if p_enrolled then
    insert into public.course_enrollments (user_id, course_id)
    select v_uid, c.id from public.courses c where c.id = p_course_id and c.is_published on conflict do nothing;
  else
    delete from public.course_enrollments where user_id = v_uid and course_id = p_course_id;
  end if;
end
$$;

-- Bölümü tamamlandı yapar / geri alır; ders listede değilse ekler.
create or replace function public.set_lesson_done(p_lesson_id uuid, p_done boolean)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_course uuid;
begin
  select l.course_id into v_course from public.course_lessons l join public.courses c on c.id = l.course_id
  where l.id = p_lesson_id and c.is_published;
  if not found then
    perform private.raise_error('not_found', 'Ders bölümü bulunamadı.', 'PT404');
  end if;
  insert into public.course_enrollments (user_id, course_id) values (v_uid, v_course) on conflict do nothing;
  update public.course_enrollments set done_lessons = case when p_done
      then array_append(array_remove(done_lessons, p_lesson_id), p_lesson_id) else array_remove(done_lessons, p_lesson_id) end
  where user_id = v_uid and course_id = v_course;
end
$$;

-- ── Canlı seminerler ───────────────────────────────────────────────────────
create table public.webinars (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 3 and 160),
  description text check (description is null or char_length(description) <= 2000),
  host text check (host is null or char_length(host) <= 120),
  starts_at timestamptz not null,
  minutes smallint not null default 60 check (minutes between 10 and 600),
  join_url text check (join_url is null or join_url ~ '^https://'),
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.webinars is 'Canlı seminer takvimi (PERSONEL girer). Katılım bağlantısı yalnızca kayıtlı üyelere gösterilir.';
create index webinars_upcoming_idx on public.webinars (starts_at) where is_published;
select private.setup_content_table('public.webinars');

create table public.webinar_registrations (
  webinar_id uuid not null references public.webinars (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (webinar_id, user_id)
);
create index webinar_registrations_user_idx on public.webinar_registrations (user_id);

create or replace function public.list_webinars(p_limit integer default 10)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', w.id, 'title', w.title, 'description', w.description, 'host', w.host, 'starts_at', w.starts_at, 'minutes', w.minutes,
      'registered', r.user_id is not null, 'join_url', case when r.user_id is not null then w.join_url end,
      'registration_count', (select count(*) from public.webinar_registrations x where x.webinar_id = w.id)) order by w.starts_at), '[]'::jsonb)
  from (select * from public.webinars x where x.is_published and x.starts_at + make_interval(mins => x.minutes) > now()
        order by x.starts_at limit least(greatest(coalesce(p_limit, 10), 1), 50)) w
  left join public.webinar_registrations r on r.webinar_id = w.id and r.user_id = (select auth.uid())
$$;

create or replace function public.set_webinar_registration(p_webinar_id uuid, p_registered boolean)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
begin
  if not p_registered then
    delete from public.webinar_registrations where webinar_id = p_webinar_id and user_id = v_uid;
    return;
  end if;
  insert into public.webinar_registrations (webinar_id, user_id)
  select w.id, v_uid from public.webinars w
  where w.id = p_webinar_id and w.is_published and w.starts_at + make_interval(mins => w.minutes) > now()
  on conflict do nothing;
  if not exists (select 1 from public.webinar_registrations r where r.webinar_id = p_webinar_id and r.user_id = v_uid) then
    perform private.raise_error('not_found', 'Bu seminer bulunamadı ya da sona erdi.', 'PT404');
  end if;
end
$$;

-- ── Uzmana sor ─────────────────────────────────────────────────────────────
create type public.question_topic as enum ('vet', 'agronomy');
comment on type public.question_topic is 'vet (Veteriner), agronomy (Ziraat).';

create table public.questions (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles (id) on delete cascade,
  topic public.question_topic not null,
  body text not null check (char_length(body) between 10 and 1000),
  answer_count integer not null default 0,
  hidden_at timestamptz,
  client_id uuid,
  created_at timestamptz not null default now()
);
comment on table public.questions is 'Uzmana sorulan sorular (herkese açık okunur).';
create index questions_feed_idx on public.questions (created_at desc) where hidden_at is null;
create index questions_author_idx on public.questions (author_id);
create unique index questions_client_idx on public.questions (author_id, client_id) where client_id is not null;

create table public.answers (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references public.questions (id) on delete cascade,
  author_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) between 5 and 3000),
  is_expert boolean not null default false,
  hidden_at timestamptz,
  created_at timestamptz not null default now()
);
comment on column public.answers.is_expert is 'Yanıt anında diploması / mesleği doğrulanmış hekim, uzman ya da ekip üyesi miydi?';
create index answers_question_idx on public.answers (question_id, created_at);
create index answers_author_idx on public.answers (author_id);

create or replace function private.answers_sync_count()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_question uuid := coalesce(new.question_id, old.question_id);
begin
  update public.questions q set answer_count = (select count(*) from public.answers a where a.question_id = q.id and a.hidden_at is null)
  where q.id = v_question;
  return null;
end
$$;
create trigger answers_sync_count after insert or delete or update of hidden_at on public.answers
  for each row execute function private.answers_sync_count();

create or replace function private.question_json(q public.questions)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object('id', q.id, 'topic', q.topic, 'body', q.body, 'answer_count', q.answer_count, 'created_at', q.created_at,
    'author_name', (select p.display_name from public.profiles p where p.id = q.author_id),
    'is_mine', q.author_id is not distinct from (select auth.uid()),
    'has_expert_answer', exists (select 1 from public.answers a where a.question_id = q.id and a.is_expert and a.hidden_at is null))
$$;

create or replace function public.list_questions(p_topic public.question_topic default null, p_page integer default 1, p_page_size integer default 10)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_size integer := least(greatest(coalesce(p_page_size, 10), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_total integer;
  v_items jsonb;
begin
  select count(*) into v_total from (select 1 from public.questions q where q.hidden_at is null and (p_topic is null or q.topic = p_topic) limit 10001) t;
  select coalesce(jsonb_agg(private.question_json(q) order by q.created_at desc), '[]'::jsonb) into v_items
  from (select * from public.questions x where x.hidden_at is null and (p_topic is null or x.topic = p_topic)
        order by x.created_at desc limit v_size offset (v_page - 1) * v_size) q;
  return jsonb_build_object('items', v_items, 'total', least(v_total, 10000), 'total_capped', v_total > 10000, 'page', v_page, 'page_size', v_size);
end
$$;

create or replace function public.get_question(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  q public.questions;
begin
  select * into q from public.questions x where x.id = p_id and (x.hidden_at is null or private.is_staff());
  if not found then
    perform private.raise_error('not_found', 'Soru bulunamadı.', 'PT404');
  end if;
  return private.question_json(q) || jsonb_build_object('answers', (
    select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'body', a.body, 'is_expert', a.is_expert, 'created_at', a.created_at,
             'author', private.profile_card_json(a.author_id), 'is_mine', a.author_id is not distinct from auth.uid())
             order by a.is_expert desc, a.created_at), '[]'::jsonb)
    from (select * from public.answers x where x.question_id = q.id and x.hidden_at is null order by x.is_expert desc, x.created_at limit 100) a));
end
$$;

-- {topic: vet | agronomy, body, client_id}
create or replace function public.ask_question(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  q public.questions;
begin
  if v_client is not null then
    select * into q from public.questions x where x.author_id = v_uid and x.client_id = v_client;
    if found then
      return private.question_json(q);
    end if;
  end if;
  perform private.enforce_rate_limit('question', 'question_daily_limit', 10, interval '1 day');
  insert into public.questions (author_id, topic, body, client_id)
  values (v_uid, private.arg_enum(p, 'topic', 'Alan', 'public.question_topic', true)::public.question_topic,
          private.arg_text(p, 'body', 'Soru', 1000, true, 10), v_client)
  returning * into q;
  return private.question_json(q);
end
$$;

create or replace function public.answer_question(p_question_id uuid, p_body text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  q public.questions;
  v_expert boolean;
begin
  select * into q from public.questions x where x.id = p_question_id and x.hidden_at is null;
  if not found then
    perform private.raise_error('not_found', 'Soru bulunamadı.', 'PT404');
  end if;
  perform private.enforce_rate_limit('answer', 'answer_hourly_limit', 20, interval '1 hour');
  -- Veteriner sorusunda yalnızca diploması doğrulanmış hekim "uzman" sayılır.
  select case when q.topic = 'vet' then pr.vet_verified else pr.professional_verified end or private.is_staff() into v_expert
  from public.profiles pr where pr.id = v_uid;
  insert into public.answers (question_id, author_id, body, is_expert)
  values (q.id, v_uid, private.arg_text(jsonb_build_object('body', p_body), 'body', 'Yanıt', 3000, true, 5), coalesce(v_expert, false));
  if q.author_id <> v_uid then
    perform private.notify(q.author_id, 'system', 'question.answered',
      case when v_expert then 'Soruna uzman yanıtı geldi' else 'Sorun yanıtlandı' end, left(q.body, 160),
      jsonb_build_object('route', '/egitim-danismanlik?soru=' || q.id, 'question_id', q.id), v_uid);
  end if;
  return public.get_question(q.id);
end
$$;

create or replace function public.delete_question(p_id uuid)
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$ delete from public.questions q where q.id = p_id and q.author_id = (select auth.uid()) $$;

create or replace function public.delete_answer(p_id uuid)
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$ delete from public.answers a where a.id = p_id and a.author_id = (select auth.uid()) $$;

comment on function public.list_courses() is 'Yayındaki dersler (en az bir bölümü olanlar) ve üyenin ilerlemesi.';
comment on function public.get_course(text) is 'Ders ayrıntısı: bölümlerin metni ve video bağlantıları.';
comment on function public.list_webinars(integer) is 'Yaklaşan canlı seminerler; join_url yalnızca kayıtlı üyeye döner.';
comment on function public.list_questions(public.question_topic, integer, integer) is 'Uzmana sorulan sorular (yeniden eskiye).';
comment on function public.answer_question(uuid, text) is 'Yanıt ekler; doğrulanmış hekim / uzman yanıtı rozetlidir ve üstte gösterilir.';

-- ── Seminer hatırlatması ───────────────────────────────────────────────────
create or replace function private.send_webinar_reminders()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  r record;
  v_sent integer := 0;
begin
  for r in
    select w.id, w.title, w.starts_at, g.user_id from public.webinars w join public.webinar_registrations g on g.webinar_id = w.id
    where w.is_published and w.starts_at between now() and now() + interval '65 minutes'
  loop
    if private.notify(r.user_id, 'reminders', 'webinar.soon', 'Seminer başlıyor: ' || r.title, private.fmt_datetime(r.starts_at),
         jsonb_build_object('route', '/egitim-danismanlik', 'webinar_id', r.id), null, 'webinar:' || r.id) is not null then
      v_sent := v_sent + 1;
    end if;
  end loop;
  return jsonb_build_object('sent', v_sent);
end
$$;

select private.lock_tables('public.course_enrollments', 'public.webinar_registrations', 'public.questions', 'public.answers');
select private.expose_rpc(array[
  'public.list_courses()', 'public.get_course(text)', 'public.list_webinars(integer)',
  'public.list_questions(public.question_topic, integer, integer)', 'public.get_question(uuid)'
], p_to_anon => true);
select private.expose_rpc(array[
  'public.set_course_enrollment(uuid, boolean)', 'public.set_lesson_done(uuid, boolean)', 'public.set_webinar_registration(uuid, boolean)',
  'public.ask_question(jsonb)', 'public.answer_question(uuid, text)', 'public.delete_question(uuid)', 'public.delete_answer(uuid)'
]);
select private.schedule_job('th_education_webinars', '*/10 * * * *', $$select private.run_job('send_webinar_reminders')$$);
