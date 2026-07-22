begin;

create table "User" (
  "id" text primary key,
  "authUserId" uuid unique references auth.users (id) on delete set null,
  "name" text not null,
  "role" text not null check ("role" in ('Contador', 'Supervisor')),
  "avatar" text not null
);

create table "Client" (
  "id" text primary key,
  "name" text not null,
  "active" boolean not null default true,
  constraint "Client_name_unique" unique ("name")
);

create table "Warehouse" (
  "id" text primary key,
  "clientId" text not null references "Client" ("id") on delete restrict,
  "name" text not null,
  "active" boolean not null default true,
  "lastCountAt" timestamptz,
  constraint "Warehouse_client_name_unique" unique ("clientId", "name")
);

create table "Article" (
  "id" text primary key,
  "code" text not null,
  "barcode" text,
  "name" text not null,
  "presentation" text not null check ("presentation" in ('Caja', 'Unidad')),
  "unitsPerBox" integer not null check ("unitsPerBox" between 1 and 9999),
  "appliesExpiry" boolean not null default false,
  "active" boolean not null default true,
  constraint "Article_code_unique" unique ("code")
);

create unique index "Article_barcode_unique"
  on "Article" ("barcode")
  where "barcode" is not null;

create table "ClientArticle" (
  "clientId" text not null references "Client" ("id") on delete cascade,
  "articleId" text not null references "Article" ("id") on delete restrict,
  "active" boolean not null default true,
  primary key ("clientId", "articleId")
);

create table "InventoryCount" (
  "id" text primary key,
  "clientId" text not null references "Client" ("id") on delete restrict,
  "warehouseId" text not null references "Warehouse" ("id") on delete restrict,
  "counterId" text not null references "User" ("id") on delete restrict,
  "status" text not null check ("status" in ('Borrador', 'En revisión', 'Cerrado')),
  "startedAt" timestamptz not null,
  "expiresAt" timestamptz not null,
  "submittedAt" timestamptz,
  "closedAt" timestamptz,
  "closedBy" text references "User" ("id") on delete restrict,
  "reopenedAt" timestamptz,
  check ("expiresAt" > "startedAt")
);

create table "InventoryCountScope" (
  "countId" text not null references "InventoryCount" ("id") on delete cascade,
  "articleId" text not null references "Article" ("id") on delete restrict,
  "activeAtStart" boolean not null default true,
  primary key ("countId", "articleId")
);

create table "CountLine" (
  "id" text primary key,
  "countId" text not null references "InventoryCount" ("id") on delete cascade,
  "articleId" text not null references "Article" ("id") on delete restrict,
  "unitType" text not null check ("unitType" in ('Caja', 'Unidad')),
  "quantity" integer not null check ("quantity" >= 0),
  "totalUnits" integer not null check ("totalUnits" >= 0),
  "observation" text not null default '',
  "zeroConfirmed" boolean not null default false,
  constraint "CountLine_count_article_unique" unique ("countId", "articleId")
);

create table "Lot" (
  "id" text primary key,
  "lineId" text not null references "CountLine" ("id") on delete cascade,
  "order" integer not null check ("order" > 0),
  "unitType" text not null check ("unitType" in ('Caja', 'Unidad')),
  "quantity" integer not null check ("quantity" >= 0),
  "totalUnits" integer not null check ("totalUnits" >= 0),
  "expiryDate" date not null,
  "observation" text not null default '',
  constraint "Lot_line_order_unique" unique ("lineId", "order")
);

create table "HistoryEvent" (
  "id" text primary key,
  "countId" text not null references "InventoryCount" ("id") on delete cascade,
  "actorId" text not null references "User" ("id") on delete restrict,
  "type" text not null,
  "occurredAt" timestamptz not null,
  "reason" text
);

