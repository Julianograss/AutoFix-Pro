-- ================================================================
-- AutoFix Pro | Esquema inicial para Supabase (PostgreSQL)
-- Execute no Supabase Dashboard > SQL Editor.
-- O aplicativo Flutter ainda precisa ser conectado ao Supabase.
-- ================================================================

-- PERFIS/AUTENTICACAO ------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default 'Usuário',
  role text not null default 'technician' check (role in ('admin','technician')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles(id, full_name, role)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), nullif(split_part(coalesce(new.email,'usuario'),'@',1),''), 'Usuário'),
    'technician'
  ) on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created_autofix on auth.users;
create trigger on_auth_user_created_autofix after insert on auth.users
for each row execute function public.handle_new_auth_user();

create or replace function public.current_user_role()
returns text language sql stable security definer set search_path = public as $$
  select p.role from public.profiles p where p.id = auth.uid() and p.active = true limit 1;
$$;
create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(public.current_user_role() in ('admin','technician'), false);
$$;
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(public.current_user_role() = 'admin', false);
$$;

-- TABELAS ------------------------------------------------------------
create sequence if not exists public.service_order_protocol_seq;
create or replace function public.generate_service_order_protocol()
returns text language plpgsql volatile security definer set search_path = public as $$
begin
  return 'OS-' || to_char(current_date,'YYYY') || '-' || lpad(nextval('public.service_order_protocol_seq')::text,6,'0');
end;
$$;

