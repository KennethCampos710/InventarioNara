# Modelo de datos - InventarioNara

## Resumen

Este documento describe el modelo lógico del prototipo aprobado, sin SQL. El modelo conserva las entidades actuales del frontend y normaliza `scopeArticleIds` como una entidad puente para que el alcance del levantamiento quede congelado al momento de crear el borrador.

## Entidades, campos, PK/FK y propietario

| Entidad | Propietario | Campos y tipos | PK/FK |
|---|---|---|---|
| `User` | Sistema | `id:string`, `name:string`, `role:Contador\|Supervisor`, `avatar:string` | PK `id` |
| `Client` | Supervisor | `id:string`, `name:string`, `active:boolean` | PK `id`; unico `name` |
| `Warehouse` | Supervisor | `id:string`, `clientId:string`, `name:string`, `active:boolean`, `lastCountAt:timestamp?` | PK `id`; FK `clientId -> Client.id`; unico `clientId + name` |
| `Article` | Supervisor | `id:string`, `code:string`, `barcode:string?`, `name:string`, `presentation:Caja\|Unidad`, `unitsPerBox:int`, `appliesExpiry:boolean`, `active:boolean` | PK `id`; unico `code`; unico opcional `barcode` |
| `ClientArticle` | Supervisor | `clientId:string`, `articleId:string`, `active:boolean` | PK `clientId + articleId`; FK a `Client`, `Article` |
| `InventoryCount` | Contador / Supervisor | `id:string`, `clientId:string`, `warehouseId:string`, `counterId:string`, `status:Borrador\|En revision\|Cerrado`, `startedAt:timestamp`, `expiresAt:timestamp`, `submittedAt:timestamp?`, `closedAt:timestamp?`, `closedBy:string?`, `reopenedAt:timestamp?` | PK `id`; FK a `Client`, `Warehouse`, `User(counterId)`, `User(closedBy)` |
| `InventoryCountScope` | Sistema | `countId:string`, `articleId:string`, `activeAtStart:boolean` | PK `countId + articleId`; FK a `InventoryCount`, `Article` |
| `CountLine` | Contador / Supervisor | `id:string`, `countId:string`, `articleId:string`, `unitType:Caja\|Unidad`, `quantity:int`, `totalUnits:int`, `observation:string`, `zeroConfirmed:boolean` | PK `id`; FK a `InventoryCount`, `Article`; unico `countId + articleId` |
| `Lot` | Contador / Supervisor | `id:string`, `lineId:string`, `order:int`, `unitType:Caja\|Unidad`, `quantity:int`, `totalUnits:int`, `expiryDate:date`, `observation:string` | PK `id`; FK `lineId -> CountLine.id`; unico `lineId + order` |
| `HistoryEvent` | Sistema | `id:string`, `countId:string`, `actorId:string`, `type:string`, `occurredAt:timestamp`, `reason:string?` | PK `id`; FK a `InventoryCount`, `User` |

## Relaciones, estados y acceso

- Relaciones principales: `Client -> Warehouse`, `Client <-> Article` via `ClientArticle`, `InventoryCount -> CountLine -> Lot`, `InventoryCount -> HistoryEvent`, `InventoryCount -> InventoryCountScope`.
- Estados de `InventoryCount`: `Borrador`, `En revision`, `Cerrado`. `Borrador vencido` se deriva de `now >= expiresAt`, no es estado persistido separado.
- Transiciones: crear borrador, enviar a revision, cerrar, reabrir con motivo.
- Acceso Contador: crea borradores, edita conteos vigentes, registra lotes, envia a revision y consulta catalogo.
- Acceso Supervisor: revisa pendientes, confirma cero, cierra, reabre y administra articulos/clientes/bodegas/asignaciones.
- Auditoria minima: eventos `Creado`, `Enviado a revision`, `Cerrado`, `Reabierto`; cada uno conserva actor, fecha/hora y motivo cuando aplica.

## Formularios y acciones mapeadas