create index "Warehouse_clientId_idx" on "Warehouse" ("clientId");
create index "ClientArticle_articleId_idx" on "ClientArticle" ("articleId");
create index "InventoryCount_clientId_idx" on "InventoryCount" ("clientId");
create index "InventoryCount_warehouseId_idx" on "InventoryCount" ("warehouseId");
create index "InventoryCount_counterId_idx" on "InventoryCount" ("counterId");
create index "InventoryCount_closedBy_idx" on "InventoryCount" ("closedBy");
create index "InventoryCount_status_idx" on "InventoryCount" ("status");
create index "InventoryCountScope_articleId_idx" on "InventoryCountScope" ("articleId");
create index "CountLine_countId_idx" on "CountLine" ("countId");
create index "CountLine_articleId_idx" on "CountLine" ("articleId");
create index "Lot_lineId_idx" on "Lot" ("lineId");
create index "HistoryEvent_countId_idx" on "HistoryEvent" ("countId");
create index "HistoryEvent_actorId_idx" on "HistoryEvent" ("actorId");

insert into "User" ("id", "name", "role", "avatar") values
  ('maria', 'María López', 'Contador', 'ML'),
  ('carlos', 'Carlos Mena', 'Supervisor', 'CM');

insert into "Client" ("id", "name", "active") values
  ('client-ahorro', 'Distribuidora El Ahorro', true),
  ('client-union', 'Supermercado La Unión', true),
  ('client-progreso', 'Mayorista El Progreso', false),
  ('client-mini', 'Mini Market San Juan', true);

insert into "Warehouse" ("id", "clientId", "name", "active", "lastCountAt") values
  ('warehouse-ahorro-central', 'client-ahorro', 'Bodega central', true, timestamptz '2026-07-17T16:00:00-06:00'),
  ('warehouse-ahorro-sur', 'client-ahorro', 'Bodega sur', true, null),
  ('warehouse-union-norte', 'client-union', 'Bodega norte', true, timestamptz '2026-07-17T15:38:00-06:00'),
  ('warehouse-union-principal', 'client-union', 'Bodega principal', true, null),
  ('warehouse-progreso-principal', 'client-progreso', 'Bodega principal', false, null),
  ('warehouse-mini-principal', 'client-mini', 'Bodega principal', true, timestamptz '2026-07-16T16:42:00-06:00');

create temporary table "_nara_seed_articles" (
  "ord" integer primary key,
  "id" text not null,
  "code" text not null,
  "barcode" text,
  "name" text not null,
  "presentation" text not null,
  "unitsPerBox" integer not null,
  "appliesExpiry" boolean not null,
  "active" boolean not null
) on commit drop;

insert into "_nara_seed_articles" values
  (1, 'a-00125', 'ART-00125', null, 'Café Nara clásico 250 g', 'Caja', 24, true, true),
  (2, 'a-00418', 'ART-00418', null, 'Galletas Nara chocolate 6x12', 'Caja', 72, false, true),
  (3, 'a-00805', 'ART-00805', null, 'Jugo Nara naranja 1 L', 'Unidad', 1, true, true),
  (4, 'a-00920', 'ART-00920', null, 'Cereal Nara 450 g', 'Caja', 12, false, true);

