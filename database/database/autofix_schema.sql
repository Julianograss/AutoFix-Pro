-- Esquema inicial PostgreSQL/Supabase para AutoFix Pro.
-- Este arquivo é uma base de integração; o aplicativo Flutter fornecido ainda usa dados em memória.

create extension if not exists pgcrypto;

create table if not exists public.clients (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text not null,
  email text,
  cpf text,
  address text,
  created_at timestamptz not null default now()
);

create table if not exists public.vehicles (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete restrict,
  plate text not null unique,
  brand text not null,
  model text not null,
  vehicle_year integer not null check (vehicle_year >= 1900),
  kilometers integer not null default 0 check (kilometers >= 0),
  created_at timestamptz not null default now()
);

create table if not exists public.parts (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  sku text not null unique,
  cost_price numeric(12,2) not null default 0 check (cost_price >= 0),
  sale_price numeric(12,2) not null default 0 check (sale_price >= 0),
  stock_quantity integer not null default 0 check (stock_quantity >= 0),
  minimum_stock integer not null default 0 check (minimum_stock >= 0),
  created_at timestamptz not null default now()
);

create table if not exists public.service_orders (
  id uuid primary key default gen_random_uuid(),
  protocol text not null unique,
  vehicle_id uuid not null references public.vehicles(id) on delete restrict,
  status text not null default 'Aguardando aprovação'
    check (status in ('Aguardando aprovação', 'Em execução', 'Aguardando peças', 'Pronta para entrega', 'Concluída / entregue', 'Cancelada')),
  reported_defect text not null,
  technical_report text,
  opened_at timestamptz not null default now(),
  labor_subtotal numeric(12,2) not null default 0 check (labor_subtotal >= 0),
  parts_subtotal numeric(12,2) not null default 0 check (parts_subtotal >= 0),
  total_amount numeric(12,2) not null default 0 check (total_amount >= 0),
  approved_total numeric(12,2),
  quote_approved_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.service_order_items (
  id uuid primary key default gen_random_uuid(),
  service_order_id uuid not null references public.service_orders(id) on delete restrict,
  part_id uuid not null references public.parts(id) on delete restrict,
  part_name_snapshot text not null,
  quantity integer not null check (quantity > 0),
  unit_price numeric(12,2) not null check (unit_price >= 0),
  approved boolean not null default false,
  subtotal numeric(12,2) generated always as (quantity * unit_price) stored,
  created_at timestamptz not null default now()
);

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
  changed_by uuid,
  notes text,
  changed_at timestamptz not null default now()
);

-- Regra 1: debitar estoque no momento em que uma peça é inserida na OS.
create or replace function public.debit_part_stock_on_item_insert()
returns trigger language plpgsql as $$
begin
  update public.parts
     set stock_quantity = stock_quantity - new.quantity
   where id = new.part_id
     and stock_quantity >= new.quantity;
  if not found then
    raise exception 'Estoque insuficiente para a peça selecionada.';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_debit_part_stock on public.service_order_items;
create trigger trg_debit_part_stock
before insert on public.service_order_items
for each row execute function public.debit_part_stock_on_item_insert();

-- Se um item for excluído antes da conclusão da OS, devolve a quantidade ao estoque.
create or replace function public.restore_part_stock_on_item_delete()
returns trigger language plpgsql as $$
begin
  update public.parts set stock_quantity = stock_quantity + old.quantity where id = old.part_id;
  return old;
end;
$$;

drop trigger if exists trg_restore_part_stock on public.service_order_items;
create trigger trg_restore_part_stock
after delete on public.service_order_items
for each row execute function public.restore_part_stock_on_item_delete();

-- Recalcula subtotal de peças e total da OS quando os itens são alterados.
create or replace function public.recalculate_service_order_total()
returns trigger language plpgsql as $$
declare
  target_order_id uuid;
begin
  target_order_id := coalesce(new.service_order_id, old.service_order_id);
  update public.service_orders so
     set parts_subtotal = coalesce((select sum(i.subtotal) from public.service_order_items i where i.service_order_id = target_order_id), 0),
         total_amount = so.labor_subtotal + coalesce((select sum(i.subtotal) from public.service_order_items i where i.service_order_id = target_order_id), 0)
   where so.id = target_order_id;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_recalculate_order_total on public.service_order_items;
create trigger trg_recalculate_order_total
after insert or update or delete on public.service_order_items
for each row execute function public.recalculate_service_order_total();

-- Regras 2 e 3: valida transições críticas de status.
create or replace function public.validate_service_order_transition()
returns trigger language plpgsql as $$
declare
  payments_total numeric(12,2);
  has_unapproved_items boolean;
begin
  if new.status = 'Em execução' and old.status = 'Aguardando aprovação' then
    if new.quote_approved_at is null or new.approved_total is null or new.approved_total <> new.total_amount then
      raise exception 'A OS só pode entrar em execução após gravar a aprovação do total exato.';
    end if;
  end if;

  if new.status = 'Concluída / entregue' and old.status <> 'Concluída / entregue' then
    select coalesce(sum(p.amount), 0) into payments_total
      from public.payments p where p.service_order_id = new.id;
    select exists(select 1 from public.service_order_items i where i.service_order_id = new.id and not i.approved)
      into has_unapproved_items;
    if new.quote_approved_at is null or has_unapproved_items then
      raise exception 'Não é possível concluir a OS com orçamento ou itens não aprovados.';
    end if;
    if payments_total < new.total_amount then
      raise exception 'Não é possível concluir a OS com pagamento pendente.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_validate_order_transition on public.service_orders;
create trigger trg_validate_order_transition
before update of status on public.service_orders
for each row execute function public.validate_service_order_transition();

-- IMPORTANTE: antes de usar com clientes reais, configurar políticas RLS e autenticação.
-- Não expor a chave service_role no aplicativo Flutter.
