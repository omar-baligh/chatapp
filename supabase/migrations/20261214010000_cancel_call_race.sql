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
  set
    status = case when status = 'accepted' then 'ended' else 'cancelled' end,
    ended_at = now(),
    updated_at = now()
  where id = p_call_id
    and caller_id = v_uid
    and status in ('ringing', 'accepted');

  if not found then
    if exists (
      select 1
      from public.calls
      where id = p_call_id
        and caller_id = v_uid
        and status in ('cancelled', 'rejected', 'ended', 'missed')
    ) then
      return;
    end if;
    raise exception 'Call is no longer available to cancel';
  end if;
end;
$$;