with barcode_products(idx, code, barcode, name) as (
  values
    (0, '118120007', '118120007', 'Sabor Y Color Madona Tarro 12/900 Gr (31.7 Oz)'),
    (1, '118120004', '118120004', 'Toalla Nube Blanca 24/60 Hd'),
    (2, '118120003', '118120003', 'Sopa Laky Men Caja Vaso De Pollo 12/75 Gr'),
    (3, '132130023', '132130023', 'Bolsa En Rollo 2Lb 8"X12" (1X33X450)'),
    (4, '0132130023R', '0132130023R', 'Biberon Polipro Tripack 3Pzas/8 Oz'),
    (5, '132130035', '132130035', 'Shampoo Rosy Hierbas 12/32 Oz'),
    (6, '132130034', '132130034', 'Gel Barber Style For Men Savage 12/200 Gr'),
    (7, '132130029', '132130029', 'Palillos Premier 1/144/500 Und'),
    (8, '132130022', '132130022', 'Cilindro Orix Floral 24/270 Gr'),
    (9, '118120043', '118120043', 'Paquete Shampoo Y Talco Scooby Doo 12/12 Oz'),
    (10, '118120015', '118120015', 'Shampoo Baby Olga Sherer 12/8 Oz'),
    (11, '118130038', '118130038', 'Toalla Humeda Baby Star 24/40 Und'),
    (12, '118120005', '118120005', 'Batichoco Fresa 24/350Gr'),
    (13, '123110027', '123110027', 'Shampoo 2 En 1 Scooby Doo Chicle 12/16 Oz'),
    (14, '132040011', '132040011', 'Biberon Mamila De Silicon Dinosaurio 25/4 Oz')
),
active_names(idx, name) as (
  values
    (0, 'Arroz Nara 1 kg'),
    (1, 'Frijoles rojos Nara 400 g'),
    (2, 'Aceite vegetal Nara 900 ml'),
    (3, 'Leche entera Nara 1 L'),
    (4, 'Avena Nara 400 g'),
    (5, 'Sopa Nara pollo 70 g'),
    (6, 'Pasta corta Nara 200 g'),
    (7, 'Atún Nara en agua 170 g'),
    (8, 'Azúcar Nara 1 kg'),
    (9, 'Sal refinada Nara 500 g'),
    (10, 'Harina Nara 1 kg'),
    (11, 'Mermelada Nara fresa 250 g'),
    (12, 'Salsa de tomate Nara 400 g'),
    (13, 'Mayonesa Nara 400 g'),
    (14, 'Vinagre Nara 500 ml'),
    (15, 'Agua Nara 600 ml'),
    (16, 'Refresco Nara cola 2 L'),
    (17, 'Jabón líquido Nara 500 ml'),
    (18, 'Detergente Nara 1 kg'),
    (19, 'Papel toalla Nara 2 rollos'),
    (20, 'Servilletas Nara 100 u'),
    (21, 'Garbanzos Nara 400 g'),
    (22, 'Lentejas Nara 400 g'),
    (23, 'Maíz dulce Nara 400 g'),
    (24, 'Té Nara manzanilla 20 u'),
    (25, 'Chocolate Nara 100 g'),
    (26, 'Pan tostado Nara 250 g'),
    (27, 'Galletas saladas Nara 200 g'),
    (28, 'Café instantáneo Nara 100 g'),
    (29, 'Cereal Nara avena 300 g'),
    (30, 'Jugo Nara manzana 1 L'),
    (31, 'Jugo Nara piña 1 L'),
    (32, 'Salsa picante Nara 150 ml'),
    (33, 'Especias Nara mixtas 50 g'),
    (34, 'Desinfectante Nara 1 L'),
    (35, 'Lavaplatos Nara 750 ml'),
    (36, 'Esponja Nara doble uso')
),
generated as (
  select generate_series(0, 40) as idx
)
insert into "_nara_seed_articles"
select
  5 + g.idx,
  'a-' || (1001 + g.idx)::text,
  coalesce(bp.code, 'ART-' || lpad((1001 + g.idx)::text, 5, '0')),
  bp.barcode,
  coalesce(bp.name, case when g.idx < 37 then an.name else 'Artículo inactivo Nara ' || (g.idx - 36)::text end),
  case when g.idx % 5 <> 0 then 'Caja' else 'Unidad' end,
  case when g.idx % 5 <> 0 then (array[6, 12, 18, 24])[g.idx % 4 + 1] else 1 end,
  g.idx % 8 = 0 and g.idx < 32,
  g.idx < 37
from generated g
left join barcode_products bp on bp.idx = g.idx
left join active_names an on an.idx = g.idx
order by g.idx;

insert into "Article" ("id", "code", "barcode", "name", "presentation", "unitsPerBox", "appliesExpiry", "active")
select "id", "code", "barcode", "name", "presentation", "unitsPerBox", "appliesExpiry", "active"
from "_nara_seed_articles"
order by "ord";

