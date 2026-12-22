CREATE TABLE yys.ProgramPoster (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProgramPoster PRIMARY KEY,
 ProgramId int NOT NULL,
 AltText nvarchar(160) NOT NULL,
 Png varbinary(max) NOT NULL,
 CONSTRAINT FK_ProgramPoster_Program FOREIGN KEY(ProgramId) REFERENCES yys.Program(Id),
 CONSTRAINT UQ_ProgramPoster UNIQUE(ProgramId),
 CONSTRAINT CK_ProgramPoster CHECK(LEN(LTRIM(AltText))>0 AND DATALENGTH(Png) BETWEEN 67 AND 524288 AND SUBSTRING(Png,1,8)=0x89504E470D0A1A0A)
);
DENY SELECT ON OBJECT::yys.ProgramPoster TO YysApp;
