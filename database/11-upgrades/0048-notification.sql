-- Alıcı bağı hesap başka bir kişiye veya binaya verildiğinde görünürlüğü sınırlar.
CREATE TABLE yys.Notification (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Notification PRIMARY KEY,
    AccountId int NOT NULL,
    StudentId int NULL,
    StaffId int NULL,
    BlockId int NULL,
    Topic nvarchar(30) NOT NULL,
    Message nvarchar(160) NOT NULL,
    CreatedAt datetime2(3) NOT NULL,
    ReadAt datetime2(3) NULL,
    CONSTRAINT FK_Notification_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
    CONSTRAINT FK_Notification_Student FOREIGN KEY(StudentId) REFERENCES yys.Student(Id),
    CONSTRAINT FK_Notification_Staff FOREIGN KEY(StaffId) REFERENCES yys.Staff(Id),
    CONSTRAINT FK_Notification_Block FOREIGN KEY(BlockId) REFERENCES yys.[Block](Id),
    CONSTRAINT CK_Notification_Recipient CHECK (
       (StudentId IS NOT NULL AND StaffId IS NULL AND BlockId IS NULL)
       OR (StudentId IS NULL AND StaffId IS NOT NULL)),
    CONSTRAINT CK_Notification_Content CHECK (LEN(Topic)>0 AND LEN(Message)>0),
    CONSTRAINT CK_Notification_Read CHECK (ReadAt IS NULL OR ReadAt>=CreatedAt)
);
CREATE INDEX IX_Notification_Account ON yys.Notification(AccountId,Id DESC)
    INCLUDE(StudentId,StaffId,BlockId,ReadAt,Topic);
DENY SELECT ON OBJECT::yys.Notification TO YysApp;
