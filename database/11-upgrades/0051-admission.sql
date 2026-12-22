-- Kimlikten ayrı, tek binaya verilen ve tek sefer kullanılabilen kabul yetkisi.
CREATE TABLE yys.Admission (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Admission PRIMARY KEY,
 StudentId int NOT NULL,
 BlockId int NOT NULL,
 AssignedBy int NOT NULL,
 AssignedAt datetime2(3) NOT NULL,
 ClosedBy int NULL,
 ClosedAt datetime2(3) NULL,
 StayId int NULL,
 [Version] rowversion NOT NULL,
 CONSTRAINT FK_Admission_Student FOREIGN KEY(StudentId) REFERENCES yys.Student(Id),
 CONSTRAINT FK_Admission_Block FOREIGN KEY(BlockId) REFERENCES yys.[Block](Id),
 CONSTRAINT FK_Admission_AssignedBy FOREIGN KEY(AssignedBy) REFERENCES yys.Account(Id),
 CONSTRAINT FK_Admission_ClosedBy FOREIGN KEY(ClosedBy) REFERENCES yys.Account(Id),
 CONSTRAINT FK_Admission_Stay FOREIGN KEY(StayId) REFERENCES yys.Stay(Id),
 CONSTRAINT CK_Admission_Closed CHECK (
  (ClosedAt IS NULL AND ClosedBy IS NULL AND StayId IS NULL) OR
  (ClosedAt IS NOT NULL AND ClosedAt>=AssignedAt AND ClosedBy IS NOT NULL))
);
CREATE UNIQUE INDEX UX_Admission_Open ON yys.Admission(StudentId) WHERE ClosedAt IS NULL;
CREATE UNIQUE INDEX UX_Admission_Stay ON yys.Admission(StayId) WHERE StayId IS NOT NULL;
CREATE INDEX IX_Admission_Block ON yys.Admission(BlockId,Id) INCLUDE(StudentId) WHERE ClosedAt IS NULL;
DENY SELECT ON OBJECT::yys.Admission TO YysApp;
