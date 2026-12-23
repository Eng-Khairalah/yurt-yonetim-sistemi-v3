-- Tek yurt için tek etkin tarife. Geçmiş tahakkuklar kendi tutarını korur.
CREATE TABLE yys.ResidencePolicy (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ResidencePolicy PRIMARY KEY,
    AdmissionFee decimal(12,2) NOT NULL,
    DueDays smallint NOT NULL,
    MaxLeaveDays smallint NOT NULL,
    [Version] rowversion NOT NULL,
    CONSTRAINT CK_ResidencePolicy_Id CHECK (Id=1),
    CONSTRAINT CK_ResidencePolicy_Fee CHECK (AdmissionFee>0),
    CONSTRAINT CK_ResidencePolicy_Due CHECK (DueDays BETWEEN 0 AND 365),
    CONSTRAINT CK_ResidencePolicy_Leave CHECK (MaxLeaveDays BETWEEN 1 AND 365)
);
INSERT yys.ResidencePolicy(AdmissionFee,DueDays,MaxLeaveDays) VALUES(1000.00,7,15);
DENY SELECT,INSERT,UPDATE,DELETE ON OBJECT::yys.ResidencePolicy TO YysApp;
