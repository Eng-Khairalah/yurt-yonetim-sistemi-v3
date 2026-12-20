-- Oda içindeki fiziksel yatak kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Bed] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Bed PRIMARY KEY,
    [RoomId] int NOT NULL,
    [Code] nvarchar(12) NOT NULL,
    [Enabled] bit NOT NULL,
    [Version] rowversion NOT NULL
);
