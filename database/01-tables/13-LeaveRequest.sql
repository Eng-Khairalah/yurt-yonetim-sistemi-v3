-- Tek izin aralığı ve güncel karar kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[LeaveRequest] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_LeaveRequest PRIMARY KEY,
    [StayId] int NOT NULL,
    [StartAt] datetime2(3) NOT NULL,
    [EndAt] datetime2(3) NOT NULL,
    [Status] nvarchar(16) NOT NULL,
    [Reason] nvarchar(240) NOT NULL,
    [Version] rowversion NOT NULL
);