insert into "ClientArticle" ("clientId", "articleId", "active")
select 'client-ahorro', "id", true from (select "id" from "_nara_seed_articles" where "active" order by "ord" limit 38) s
union all
select 'client-union', "id", true from (select "id" from "_nara_seed_articles" where "active" order by "ord") s
union all
select 'client-mini', "id", true from (select "id" from "_nara_seed_articles" where "active" order by "ord" limit 15) s
union all
select 'client-progreso', "id", true from (select "id" from "_nara_seed_articles" where "active" order by "ord" limit 20) s;

insert into "InventoryCount" (
  "id", "clientId", "warehouseId", "counterId", "status",
  "startedAt", "expiresAt", "submittedAt", "closedAt", "closedBy", "reopenedAt"
) values
  ('count-draft-el-ahorro', 'client-ahorro', 'warehouse-ahorro-central', 'maria', 'Borrador', timestamptz '2026-07-17T16:00:00-06:00', timestamptz '2026-07-18T16:00:00-06:00', null, null, null, null),
  ('count-review-union', 'client-union', 'warehouse-union-norte', 'maria', 'En revisión', timestamptz '2026-07-17T09:00:00-06:00', timestamptz '2026-07-18T09:00:00-06:00', timestamptz '2026-07-17T15:38:00-06:00', null, null, null),
  ('count-closed-mini', 'client-mini', 'warehouse-mini-principal', 'maria', 'Cerrado', timestamptz '2026-07-16T10:00:00-06:00', timestamptz '2026-07-17T10:00:00-06:00', null, timestamptz '2026-07-16T16:42:00-06:00', 'carlos', null),
  ('count-closed-ahorro', 'client-ahorro', 'warehouse-ahorro-central', 'maria', 'Cerrado', timestamptz '2026-07-17T09:00:00-06:00', timestamptz '2026-07-18T09:00:00-06:00', null, timestamptz '2026-07-17T16:42:00-06:00', 'carlos', null);

insert into "InventoryCountScope" ("countId", "articleId", "activeAtStart")
select 'count-draft-el-ahorro', "id", true from (select "id" from "_nara_seed_articles" where "active" order by "ord" limit 38) s
union all
select 'count-review-union', "id", true from (select "id" from "_nara_seed_articles" where "active" order by "ord" limit 38) s
union all
select 'count-closed-mini', "id", true from (select "id" from "_nara_seed_articles" where "active" order by "ord" limit 15) s
union all
select 'count-closed-ahorro', "id", true from (select "id" from "_nara_seed_articles" where "active" order by "ord" limit 38) s;

insert into "CountLine" ("id", "countId", "articleId", "unitType", "quantity", "totalUnits", "observation", "zeroConfirmed")
select
  'count-draft-el-ahorro-line-' || "id",
  'count-draft-el-ahorro',
  "id",
  case when "id" = 'a-00125' then 'Caja' else 'Unidad' end,
  case when "id" = 'a-00125' then 2 else rn::integer end,
  case when "id" = 'a-00125' then 96 else rn::integer end,
  '',
  false
from (
  select "id", row_number() over (order by "ord") as rn
  from "_nara_seed_articles"
  where "active"
  order by "ord"
  limit 12
) s
union all
select
  'count-review-union-line-' || "id",
  'count-review-union',
  "id",
  'Unidad',
  rn::integer,
  rn::integer,
  '',
  false
from (
  select "id", row_number() over (order by "ord") as rn
  from "_nara_seed_articles"
  where "active" and "id" not in ('a-00418', 'a-00805', 'a-00920')
  order by "ord"
  limit 35
) s
union all
select
  'count-closed-mini-line-' || "id",
  'count-closed-mini',
  "id",
  'Unidad',
  rn::integer,
  rn::integer,
  '',
  false
from (
  select "id", row_number() over (order by "ord") as rn
  from "_nara_seed_articles"
  where "active"
  order by "ord"
  limit 15
) s
union all
select
  'count-closed-ahorro-line-' || "id",
  'count-closed-ahorro',
  "id",
  'Unidad',
  rn::integer,
  case when rn = 1 then 544 else rn::integer end,
  '',
  false
from (
  select "id", row_number() over (order by "ord") as rn
  from "_nara_seed_articles"
  where "active"
  order by "ord"
  limit 38
) s;

