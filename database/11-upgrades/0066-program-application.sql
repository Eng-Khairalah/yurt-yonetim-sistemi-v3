CREATE TABLE yys.ProgramApplication (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProgramApplication PRIMARY KEY,
 ProgramId int NOT NULL,
 StudentId int NOT NULL,
 AccountId int NOT NULL,
 AppliedAt datetime2(3) NOT NULL,
 [Status] nvarchar(20) NOT NULL CONSTRAINT DF_ProgramApplication DEFAULT N'Bekliyor',
 ChangedBy int NULL,
 ChangedAt datetime2(3) NULL,
 Reason nvarchar(400) NULL,
 [Version] rowversion NOT NULL,
 CONSTRAINT FK_ProgramApplication_Program FOREIGN KEY(ProgramId) REFERENCES yys.Program(Id),
 CONSTRAINT FK_ProgramApplication_Student FOREIGN KEY(StudentId) REFERENCES yys.Student(Id),
 CONSTRAINT FK_ProgramApplication_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
 CONSTRAINT FK_ProgramApplication_ChangedBy FOREIGN KEY(ChangedBy) REFERENCES yys.Account(Id),
 CONSTRAINT UQ_ProgramApplication UNIQUE(ProgramId,StudentId),
 CONSTRAINT CK_ProgramApplication CHECK(
  ([Status]=N'Bekliyor' AND ChangedBy IS NULL AND ChangedAt IS NULL AND Reason IS NULL) OR
  ([Status] IN(N'Onaylandı',N'Reddedildi',N'Geri çekildi',N'İptal') AND ChangedBy IS NOT NULL AND ChangedAt IS NOT NULL AND ChangedAt>=AppliedAt AND Reason IS NOT NULL AND LEN(LTRIM(Reason))>0))
);
CREATE INDEX IX_ProgramApplication_Status ON yys.ProgramApplication(ProgramId,[Status]);
DENY SELECT ON OBJECT::yys.ProgramApplication TO YysApp;
