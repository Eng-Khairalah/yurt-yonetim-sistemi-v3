-- M05 • Bir satır, tek izin için tek durum olayını ya da ilk güvenilir gözlemi taşır.
CREATE TABLE yys.LeaveStatusHistory (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_LeaveStatusHistory PRIMARY KEY,
    LeaveRequestId int NOT NULL,
    [Status] nvarchar(16) NOT NULL,
    ChangedAt datetime2(3) NOT NULL,
    AccountId int NULL,
    Origin nvarchar(16) NOT NULL
);
DENY SELECT ON OBJECT::yys.LeaveStatusHistory TO YysApp;
