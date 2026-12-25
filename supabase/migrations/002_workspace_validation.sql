-- Apply after 001. Retains compatibility with v1 backups.
-- Restrict total JSON size, profile/record structure and revision transitions.
alter table public.workspace_backups add constraint workspace_payload_structure check (
  coalesce(jsonb_typeof(payload->'profile') = 'object',false)
  and coalesce(jsonb_typeof(payload->'records') = 'object',false)
  and coalesce(jsonb_typeof(payload->'records'->'accounts') = 'array',false)
  and coalesce(jsonb_typeof(payload->'records'->'categories') = 'array',false)
  and coalesce(jsonb_typeof(payload->'records'->'transactions') = 'array',false)
  and coalesce(jsonb_typeof(payload->'records'->'budgets') = 'array',false)
  and coalesce(jsonb_typeof(payload->'records'->'goals') = 'array',false)
  and coalesce(jsonb_typeof(payload->'records'->'contributions') = 'array',false)
  and coalesce(jsonb_typeof(payload->'records'->'bills') = 'array',false)
  and coalesce(jsonb_typeof(payload->'records'->'payments') = 'array',false)
  and octet_length(payload::text) <= 20971520
);
-- Keep row-level ownership enforced by existing RLS policies.
-- A non-conforming revision change is rejected even for direct API calls.
create or replace function public.check_workspace_revision()
returns trigger language plpgsql security invoker set search_path=public as $$
begin
  if tg_op='INSERT' then
    if new.revision <> 1 then raise exception 'Initial revision must be 1'; end if;
  else
    if new.owner<>old.owner or new.revision<>old.revision+1 then
      raise exception 'Invalid workspace revision transition';
    end if;
  end if;
  return new;
end;
$$;
create trigger workspace_revision_guard before insert or update on public.workspace_backups
for each row execute function public.check_workspace_revision();