| Formulario / Accion | Modelo afectado |
|---|---|
| Nuevo levantamiento | Crea `InventoryCount`, genera `InventoryCountScope`, registra `HistoryEvent(Creado)` |
| Guardar conteo | Crea o reemplaza `CountLine`; calcula `totalUnits` |
| Agregar/editar lotes | Crea/actualiza `Lot`; recalcula total de `CountLine` |
| Enviar a revision | Cambia `InventoryCount.status`; registra `HistoryEvent` |
| Confirmar cero | Crea `CountLine` con `quantity=0`, `totalUnits=0`, `zeroConfirmed=true` |
| Cerrar levantamiento | Actualiza `closedAt`, `closedBy`, `status=Cerrado`; registra evento |
| Reabrir | Cambia a `En revision`, guarda `reopenedAt` y `HistoryEvent.reason` |
| Catalogo | Administra `Article` |
| Clientes y bodegas | Administra `Client`, `Warehouse`, `ClientArticle` |

## ERD Mermaid

```mermaid
erDiagram
  USER {
    string id PK
    string name
    string role
    string avatar
  }

  CLIENT {
    string id PK
    string name
    boolean active
  }

  WAREHOUSE {
    string id PK
    string clientId FK
    string name
    boolean active
    timestamp lastCountAt
  }

  ARTICLE {
    string id PK
    string code
    string barcode
    string name
    string presentation
    int unitsPerBox
    boolean appliesExpiry
    boolean active
  }

  CLIENT_ARTICLE {
    string clientId PK,FK
    string articleId PK,FK
    boolean active
  }

  INVENTORY_COUNT {
    string id PK
    string clientId FK
    string warehouseId FK
    string counterId FK
    string status
    timestamp startedAt
    timestamp expiresAt
    timestamp submittedAt
    timestamp closedAt
    string closedBy FK
    timestamp reopenedAt
  }

  INVENTORY_COUNT_SCOPE {
    string countId PK,FK
    string articleId PK,FK
    boolean activeAtStart
  }

  COUNT_LINE {
    string id PK
    string countId FK
    string articleId FK
    string unitType
    int quantity
    int totalUnits
    string observation
    boolean zeroConfirmed
  }

  LOT {
    string id PK
    string lineId FK
    int order
    string unitType
    int quantity
    int totalUnits
    date expiryDate
    string observation
  }

  HISTORY_EVENT {
    string id PK
    string countId FK
    string actorId FK
    string type
    timestamp occurredAt
    string reason
  }

  CLIENT ||--o{ WAREHOUSE : owns
  CLIENT ||--o{ CLIENT_ARTICLE : assigns
  ARTICLE ||--o{ CLIENT_ARTICLE : assigned_to
  CLIENT ||--o{ INVENTORY_COUNT : has
  WAREHOUSE ||--o{ INVENTORY_COUNT : counted_in
  USER ||--o{ INVENTORY_COUNT : counter
  USER ||--o{ INVENTORY_COUNT : closes
  INVENTORY_COUNT ||--o{ INVENTORY_COUNT_SCOPE : freezes_scope
  ARTICLE ||--o{ INVENTORY_COUNT_SCOPE : scoped_article
  INVENTORY_COUNT ||--o{ COUNT_LINE : contains
  ARTICLE ||--o{ COUNT_LINE : counted_as
  COUNT_LINE ||--o{ LOT : has
  INVENTORY_COUNT ||--o{ HISTORY_EVENT : logs
  USER ||--o{ HISTORY_EVENT : performs
```

## Supuestos materiales

- `InventoryCountScope` reemplaza la lista frontend `scopeArticleIds` como estructura normalizada.
- Los roles actuales son de demostracion; en una implementacion real deben ser autorizacion efectiva.
- Los IDs se mantienen como `string` para no decidir aun entre UUID, codigos externos u otra estrategia.
- No se modela multiempresa, ERP, sincronizacion, autenticacion real ni auditoria legal completa.