create table if not exists public.clients (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text not null,
  email text,
  cpf text,
  address text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.clients add column if not exists updated_at timestamptz not null default now();

create table if not exists public.vehicles (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete restrict,
  plate text not null unique,
  brand text not null,
  model text not null,
  vehicle_year integer not null check (vehicle_year >= 1900),
  kilometers integer not null default 0 check (kilometers >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.vehicles add column if not exists updated_at timestamptz not null default now();

create table if not exists public.parts (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  sku text not null unique,
  cost_price numeric(12,2) not null default 0 check (cost_price >= 0),
  sale_price numeric(12,2) not null default 0 check (sale_price >= 0),
  stock_quantity integer not null default 0 check (stock_quantity >= 0),
  minimum_stock integer not null default 0 check (minimum_stock >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.parts add column if not exists is_active boolean not null default true;
alter table public.parts add column if not exists updated_at timestamptz not null default now();

create table if not exists public.service_orders (
  id uuid primary key default gen_random_uuid(),
  protocol text not null unique default public.generate_service_order_protocol(),
  vehicle_id uuid not null references public.vehicles(id) on delete restrict,
  technician_id uuid references public.profiles(id) on delete set null,
  created_by uuid references public.profiles(id) on delete set null,
  status text not null default 'Aguardando aprovação'
    check (status in ('Aguardando aprovação','Em execução','Aguardando peças','Pronta para entrega','Concluída / entregue','Cancelada')),
  reported_defect text not null,
  technical_report text,
  opened_at timestamptz not null default now(),
  labor_subtotal numeric(12,2) not null default 0 check (labor_subtotal >= 0),
  parts_subtotal numeric(12,2) not null default 0 check (parts_subtotal >= 0),
  total_amount numeric(12,2) not null default 0 check (total_amount >= 0),
  approved_total numeric(12,2),
  quote_approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.service_orders add column if not exists technician_id uuid references public.profiles(id) on delete set null;
alter table public.service_orders add column if not exists created_by uuid references public.profiles(id) on delete set null;
alter table public.service_orders add column if not exists updated_at timestamptz not null default now();
alter table public.service_orders alter column protocol set default public.generate_service_order_protocol();

create table if not exists public.service_order_items (
  id uuid primary key default gen_random_uuid(),
  service_order_id uuid not null references public.service_orders(id) on delete restrict,
  part_id uuid not null references public.parts(id) on delete restrict,
  part_name_snapshot text not null,
  quantity integer not null check (quantity > 0),
  unit_price numeric(12,2) not null check (unit_price >= 0),
  approved boolean not null default false,
  stock_returned boolean not null default false,
  subtotal numeric(12,2) generated always as (quantity * unit_price) stored,
  created_at timestamptz not null default now()
);
alter table public.service_order_items add column if not exists stock_returned boolean not null default false;

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  service_order_id uuid not null references public.service_orders(id) on delete restrict,
  amount numeric(12,2) not null check (amount > 0),
  payment_method text not null default 'Outro',
  paid_at timestamptz not null default now(),
  notes text
);

create table if not exists public.order_status_history (
  id uuid primary key default gen_random_uuid(),
  service_order_id uuid not null references public.service_orders(id) on delete restrict,
  previous_status text,
  new_status text not null,
  changed_by uuid references public.profiles(id) on delete set null,
  notes text,
  changed_at timestamptz not null default now()
);

create index if not exists idx_vehicles_client_id on public.vehicles(client_id);
create index if not exists idx_orders_vehicle_id on public.service_orders(vehicle_id);
create index if not exists idx_orders_status on public.service_orders(status);
create index if not exists idx_orders_opened_at on public.service_orders(opened_at desc);
create index if not exists idx_order_items_order_id on public.service_order_items(service_order_id);
create index if not exists idx_order_items_part_id on public.service_order_items(part_id);
create index if not exists idx_payments_order_id on public.payments(service_order_id);
create index if not exists idx_history_order_id on public.order_status_history(service_order_id, changed_at desc);

-- Normaliza placa e SKU.
create or replace function public.normalize_vehicle_plate()
returns trigger language plpgsql as $$
begin
  new.plate := upper(regexp_replace(trim(new.plate), '[^A-Za-z0-9]', '', 'g'));
  if new.plate = '' then raise exception 'Informe uma placa válida.'; end if;
  return new;
end;
$$;
drop trigger if exists trg_normalize_vehicle_plate on public.vehicles;
create trigger trg_normalize_vehicle_plate before insert or update of plate on public.vehicles
for each row execute function public.normalize_vehicle_plate();

create or replace function public.normalize_part_sku()
returns trigger language plpgsql as $$
begin
  new.sku := upper(trim(new.sku));
  if new.sku = '' then raise exception 'Informe um SKU válido.'; end if;
  return new;
end;
$$;
drop trigger if exists trg_normalize_part_sku on public.parts;
create trigger trg_normalize_part_sku before insert or update of sku on public.parts
for each row execute function public.normalize_part_sku();

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end;
$$;

-- REGRA 1: BAIXA DE ESTOQUE -----------------------------------------
create or replace function public.debit_stock_for_order_item()
returns trigger language plpgsql as $$
declare v_status text; v_name text; v_sale_price numeric(12,2);
begin
  select status into v_status from public.service_orders where id = new.service_order_id for update;
  if not found then raise exception 'Ordem de serviço não encontrada.'; end if;
  if v_status in ('Concluída / entregue','Cancelada') then raise exception 'Não é possível adicionar peças a uma OS encerrada.'; end if;

  update public.parts p set stock_quantity = p.stock_quantity - new.quantity
   where p.id = new.part_id and p.is_active = true and p.stock_quantity >= new.quantity
   returning p.name, p.sale_price into v_name, v_sale_price;
  if not found then raise exception 'Estoque insuficiente ou peça inativa.'; end if;

  new.part_name_snapshot := v_name;
  new.unit_price := v_sale_price;
  new.stock_returned := false;
  return new;
end;
$$;

create or replace function public.update_stock_for_order_item()
returns trigger language plpgsql as $$
declare v_status text; v_name text; v_sale_price numeric(12,2);
begin
  if new.service_order_id is distinct from old.service_order_id then
    raise exception 'Não é permitido transferir um item entre ordens de serviço.';
  end if;
  if old.stock_returned then raise exception 'O estoque deste item já foi devolvido; ele não pode ser alterado.'; end if;
  select status into v_status from public.service_orders where id = old.service_order_id for update;
  if v_status in ('Concluída / entregue','Cancelada') then raise exception 'Não é possível alterar peças de uma OS encerrada.'; end if;

  update public.parts set stock_quantity = stock_quantity + old.quantity where id = old.part_id;
  update public.parts p set stock_quantity = p.stock_quantity - new.quantity
   where p.id = new.part_id and p.is_active = true and p.stock_quantity >= new.quantity
   returning p.name, p.sale_price into v_name, v_sale_price;
  if not found then raise exception 'Estoque insuficiente ou peça inativa.'; end if;
  if new.part_id is distinct from old.part_id then
    new.part_name_snapshot := v_name;
    new.unit_price := v_sale_price;
  end if;
  new.stock_returned := false;
  return new;
end;
$$;

create or replace function public.restore_stock_when_item_deleted()
returns trigger language plpgsql as $$
declare v_status text;
begin
  select status into v_status from public.service_orders where id = old.service_order_id for update;
  if v_status in ('Concluída / entregue','Cancelada') then raise exception 'Não é possível remover peças de uma OS encerrada.'; end if;
  if not old.stock_returned then
    update public.parts set stock_quantity = stock_quantity + old.quantity where id = old.part_id;
  end if;
  return old;
end;
$$;

drop trigger if exists trg_debit_part_stock on public.service_order_items;
drop trigger if exists trg_restore_part_stock on public.service_order_items;
drop trigger if exists trg_update_stock_for_order_item on public.service_order_items;
drop trigger if exists trg_debit_stock_for_order_item on public.service_order_items;
drop trigger if exists trg_delete_stock_for_order_item on public.service_order_items;
create trigger trg_debit_stock_for_order_item before insert on public.service_order_items
for each row execute function public.debit_stock_for_order_item();
create trigger trg_update_stock_for_order_item before update of service_order_id, part_id, quantity on public.service_order_items
for each row execute function public.update_stock_for_order_item();
create trigger trg_delete_stock_for_order_item before delete on public.service_order_items
for each row execute function public.restore_stock_when_item_deleted();

-- REGRA 2/3: CÁLCULO, APROVAÇÃO E STATUS DA OS ----------------------
create or replace function public.prepare_service_order()
returns trigger language plpgsql as $$
declare
  v_parts_total numeric(12,2);
  v_paid_total numeric(12,2);
  v_has_unapproved_items boolean;
  v_total_changed boolean := false;
  v_quote_invalidated boolean := false;
begin
  select coalesce(sum(i.subtotal), 0)::numeric(12,2) into v_parts_total
  from public.service_order_items i where i.service_order_id = new.id;
  if new.labor_subtotal < 0 then raise exception 'O valor da mão de obra não pode ser negativo.'; end if;
  new.parts_subtotal := v_parts_total;
  new.total_amount := new.labor_subtotal + v_parts_total;

  if tg_op = 'INSERT' then
    if new.status <> 'Aguardando aprovação' then raise exception 'Uma nova OS deve iniciar em Aguardando aprovação.'; end if;
    if new.quote_approved_at is not null or new.approved_total is not null then
      raise exception 'A aprovação do orçamento deve ocorrer após a criação da OS.';
    end if;
    return new;
  end if;

  v_total_changed := new.total_amount is distinct from old.total_amount;
  if old.status in ('Concluída / entregue','Cancelada') then
    if new.status is distinct from old.status then raise exception 'Não é permitido alterar o status de uma OS encerrada.'; end if;
    if v_total_changed then raise exception 'Não é permitido alterar o valor de uma OS encerrada.'; end if;
  end if;

  if v_total_changed then
    select coalesce(sum(p.amount),0)::numeric(12,2) into v_paid_total
    from public.payments p where p.service_order_id = new.id;
    if v_paid_total > new.total_amount then raise exception 'O novo total não pode ser menor que os pagamentos já registrados.'; end if;
    if new.quote_approved_at is null or new.approved_total is distinct from new.total_amount then
      v_quote_invalidated := old.quote_approved_at is not null;
      new.quote_approved_at := null;
      new.approved_total := null;
      if new.status in ('Em execução','Aguardando peças','Pronta para entrega') then new.status := 'Aguardando aprovação'; end if;
      update public.service_order_items set approved = false where service_order_id = new.id and approved = true;
    end if;
  end if;

  if new.quote_approved_at is not null and new.approved_total is distinct from new.total_amount then
    raise exception 'O valor aprovado deve ser exatamente igual ao total atual da OS.';
  end if;

  if new.status is distinct from old.status then
    if new.status = 'Em execução' then
      if new.quote_approved_at is null or new.approved_total is distinct from new.total_amount then
        raise exception 'A OS só pode entrar em execução após aprovação do total exato.';
      end if;
      if old.status not in ('Aguardando aprovação','Aguardando peças','Pronta para entrega') then
        raise exception 'Transição de status inválida para Em execução.';
      end if;
    elsif new.status = 'Aguardando peças' then
      if old.status <> 'Em execução' then raise exception 'Somente uma OS em execução pode aguardar peças.'; end if;
    elsif new.status = 'Pronta para entrega' then
      if old.status not in ('Em execução','Aguardando peças') then raise exception 'A OS precisa estar em execução ou aguardando peças.'; end if;
      if new.quote_approved_at is null or new.approved_total is distinct from new.total_amount then raise exception 'Aprove o orçamento antes de marcar a OS como pronta.'; end if;
      select exists(select 1 from public.service_order_items i where i.service_order_id = new.id and i.approved = false) into v_has_unapproved_items;
      if v_has_unapproved_items then raise exception 'Existem peças sem aprovação no orçamento.'; end if;
    elsif new.status = 'Concluída / entregue' then
      if old.status <> 'Pronta para entrega' then raise exception 'A OS deve estar Pronta para entrega antes da conclusão.'; end if;
      if new.quote_approved_at is null or new.approved_total is distinct from new.total_amount then raise exception 'Não é possível concluir uma OS sem orçamento aprovado.'; end if;
      select exists(select 1 from public.service_order_items i where i.service_order_id = new.id and i.approved = false) into v_has_unapproved_items;
      if v_has_unapproved_items then raise exception 'Não é possível concluir uma OS com peças não aprovadas.'; end if;
      select coalesce(sum(p.amount),0)::numeric(12,2) into v_paid_total from public.payments p where p.service_order_id = new.id;
      if v_paid_total < new.total_amount then raise exception 'Não é possível concluir a OS com pagamento pendente.'; end if;
    elsif new.status = 'Cancelada' then
      null; -- O gatilho de cancelamento devolve as peças ao estoque.
    elsif new.status = 'Aguardando aprovação' then
      if not v_quote_invalidated then raise exception 'A volta para Aguardando aprovação só ocorre quando o orçamento aprovado é alterado.'; end if;
    else
      raise exception 'Transição de status não reconhecida.';
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.recalculate_service_order_total()
returns trigger language plpgsql as $$
declare v_order_id uuid;
begin
  if tg_op = 'DELETE' then v_order_id := old.service_order_id; else v_order_id := new.service_order_id; end if;
  update public.service_orders set parts_subtotal = coalesce((
    select sum(i.subtotal) from public.service_order_items i where i.service_order_id = v_order_id
  ),0) where id = v_order_id;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

drop trigger if exists trg_recalculate_order_total on public.service_order_items;
drop trigger if exists trg_recalculate_order_total_insert on public.service_order_items;
drop trigger if exists trg_recalculate_order_total_update on public.service_order_items;
drop trigger if exists trg_recalculate_order_total_delete on public.service_order_items;
create trigger trg_recalculate_order_total_insert after insert on public.service_order_items
for each row execute function public.recalculate_service_order_total();
create trigger trg_recalculate_order_total_update after update of part_id, quantity, unit_price on public.service_order_items
for each row execute function public.recalculate_service_order_total();
create trigger trg_recalculate_order_total_delete after delete on public.service_order_items
for each row execute function public.recalculate_service_order_total();

drop trigger if exists trg_validate_order_transition on public.service_orders;
drop trigger if exists trg_prepare_service_order on public.service_orders;
create trigger trg_prepare_service_order before insert or update on public.service_orders
for each row execute function public.prepare_service_order();

create or replace function public.approve_order_items_after_quote()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.quote_approved_at is not null and new.quote_approved_at is distinct from old.quote_approved_at
     and new.approved_total = new.total_amount then
    update public.service_order_items set approved = true where service_order_id = new.id;
  end if;
  return new;
end;
$$;
drop trigger if exists trg_approve_order_items_after_quote on public.service_orders;
create trigger trg_approve_order_items_after_quote after update of quote_approved_at on public.service_orders
for each row execute function public.approve_order_items_after_quote();

-- PAGAMENTOS ---------------------------------------------------------
create or replace function public.validate_order_payment()
returns trigger language plpgsql as $$
declare v_status text; v_total numeric(12,2); v_approved_total numeric(12,2); v_quote_approved_at timestamptz; v_paid_total numeric(12,2);
begin
  if tg_op = 'UPDATE' and new.service_order_id is distinct from old.service_order_id then
    raise exception 'Não é permitido transferir um pagamento para outra OS.';
  end if;
  select status,total_amount,approved_total,quote_approved_at into v_status,v_total,v_approved_total,v_quote_approved_at
  from public.service_orders where id = new.service_order_id for update;
  if not found then raise exception 'Ordem de serviço não encontrada.'; end if;
  if v_status in ('Concluída / entregue','Cancelada') then raise exception 'Não é possível registrar/alterar pagamentos de uma OS encerrada.'; end if;
  if v_quote_approved_at is null or v_approved_total is distinct from v_total then raise exception 'Aprove o orçamento antes de registrar pagamentos.'; end if;
  if tg_op = 'UPDATE' then
    select coalesce(sum(p.amount),0)::numeric(12,2) into v_paid_total from public.payments p
    where p.service_order_id = new.service_order_id and p.id <> old.id;
  else
    select coalesce(sum(p.amount),0)::numeric(12,2) into v_paid_total from public.payments p
    where p.service_order_id = new.service_order_id;
  end if;
  if v_paid_total + new.amount > v_total then raise exception 'O pagamento ultrapassa o saldo da ordem de serviço.'; end if;
  return new;
end;
$$;
drop trigger if exists trg_validate_order_payment on public.payments;
create trigger trg_validate_order_payment before insert or update on public.payments
for each row execute function public.validate_order_payment();

-- HISTÓRICO AUTOMÁTICO E DEVOLUÇÃO DO ESTOQUE NO CANCELAMENTO --------
create or replace function public.log_service_order_status()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    insert into public.order_status_history(service_order_id,previous_status,new_status,changed_by,notes)
    values(new.id,null,new.status,auth.uid(),'Abertura da ordem de serviço');
  elsif new.status is distinct from old.status then
    insert into public.order_status_history(service_order_id,previous_status,new_status,changed_by)
    values(new.id,old.status,new.status,auth.uid());
  end if;
  return new;
end;
$$;
drop trigger if exists trg_log_service_order_insert on public.service_orders;
drop trigger if exists trg_log_service_order_status on public.service_orders;
create trigger trg_log_service_order_insert after insert on public.service_orders
for each row execute function public.log_service_order_status();
create trigger trg_log_service_order_status after update of status on public.service_orders
for each row execute function public.log_service_order_status();

create or replace function public.return_stock_when_order_cancelled()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_item record;
begin
  if new.status = 'Cancelada' and old.status is distinct from new.status then
    for v_item in select id,part_id,quantity from public.service_order_items
      where service_order_id = new.id and stock_returned = false for update
    loop
      update public.parts set stock_quantity = stock_quantity + v_item.quantity where id = v_item.part_id;
      update public.service_order_items set stock_returned = true where id = v_item.id;
    end loop;
  end if;
  return new;
end;
$$;
drop trigger if exists trg_return_stock_when_order_cancelled on public.service_orders;
create trigger trg_return_stock_when_order_cancelled after update of status on public.service_orders
for each row execute function public.return_stock_when_order_cancelled();

-- updated_at ---------------------------------------------------------
drop trigger if exists trg_clients_updated_at on public.clients;
create trigger trg_clients_updated_at before update on public.clients for each row execute function public.set_updated_at();
drop trigger if exists trg_vehicles_updated_at on public.vehicles;
create trigger trg_vehicles_updated_at before update on public.vehicles for each row execute function public.set_updated_at();
drop trigger if exists trg_parts_updated_at on public.parts;
create trigger trg_parts_updated_at before update on public.parts for each row execute function public.set_updated_at();
drop trigger if exists trg_service_orders_updated_at on public.service_orders;
create trigger trg_service_orders_updated_at before update on public.service_orders for each row execute function public.set_updated_at();

-- SEGURANÇA: RLS -----------------------------------------------------
alter table public.profiles enable row level security;
alter table public.clients enable row level security;
alter table public.vehicles enable row level security;
alter table public.parts enable row level security;
alter table public.service_orders enable row level security;
alter table public.service_order_items enable row level security;
alter table public.payments enable row level security;
alter table public.order_status_history enable row level security;

drop policy if exists profiles_select_own_or_admin on public.profiles;
create policy profiles_select_own_or_admin on public.profiles for select to authenticated
using (id = auth.uid() or public.is_admin());

drop policy if exists clients_staff_all on public.clients;
create policy clients_staff_all on public.clients for all to authenticated using (public.is_staff()) with check (public.is_staff());
drop policy if exists vehicles_staff_all on public.vehicles;
create policy vehicles_staff_all on public.vehicles for all to authenticated using (public.is_staff()) with check (public.is_staff());
drop policy if exists parts_staff_all on public.parts;
create policy parts_staff_all on public.parts for all to authenticated using (public.is_staff()) with check (public.is_staff());
drop policy if exists service_orders_staff_all on public.service_orders;
create policy service_orders_staff_all on public.service_orders for all to authenticated using (public.is_staff()) with check (public.is_staff());
drop policy if exists order_items_staff_all on public.service_order_items;
create policy order_items_staff_all on public.service_order_items for all to authenticated using (public.is_staff()) with check (public.is_staff());

drop policy if exists payments_staff_select_insert_update on public.payments;
drop policy if exists payments_staff_select on public.payments;
drop policy if exists payments_staff_insert on public.payments;
drop policy if exists payments_staff_update on public.payments;
create policy payments_staff_select on public.payments for select to authenticated using (public.is_staff());
create policy payments_staff_insert on public.payments for insert to authenticated with check (public.is_staff());
create policy payments_staff_update on public.payments for update to authenticated using (public.is_staff()) with check (public.is_staff());
-- Não há política de DELETE para pagamentos, preservando a auditoria financeira.

drop policy if exists history_staff_select on public.order_status_history;
create policy history_staff_select on public.order_status_history for select to authenticated using (public.is_staff());
-- O histórico é criado por gatilhos internos.

grant usage on schema public to authenticated;
grant select on public.profiles to authenticated;
grant select,insert,update,delete on public.clients,public.vehicles,public.parts,public.service_orders,public.service_order_items to authenticated;
grant select,insert,update on public.payments to authenticated;
grant select on public.order_status_history to authenticated;
grant execute on function public.current_user_role() to authenticated;
grant execute on function public.is_staff() to authenticated;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.generate_service_order_protocol() to authenticated;

-- Remove funções antigas do esquema inicial, se ele já havia sido aplicado.
drop function if exists public.debit_part_stock_on_item_insert();
drop function if exists public.restore_part_stock_on_item_delete();
drop function if exists public.validate_service_order_transition();

revoke execute on function public.handle_new_auth_user() from public,anon,authenticated;
revoke execute on function public.normalize_vehicle_plate() from public,anon,authenticated;
revoke execute on function public.normalize_part_sku() from public,anon,authenticated;
revoke execute on function public.set_updated_at() from public,anon,authenticated;
revoke execute on function public.debit_stock_for_order_item() from public,anon,authenticated;
revoke execute on function public.update_stock_for_order_item() from public,anon,authenticated;
revoke execute on function public.restore_stock_when_item_deleted() from public,anon,authenticated;
revoke execute on function public.prepare_service_order() from public,anon,authenticated;
revoke execute on function public.recalculate_service_order_total() from public,anon,authenticated;
revoke execute on function public.approve_order_items_after_quote() from public,anon,authenticated;
revoke execute on function public.validate_order_payment() from public,anon,authenticated;
revoke execute on function public.log_service_order_status() from public,anon,authenticated;
revoke execute on function public.return_stock_when_order_cancelled() from public,anon,authenticated;

-- FIM DO ESQUEMA
