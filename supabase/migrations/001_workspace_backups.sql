-- Explicit, revision-guarded per-user cloud backup. No service-role key in app.
create table public.workspace_backups (
 owner uuid primary key references auth.users(id) on delete cascade,
 revision bigint not null check (revision > 0),
 payload jsonb not null check (jsonb_typeof(payload)='object' and payload->>'version'='1'),
 updated_at timestamptz not null default now()
);
alter table public.workspace_backups enable row level security;
create policy own_select on public.workspace_backups for select to authenticated using (auth.uid()=owner);
create policy own_insert on public.workspace_backups for insert to authenticated with check (auth.uid()=owner);
create policy own_update on public.workspace_backups for update to authenticated using (auth.uid()=owner) with check (auth.uid()=owner);
create or replace function public.save_workspace(expected_revision bigint,new_payload jsonb)
returns bigint language plpgsql security invoker set search_path=public as $$
declare result bigint;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if expected_revision=0 then
   insert into workspace_backups(owner,revision,payload) values(auth.uid(),1,new_payload)
    on conflict(owner) do nothing returning revision into result;
 else
   update workspace_backups set revision=revision+1,payload=new_payload,updated_at=now()
     where owner=auth.uid() and revision=expected_revision returning revision into result;
 end if;
 if result is null then raise exception 'Cloud revision conflict; refresh before retrying'; end if;
 return result;
end; $$;
revoke execute on function public.save_workspace(bigint,jsonb) from public,anon;
grant execute on function public.save_workspace(bigint,jsonb) to authenticated;
