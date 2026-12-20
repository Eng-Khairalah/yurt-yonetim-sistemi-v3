-- Personelin tarihli görev ataması kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[StaffDuty] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_StaffDuty PRIMARY KEY,
    [StaffId] int NOT NULL,
    [DutyId] int NOT NULL,
    [StartAt] datetime2(3) NOT NULL,
    [EndAt] datetime2(3) NOT NULL
);