insert into "Lot" ("id", "lineId", "order", "unitType", "quantity", "totalUnits", "expiryDate", "observation") values
  ('lot-coffee-1', 'count-draft-el-ahorro-line-a-00125', 1, 'Caja', 2, 48, date '2026-12-15', 'Empaque en buen estado'),
  ('lot-coffee-2', 'count-draft-el-ahorro-line-a-00125', 2, 'Unidad', 48, 48, date '2027-01-20', '');

insert into "HistoryEvent" ("id", "countId", "type", "actorId", "occurredAt", "reason") values
  ('event-draft-created', 'count-draft-el-ahorro', 'Creado', 'maria', timestamptz '2026-07-17T16:00:00-06:00', null),
  ('event-review-sent', 'count-review-union', 'Enviado a revisión', 'maria', timestamptz '2026-07-17T15:38:00-06:00', null),
  ('event-mini-closed', 'count-closed-mini', 'Cerrado', 'carlos', timestamptz '2026-07-16T16:42:00-06:00', null),
  ('event-ahorro-closed', 'count-closed-ahorro', 'Cerrado', 'carlos', timestamptz '2026-07-17T16:42:00-06:00', null);

alter table "User" enable row level security;
alter table "Client" enable row level security;
alter table "Warehouse" enable row level security;
alter table "Article" enable row level security;
alter table "ClientArticle" enable row level security;
alter table "InventoryCount" enable row level security;
alter table "InventoryCountScope" enable row level security;
alter table "CountLine" enable row level security;
alter table "Lot" enable row level security;
alter table "HistoryEvent" enable row level security;

revoke all on table
  "User", "Client", "Warehouse", "Article", "ClientArticle",
  "InventoryCount", "InventoryCountScope", "CountLine", "Lot", "HistoryEvent"
from anon;

revoke all on table
  "User", "Client", "Warehouse", "Article", "ClientArticle",
  "InventoryCount", "InventoryCountScope", "CountLine", "Lot", "HistoryEvent"
from authenticated;

grant select on table
  "User", "Client", "Warehouse", "Article", "ClientArticle",
  "InventoryCount", "InventoryCountScope", "CountLine", "Lot", "HistoryEvent"
to authenticated;

grant insert, update on table
  "User", "Client", "Warehouse", "Article", "ClientArticle", "InventoryCount", "CountLine", "Lot"
to authenticated;

grant insert on table "InventoryCountScope", "HistoryEvent" to authenticated;
grant delete on table "Lot" to authenticated;

create policy "User read own or supervisor"
on "User" for select to authenticated
using (
  "id" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
  or ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
);

