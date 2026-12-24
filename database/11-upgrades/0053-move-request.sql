-- Talep bir tercih bildirir. Yatak ancak karar işleminde atanır.
CREATE TABLE yys.MoveRequest (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_MoveRequest PRIMARY KEY,
 PlacementId int NOT NULL,
 BedId int NOT NULL,
 AccountId int NOT NULL,
 Reason nvarchar(400) NOT NULL,
 RequestedAt datetime2(3) NOT NULL,
 [Status] nvarchar(20) NOT NULL CONSTRAINT DF_MoveRequest_Status DEFAULT N'Bekliyor',
 ClosedBy int NULL,
 ClosedAt datetime2(3) NULL,
 DecisionReason nvarchar(400) NULL,
 NewPlacementId int NULL,
 [Version] rowversion NOT NULL,
 CONSTRAINT FK_MoveRequest_Placement FOREIGN KEY(PlacementId) REFERENCES yys.Placement(Id),
 CONSTRAINT FK_MoveRequest_Bed FOREIGN KEY(BedId) REFERENCES yys.Bed(Id),
 CONSTRAINT FK_MoveRequest_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
 CONSTRAINT FK_MoveRequest_ClosedBy FOREIGN KEY(ClosedBy) REFERENCES yys.Account(Id),
 CONSTRAINT FK_MoveRequest_NewPlacement FOREIGN KEY(NewPlacementId) REFERENCES yys.Placement(Id),
 CONSTRAINT CK_MoveRequest_Status CHECK (
   LEN(LTRIM(Reason))>0 AND (
   ([Status]=N'Bekliyor' AND ClosedAt IS NULL AND ClosedBy IS NULL AND DecisionReason IS NULL AND NewPlacementId IS NULL)
   OR (ClosedAt IS NOT NULL AND ClosedAt>=RequestedAt AND ClosedBy IS NOT NULL AND DecisionReason IS NOT NULL AND LEN(LTRIM(DecisionReason))>0 AND
    (([Status]=N'Onaylandı' AND NewPlacementId IS NOT NULL AND NewPlacementId<>PlacementId)
     OR ([Status] IN(N'Reddedildi',N'Geri çekildi',N'Geçersiz') AND NewPlacementId IS NULL)))))
);
CREATE UNIQUE INDEX UX_MoveRequest_Pending ON yys.MoveRequest(PlacementId) WHERE [Status]=N'Bekliyor';
CREATE UNIQUE INDEX UX_MoveRequest_Approved ON yys.MoveRequest(NewPlacementId) WHERE NewPlacementId IS NOT NULL;
DENY SELECT ON OBJECT::yys.MoveRequest TO YysApp;
