# M0 — Oda ve yatak bütünlüğü (ön inceleme)

Base: b615656edf49ced0bb9fb5adf52945ef9e563265.

## Verified source findings
- Room and Bed have independent identity primary keys and rowversion.
- FK_Room_Block, FK_Bed_Room and FK_Placement_Bed use NO ACTION. UQ_Room_1 and UQ_Bed_1 enforce scoped uniqueness; UX_Placement_Bed prevents concurrent active placements.
- Reads.cs RoomRows and DashboardAsync count Enabled beds as Capacity, excluding maintenance.
- Migration 0046 introduces irreversible retirement with actor, date, reason and a trigger. vBeds distinguishes Kaldırıldı, Bakımda, Boş, Dolu. Retired beds must not count toward current capacity but must retain historical references.
- usp_LocalBed already uses transaction, application lock, room scope, optimistic version and occupied-bed protection. Migration 0082 restricts Yatak policy to global admin; later authority migrations must be reviewed before changing permissions.

## Implementation acceptance criteria
- Capacity = count of non-retired beds = occupied + available + maintenance, subject to verifying current state invariants. Operational capacity is separate.
- Capacity changes are transactional; preserve historical bed identities and unique codes. Reject occupied-bed retirement and cross-building writes.
- Review latest definitions, all read consumers, reports, filters, UI contracts and existing tests before changing shared semantics.
- Preserve NO ACTION foreign keys; do not cascade-delete history. Hard deletion only for eligible unused records; otherwise use safe archival policy.
- Verify migrations and integrity on isolated SQL Server database before production or main merge.

Status: preliminary source review only. No migration, application code or live database changes; no runtime tests performed.