create policy "User supervisor insert"
on "User" for insert to authenticated
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "User supervisor update"
on "User" for update to authenticated
using (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor')
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "Client read authenticated"
on "Client" for select to authenticated
using ((select auth.uid()) is not null);

create policy "Client supervisor insert"
on "Client" for insert to authenticated
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "Client supervisor update"
on "Client" for update to authenticated
using (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor')
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "Warehouse read authenticated"
on "Warehouse" for select to authenticated
using ((select auth.uid()) is not null);

create policy "Warehouse supervisor insert"
on "Warehouse" for insert to authenticated
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "Warehouse supervisor update"
on "Warehouse" for update to authenticated
using (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor')
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "Article read authenticated"
on "Article" for select to authenticated
using ((select auth.uid()) is not null);

create policy "Article supervisor insert"
on "Article" for insert to authenticated
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "Article supervisor update"
on "Article" for update to authenticated
using (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor')
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "ClientArticle read authenticated"
on "ClientArticle" for select to authenticated
using ((select auth.uid()) is not null);

create policy "ClientArticle supervisor insert"
on "ClientArticle" for insert to authenticated
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "ClientArticle supervisor update"
on "ClientArticle" for update to authenticated
using (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor')
with check (((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor');

create policy "InventoryCount read owner or supervisor"
on "InventoryCount" for select to authenticated
using (
  "counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
  or ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
);

create policy "InventoryCount create draft"
on "InventoryCount" for insert to authenticated
with check (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or (
    "counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
    and "status" = 'Borrador'
    and "expiresAt" > "startedAt"
  )
);

create policy "InventoryCount update by role"
on "InventoryCount" for update to authenticated
using (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or (
    "counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
    and "status" = 'Borrador'
    and now() < "expiresAt"
  )
)
with check (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or (
    "counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
    and "status" in ('Borrador', 'En revisión')
  )
);

create policy "InventoryCountScope read accessible"
on "InventoryCountScope" for select to authenticated
using (
  exists (
    select 1 from "InventoryCount" c
    where c."id" = "InventoryCountScope"."countId"
  )
);

create policy "InventoryCountScope insert accessible draft"
on "InventoryCountScope" for insert to authenticated
with check (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or exists (
    select 1 from "InventoryCount" c
    where c."id" = "InventoryCountScope"."countId"
      and c."counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
      and c."status" = 'Borrador'
      and now() < c."expiresAt"
  )
);

create policy "CountLine read accessible"
on "CountLine" for select to authenticated
using (
  exists (
    select 1 from "InventoryCount" c
    where c."id" = "CountLine"."countId"
  )
);

create policy "CountLine insert by role"
on "CountLine" for insert to authenticated
with check (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or exists (
    select 1 from "InventoryCount" c
    where c."id" = "CountLine"."countId"
      and c."counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
      and c."status" = 'Borrador'
      and now() < c."expiresAt"
  )
);

create policy "CountLine update by role"
on "CountLine" for update to authenticated
using (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or exists (
    select 1 from "InventoryCount" c
    where c."id" = "CountLine"."countId"
      and c."counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
      and c."status" = 'Borrador'
      and now() < c."expiresAt"
  )
)
with check (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or exists (
    select 1 from "InventoryCount" c
    where c."id" = "CountLine"."countId"
      and c."counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
      and c."status" = 'Borrador'
      and now() < c."expiresAt"
  )
);

create policy "Lot read accessible"
on "Lot" for select to authenticated
using (
  exists (
    select 1
    from "CountLine" l
    where l."id" = "Lot"."lineId"
  )
);

create policy "Lot insert by role"
on "Lot" for insert to authenticated
with check (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or exists (
    select 1
    from "CountLine" l
    join "InventoryCount" c on c."id" = l."countId"
    where l."id" = "Lot"."lineId"
      and c."counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
      and c."status" = 'Borrador'
      and now() < c."expiresAt"
  )
);

create policy "Lot update by role"
on "Lot" for update to authenticated
using (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or exists (
    select 1
    from "CountLine" l
    join "InventoryCount" c on c."id" = l."countId"
    where l."id" = "Lot"."lineId"
      and c."counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
      and c."status" = 'Borrador'
      and now() < c."expiresAt"
  )
)
with check (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or exists (
    select 1
    from "CountLine" l
    join "InventoryCount" c on c."id" = l."countId"
    where l."id" = "Lot"."lineId"
      and c."counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
      and c."status" = 'Borrador'
      and now() < c."expiresAt"
  )
);

create policy "Lot delete by role"
on "Lot" for delete to authenticated
using (
  ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  or exists (
    select 1
    from "CountLine" l
    join "InventoryCount" c on c."id" = l."countId"
    where l."id" = "Lot"."lineId"
      and c."counterId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
      and c."status" = 'Borrador'
      and now() < c."expiresAt"
  )
);

create policy "HistoryEvent read accessible"
on "HistoryEvent" for select to authenticated
using (
  exists (
    select 1 from "InventoryCount" c
    where c."id" = "HistoryEvent"."countId"
  )
);

create policy "HistoryEvent insert actor or supervisor"
on "HistoryEvent" for insert to authenticated
with check (
  (
    "actorId" = ((select auth.jwt()) -> 'app_metadata' ->> 'app_user_id')
    or ((select auth.jwt()) -> 'app_metadata' ->> 'role') = 'Supervisor'
  )
  and exists (
    select 1 from "InventoryCount" c
    where c."id" = "HistoryEvent"."countId"
  )
);

commit;
