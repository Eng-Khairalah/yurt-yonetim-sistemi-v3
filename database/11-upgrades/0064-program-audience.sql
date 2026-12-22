CREATE TABLE yys.ProgramAudience (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProgramAudience PRIMARY KEY,
 ProgramId int NOT NULL,
 BlockId int NOT NULL,
 CONSTRAINT FK_ProgramAudience_Program FOREIGN KEY(ProgramId) REFERENCES yys.Program(Id),
 CONSTRAINT FK_ProgramAudience_Block FOREIGN KEY(BlockId) REFERENCES yys.[Block](Id),
 CONSTRAINT UQ_ProgramAudience UNIQUE(ProgramId,BlockId)
);
DENY SELECT ON OBJECT::yys.ProgramAudience TO YysApp;
