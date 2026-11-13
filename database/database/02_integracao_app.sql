-- ================================================================
-- AutoFix Pro | Complemento para a integração com o app Flutter
-- Execute DEPOIS de 01_AutoFix_Pro_Supabase.sql (Supabase > SQL Editor).
-- Pode ser executado mais de uma vez.
-- ================================================================

-- 1) PERFIL "client" E CADASTRO SEGURO ------------------------------
-- No esquema original todo novo usuário virava 'technician' (equipe).
-- Agora quem se cadastra pelo app vira 'client', sem acesso à equipe.
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('admin','technician','client'));
alter table public.profiles alter column role set default 'client';

create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles(id, full_name, role)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), nullif(split_part(coalesce(new.email,'usuario'),'@',1),''), 'Usuário'),
    'client'
  ) on conflict (id) do nothing;
  return new;
end;
$$;

-- 2) VÍNCULO CLIENTE <-> CONTA DE LOGIN -----------------------------
alter table public.clients add column if not exists user_id uuid references auth.users(id) on delete set null;
create unique index if not exists idx_clients_user_id on public.clients(user_id) where user_id is not null;

-- 3) ORÇAMENTO RECUSADO ---------------------------------------------
alter table public.service_orders add column if not exists quote_declined boolean not null default false;
alter table public.service_orders add column if not exists quote_decline_reason text;

-- Quando o total muda (peça/mão de obra), a recusa anterior deixa de valer.
-- O nome do gatilho vem depois de trg_prepare_service_order na ordem alfabética.
create or replace function public.reset_quote_declined()
returns trigger language plpgsql as $$
begin
  if new.total_amount is distinct from old.total_amount then
    new.quote_declined := false;
    new.quote_decline_reason := null;
  end if;
  return new;
end;
$$;
drop trigger if exists trg_reset_quote_declined on public.service_orders;
create trigger trg_reset_quote_declined before update on public.service_orders
for each row execute function public.reset_quote_declined();

-- 4) CHAT E ACOMPANHAMENTO DA OS ------------------------------------
create table if not exists public.order_messages (
  id uuid primary key default gen_random_uuid(),
  service_order_id uuid not null references public.service_orders(id) on delete cascade,
  sender_id uuid references auth.users(id) on delete set null,
  sender_name text not null,
  sender_role text not null check (sender_role in ('staff','client')),
  message text not null check (length(trim(message)) > 0),
  sent_at timestamptz not null default now()
);
create table if not exists public.order_updates (
  id uuid primary key default gen_random_uuid(),
  service_order_id uuid not null references public.service_orders(id) on delete cascade,
  title text not null,
  description text not null default '',
  actor text not null default 'Sistema',
  created_at timestamptz not null default now()
);
create index if not exists idx_order_messages_order on public.order_messages(service_order_id, sent_at);
create index if not exists idx_order_updates_order on public.order_updates(service_order_id, created_at);

-- 5) FUNÇÕES AUXILIARES DE ACESSO DO CLIENTE ------------------------
create or replace function public.current_client_id()
returns uuid language sql stable security definer set search_path = public as $$
  select c.id from public.clients c where c.user_id = auth.uid() limit 1;
$$;

create or replace function public.client_owns_order(p_order_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.service_orders o
    join public.vehicles v on v.id = o.vehicle_id
    where o.id = p_order_id and v.client_id = public.current_client_id()
  );
$$;

-- 6) RLS ------------------------------------------------------------
alter table public.order_messages enable row level security;
alter table public.order_updates enable row level security;

drop policy if exists clients_self_select on public.clients;
create policy clients_self_select on public.clients for select to authenticated
using (user_id = auth.uid());

drop policy if exists vehicles_client_select on public.vehicles;
create policy vehicles_client_select on public.vehicles for select to authenticated
using (client_id = public.current_client_id());

drop policy if exists orders_client_select on public.service_orders;
create policy orders_client_select on public.service_orders for select to authenticated
using (public.client_owns_order(id));

drop policy if exists order_items_client_select on public.service_order_items;
create policy order_items_client_select on public.service_order_items for select to authenticated
using (public.client_owns_order(service_order_id));

