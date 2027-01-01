create table public.fb3d2y_remote_print_jobs (
  id uuid primary key default gen_random_uuid(),
  empresa_id integer not null references public.empresas(id) on delete cascade,
  pedido_id integer not null references public.pedidos(id) on delete cascade,
  requested_by uuid not null default auth.uid(),
  status text not null default 'queued' check (status in ('queued','processing','sent','failed','expired','unconfirmed')),
  requested_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '30 minutes'),
  claimed_at timestamptz,
  finished_at timestamptz
);
create unique index fb3d2y_one_pending_print on public.fb3d2y_remote_print_jobs(empresa_id,pedido_id) where status in ('queued','processing');
create index fb3d2y_print_jobs_pending on public.fb3d2y_remote_print_jobs(empresa_id,status,requested_at);
create index fb3d2y_print_jobs_order on public.fb3d2y_remote_print_jobs(pedido_id);
alter table public.fb3d2y_remote_print_jobs enable row level security;
revoke all on public.fb3d2y_remote_print_jobs from public,anon,authenticated;
grant select on public.fb3d2y_remote_print_jobs to authenticated;
grant insert(empresa_id,pedido_id) on public.fb3d2y_remote_print_jobs to authenticated;
grant update(status) on public.fb3d2y_remote_print_jobs to authenticated;
create policy remote_print_read on public.fb3d2y_remote_print_jobs for select to authenticated using (
 public.menuhub_user_can_access_empresa(empresa_id) and public.menuhub_user_has_access()
);
create policy remote_print_request on public.fb3d2y_remote_print_jobs for insert to authenticated with check (
 requested_by=(select auth.uid()) and status='queued' and public.menuhub_user_can_access_empresa(empresa_id) and public.menuhub_user_has_access()
 and exists(select 1 from public.pedidos p where p.id=pedido_id and p.empresa_id=fb3d2y_remote_print_jobs.empresa_id)
);
create policy remote_print_transition on public.fb3d2y_remote_print_jobs for update to authenticated using (
 public.menuhub_user_can_access_empresa(empresa_id) and public.menuhub_user_has_access() and status in ('queued','processing')
) with check (public.menuhub_user_can_access_empresa(empresa_id) and public.menuhub_user_has_access());
create or replace function public.fb3d2y_remote_print_transition() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if old.status='queued' and new.status='processing' and old.expires_at>now() then
  new.claimed_at=now();
 elsif old.status='queued' and new.status='expired' and old.expires_at<=now() then
  new.finished_at=now();
 elsif old.status='processing' and new.status in ('sent','failed','unconfirmed') then
  new.finished_at=now();
 else
  raise exception 'Transição de impressão inválida ou expirada';
 end if;
 return new;
end;
$$;
revoke all on function public.fb3d2y_remote_print_transition() from public,anon,authenticated;
create trigger fb3d2y_remote_print_transition before update on public.fb3d2y_remote_print_jobs for each row execute function public.fb3d2y_remote_print_transition();
