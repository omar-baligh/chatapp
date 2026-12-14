create table public.calls (
  id uuid primary key default gen_random_uuid(),
  caller_id text not null,
  receiver_id text not null default '',
  receiver_ids text[] not null,
  conversation_id text not null,
  group_id text,
  is_group_call boolean not null default false,
  room_name text generated always as ('call_' || id::text) stored unique,
  call_type text not null check (call_type in ('audio', 'video')),
  status text not null default 'ringing'
    check (status in ('ringing', 'accepted', 'rejected', 'ended', 'cancelled', 'missed')),
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  ended_at timestamptz,
  expires_at timestamptz not null,
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  caller_name text not null,
  caller_photo text,
  receiver_name text not null,
  receiver_photo text,
  participants text[] not null,
  accepted_participant_ids text[] not null default '{}',
  declined_participant_ids text[] not null default '{}',
  updated_at timestamptz not null default now(),
  check (caller_id = any(participants)),
  check (receiver_ids <@ participants),
  check (accepted_participant_ids <@ participants),
  check (declined_participant_ids <@ receiver_ids),
  check (
    (is_group_call and group_id is not null and cardinality(receiver_ids) > 0)
    or
    (not is_group_call and group_id is null and receiver_id <> ''
      and cardinality(receiver_ids) = 1 and receiver_ids[1] = receiver_id)
  )
);

create index calls_participants_gin on public.calls using gin (participants);
create index calls_receiver_ids_gin on public.calls using gin (receiver_ids);

alter table public.calls enable row level security;

create or replace function public.is_chatapp_firebase_user()
returns boolean
language sql
stable
set search_path = ''
as $$
  select
    coalesce(auth.jwt()->>'iss' = 'https://securetoken.google.com/chatapp1-a4709', false)
    and coalesce(auth.jwt()->>'aud' = 'chatapp1-a4709', false)
    and nullif(auth.jwt()->>'sub', '') is not null;
$$;

grant execute on function public.is_chatapp_firebase_user() to anon, authenticated;
grant select on public.calls to anon, authenticated;

create policy "Firebase call participants can read calls"
on public.calls
for select
to anon, authenticated
using (
  public.is_chatapp_firebase_user()
  and (auth.jwt()->>'sub') = any(participants)
);

create policy "Firebase users can subscribe to call changes"
on realtime.messages
for select
to anon, authenticated
using (
  public.is_chatapp_firebase_user()
  and (select realtime.topic()) like 'public:calls:%'
);

create or replace function public.accept_call(p_call_id uuid)
returns public.calls
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid text := auth.jwt()->>'sub';
  v_call public.calls;
begin
  if not public.is_chatapp_firebase_user() then
    raise exception 'Firebase authentication required';
  end if;

  update public.calls as c
  set
    status = 'accepted',
    accepted_at = coalesce(c.accepted_at, now()),
    accepted_participant_ids = array_append(c.accepted_participant_ids, v_uid),
    updated_at = now()
  where c.id = p_call_id
    and v_uid = any(c.receiver_ids)
    and not (v_uid = any(c.declined_participant_ids))
    and not (v_uid = any(c.accepted_participant_ids))
    and c.status in ('ringing', 'accepted')
    and (c.status = 'accepted' or c.expires_at > now())
  returning c.* into v_call;

  if not found then
    raise exception 'Call is no longer available to accept';
  end if;
  return v_call;
end;
$$;

create or replace function public.decline_call(p_call_id uuid)
returns public.calls
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid text := auth.jwt()->>'sub';
  v_call public.calls;
begin
  if not public.is_chatapp_firebase_user() then
    raise exception 'Firebase authentication required';
  end if;

  update public.calls as c
  set
    declined_participant_ids = array_append(c.declined_participant_ids, v_uid),
    status = case
      when not c.is_group_call
        or (
          cardinality(c.accepted_participant_ids) = 0
          and cardinality(array_append(c.declined_participant_ids, v_uid))
            = cardinality(c.receiver_ids)
        )
      then 'rejected'
      else c.status
    end,
    ended_at = case
      when not c.is_group_call
        or (
          cardinality(c.accepted_participant_ids) = 0
          and cardinality(array_append(c.declined_participant_ids, v_uid))
            = cardinality(c.receiver_ids)
        )
      then now()
      else c.ended_at
    end,
    updated_at = now()
  where c.id = p_call_id
    and v_uid = any(c.receiver_ids)
    and not (v_uid = any(c.declined_participant_ids))
    and c.status in ('ringing', 'accepted')
    and (c.is_group_call or c.expires_at > now())
  returning c.* into v_call;

  if not found then
    raise exception 'Call is no longer available to decline';
  end if;
  return v_call;
end;
$$;

create or replace function public.cancel_call(p_call_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid text := auth.jwt()->>'sub';
begin
  if not public.is_chatapp_firebase_user() then
    raise exception 'Firebase authentication required';
  end if;

  update public.calls
  set status = 'cancelled', ended_at = now(), updated_at = now()
  where id = p_call_id and caller_id = v_uid and status = 'ringing';

  if not found then
    raise exception 'Call is no longer available to cancel';
  end if;
end;
$$;

create or replace function public.end_call(
  p_call_id uuid,
  p_duration_seconds integer default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid text := auth.jwt()->>'sub';
begin
  if not public.is_chatapp_firebase_user() then
    raise exception 'Firebase authentication required';
  end if;
  if p_duration_seconds is not null and p_duration_seconds < 0 then
    raise exception 'Duration cannot be negative';
  end if;

  update public.calls
  set
    status = 'ended',
    ended_at = now(),
    updated_at = now(),
    duration_seconds = coalesce(p_duration_seconds, duration_seconds)
  where id = p_call_id
    and status in ('ringing', 'accepted')
    and v_uid = any(participants)
    and (not is_group_call or caller_id = v_uid);

  if not found then
    if exists (
      select 1
      from public.calls
      where id = p_call_id
        and v_uid = any(participants)
        and (not is_group_call or caller_id = v_uid)
        and status in ('ended', 'rejected', 'cancelled', 'missed')
    ) then
      return;
    end if;
    raise exception 'Call is no longer available to end';
  end if;
end;
$$;

create or replace function public.mark_call_missed(p_call_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid text := auth.jwt()->>'sub';
begin
  if not public.is_chatapp_firebase_user() then
    raise exception 'Firebase authentication required';
  end if;

  update public.calls
  set status = 'missed', ended_at = now(), updated_at = now()
  where id = p_call_id
    and status = 'ringing'
    and expires_at <= now()
    and v_uid = any(participants);
end;
$$;

revoke all on function public.accept_call(uuid) from public;
revoke all on function public.decline_call(uuid) from public;
revoke all on function public.cancel_call(uuid) from public;
revoke all on function public.end_call(uuid, integer) from public;
revoke all on function public.mark_call_missed(uuid) from public;
grant execute on function public.accept_call(uuid) to anon, authenticated;
grant execute on function public.decline_call(uuid) to anon, authenticated;
grant execute on function public.cancel_call(uuid) to anon, authenticated;
grant execute on function public.end_call(uuid, integer) to anon, authenticated;
grant execute on function public.mark_call_missed(uuid) to anon, authenticated;

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'calls'
  ) then
    alter publication supabase_realtime add table public.calls;
  end if;
end;
$$;
