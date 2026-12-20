-- Aylık tahakkuk kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Charge] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Charge PRIMARY KEY,
    [StayId] int NOT NULL,
    [FeeTypeId] int NOT NULL,
    [Period] date NOT NULL,
    [DueDate] date NOT NULL,
    [Amount] decimal(12,2) NOT NULL
);
