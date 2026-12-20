-- Öğrencinin kesintisiz konaklaması kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Stay] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Stay PRIMARY KEY,
    [StudentId] int NOT NULL,
    [StartAt] datetime2(3) NOT NULL,
    [EndAt] datetime2(3) NULL
);