drop policy if exists payments_client_select on public.payments;
create policy payments_client_select on public.payments for select to authenticated
using (public.client_owns_order(service_order_id));

drop policy if exists messages_staff_all on public.order_messages;
create policy messages_staff_all on public.order_messages for all to authenticated
using (public.is_staff()) with check (public.is_staff() and sender_id = auth.uid());
drop policy if exists messages_client_select on public.order_messages;
create policy messages_client_select on public.order_messages for select to authenticated
using (public.client_owns_order(service_order_id));
drop policy if exists messages_client_insert on public.order_messages;
create policy messages_client_insert on public.order_messages for insert to authenticated
with check (sender_role = 'client' and sender_id = auth.uid() and public.client_owns_order(service_order_id));

drop policy if exists updates_staff_all on public.order_updates;
create policy updates_staff_all on public.order_updates for all to authenticated
using (public.is_staff()) with check (public.is_staff());
drop policy if exists updates_client_select on public.order_updates;
create policy updates_client_select on public.order_updates for select to authenticated
using (public.client_owns_order(service_order_id));

grant select, insert on public.order_messages, public.order_updates to authenticated;

-- 7) FUNÇÕES (RPC) CHAMADAS PELO APP --------------------------------
-- Vincula a conta logada ao cadastro de cliente com o mesmo e-mail (só e-mail confirmado).
create or replace function public.claim_client_account()
returns uuid language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_email text; v_client uuid;
begin
  if v_uid is null then raise exception 'Sessão inválida.'; end if;
  if public.is_staff() then return null; end if;
  select c.id into v_client from public.clients c where c.user_id = v_uid limit 1;
  if v_client is not null then return v_client; end if;
  select u.email into v_email from auth.users u where u.id = v_uid and u.email_confirmed_at is not null;
  if v_email is null then return null; end if;
  update public.clients set user_id = v_uid
   where id = (select c.id from public.clients c
               where lower(trim(c.email)) = lower(trim(v_email)) and c.user_id is null
               order by c.created_at limit 1)
  returning id into v_client;
  return v_client;
end;
$$;

