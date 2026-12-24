-- H02. Gerekçe ve talep sahibi tarihsel yerleştirmeye bağlıdır.
-- Açık talep yalnız aynı yerleştirme devam ettiği sürece işlem görebilir.
CREATE TABLE yys.DepartureRequest (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DepartureRequest PRIMARY KEY,
    PlacementId int NOT NULL,
    AccountId int NOT NULL,
    Reason nvarchar(400) NOT NULL,
    RequestedAt datetime2(3) NOT NULL,
    Escalated bit NOT NULL,
    ClosedAt datetime2(3) NULL,
    ClosedBy int NULL,
    Outcome nvarchar(16) NULL,
    CONSTRAINT FK_DepartureRequest_Placement FOREIGN KEY(PlacementId) REFERENCES yys.Placement(Id),
    CONSTRAINT FK_DepartureRequest_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
    CONSTRAINT FK_DepartureRequest_ClosedBy FOREIGN KEY(ClosedBy) REFERENCES yys.Account(Id),
    CONSTRAINT CK_DepartureRequest CHECK (
        LEN(LTRIM(RTRIM(Reason)))>0 AND (
            (Escalated=1 AND ClosedAt IS NULL AND ClosedBy IS NULL AND Outcome IS NULL)
            OR (ClosedAt IS NOT NULL AND ClosedAt>=RequestedAt AND ClosedBy IS NOT NULL
                AND Outcome IS NOT NULL AND Outcome IN(N'Ayrıldı',N'Yatak değişti'))
        )
    )
);
CREATE UNIQUE INDEX UX_DepartureRequest_Placement ON yys.DepartureRequest(PlacementId);
DENY SELECT ON OBJECT::yys.DepartureRequest TO YysApp;