create or replace function public.client_create_request(p_vehicle_id uuid, p_defect text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_client uuid := public.current_client_id(); v_order uuid; v_name text;
begin
  if v_client is null then raise exception 'Sua conta não está vinculada a um cliente.'; end if;
  if trim(coalesce(p_defect,'')) = '' then raise exception 'Informe o defeito relatado.'; end if;
  if not exists (select 1 from public.vehicles where id = p_vehicle_id and client_id = v_client) then
    raise exception 'Selecione um veículo cadastrado na sua conta.';
  end if;
  select name into v_name from public.clients where id = v_client;
  insert into public.service_orders(vehicle_id, reported_defect, created_by)
  values (p_vehicle_id, trim(p_defect), auth.uid()) returning id into v_order;
  insert into public.order_updates(service_order_id, title, description, actor)
  values (v_order, 'Solicitação enviada', 'O cliente enviou uma solicitação e aguarda a avaliação da oficina.', 'Cliente');
  insert into public.order_messages(service_order_id, sender_id, sender_name, sender_role, message)
  values (v_order, auth.uid(), v_name, 'client', 'Olá! Abri esta solicitação: ' || trim(p_defect));
  return v_order;
end;
$$;

create or replace function public.client_approve_quote(p_order_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_order public.service_orders%rowtype;
begin
  if not public.client_owns_order(p_order_id) then raise exception 'Ordem de serviço não encontrada.'; end if;
  select * into v_order from public.service_orders where id = p_order_id for update;
  if v_order.status <> 'Aguardando aprovação' then raise exception 'A OS não está aguardando aprovação.'; end if;
  if v_order.total_amount <= 0 then raise exception 'A oficina ainda não enviou um orçamento com valor.'; end if;
  if v_order.quote_declined then raise exception 'O orçamento foi recusado e precisa ser revisado pela oficina.'; end if;
  update public.service_orders
     set quote_approved_at = now(), approved_total = v_order.total_amount, status = 'Em execução'
   where id = p_order_id;
  insert into public.order_updates(service_order_id, title, description, actor)
  values (p_order_id, 'Orçamento aprovado',
          'O cliente aprovou o valor de R$ ' || replace(to_char(v_order.total_amount, 'FM999999990.00'), '.', ',') || ' e o serviço pode começar.',
          'Cliente');
end;
$$;

create or replace function public.client_decline_quote(p_order_id uuid, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare v_order public.service_orders%rowtype; v_name text;
begin
  if not public.client_owns_order(p_order_id) then raise exception 'Ordem de serviço não encontrada.'; end if;
  if trim(coalesce(p_reason,'')) = '' then raise exception 'Informe o motivo da recusa ou converse com a oficina.'; end if;
  select * into v_order from public.service_orders where id = p_order_id for update;
  if v_order.status <> 'Aguardando aprovação' then raise exception 'Esta ordem não está aguardando aprovação.'; end if;
  if v_order.total_amount <= 0 then raise exception 'A oficina ainda não enviou um orçamento com valor.'; end if;
  select name into v_name from public.clients where id = public.current_client_id();
  update public.service_orders set quote_declined = true, quote_decline_reason = trim(p_reason) where id = p_order_id;
  insert into public.order_updates(service_order_id, title, description, actor)
  values (p_order_id, 'Orçamento recusado', 'O cliente recusou o orçamento: ' || trim(p_reason), 'Cliente');
  insert into public.order_messages(service_order_id, sender_id, sender_name, sender_role, message)
  values (p_order_id, auth.uid(), v_name, 'client', 'Não aprovei o orçamento. Motivo: ' || trim(p_reason));
end;
$$;

-- Ajuste manual de estoque, atômico (equipe).
create or replace function public.adjust_part_stock(p_part_id uuid, p_delta integer)
returns void language plpgsql set search_path = public as $$
begin
  if not public.is_staff() then raise exception 'Sem permissão para ajustar o estoque.'; end if;
  if not exists (select 1 from public.parts where id = p_part_id) then raise exception 'Peça não encontrada.'; end if;
  update public.parts set stock_quantity = stock_quantity + p_delta
   where id = p_part_id and stock_quantity + p_delta >= 0;
  if not found then raise exception 'O estoque não pode ficar negativo.'; end if;
end;
$$;

revoke execute on function public.claim_client_account() from public, anon;
revoke execute on function public.client_create_request(uuid, text) from public, anon;
revoke execute on function public.client_approve_quote(uuid) from public, anon;
revoke execute on function public.client_decline_quote(uuid, text) from public, anon;
revoke execute on function public.adjust_part_stock(uuid, integer) from public, anon;
revoke execute on function public.current_client_id() from public, anon;
revoke execute on function public.client_owns_order(uuid) from public, anon;
revoke execute on function public.reset_quote_declined() from public, anon, authenticated;
grant execute on function public.claim_client_account() to authenticated;
grant execute on function public.client_create_request(uuid, text) to authenticated;
grant execute on function public.client_approve_quote(uuid) to authenticated;
grant execute on function public.client_decline_quote(uuid, text) to authenticated;
grant execute on function public.adjust_part_stock(uuid, integer) to authenticated;
grant execute on function public.current_client_id() to authenticated;
grant execute on function public.client_owns_order(uuid) to authenticated;

-- 8) TEMPO REAL (chat e andamento) ----------------------------------
do $$
declare t text;
begin
  foreach t in array array['order_messages','order_updates','service_orders'] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', t);
    exception when duplicate_object or undefined_object then null;
    end;
  end loop;
end $$;

-- 9) PRIMEIRO ADMINISTRADOR -----------------------------------------
-- Crie o usuário em Authentication > Users e rode (troque o e-mail):
--   update public.profiles set role = 'admin'
--    where id = (select id from auth.users where email = 'SEU_EMAIL@exemplo.com');
-- Contas criadas ANTES deste script continuam como 'technician' (equipe).
-- Confira com:  select p.full_name, p.role, u.email from public.profiles p join auth.users u on u.id = p.id;
