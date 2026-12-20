-- SQLCMD değişkenleri yerel örnek ve hedef veritabanıdır.
USE master;
GO
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'$(ServerName)' THROW 51000,N'Sunucu uyuşmuyor',1;
DECLARE @lock int;
EXEC @lock=sys.sp_getapplock @Resource=N'YYS_V3_$(Db)',@LockMode='Exclusive',@LockOwner='Session',@LockTimeout=30000;
IF @lock<0 THROW 51000,N'Kurulum kilidi alınamadı',1;
IF DB_ID(N'$(Db)') IS NULL
BEGIN
 EXEC(N'CREATE DATABASE [$(Db)] COLLATE Turkish_100_CI_AS');
 EXEC [$(Db)].sys.sp_addextendedproperty @name=N'YYS.Project',@value=N'yurt-v3:67ac3c4d:$(Db)';
END;
GO
USE [$(Db)];
GO
IF DB_NAME()<>N'$(Db)' OR NOT EXISTS(SELECT 1 FROM sys.extended_properties WHERE class=0 AND name=N'YYS.Project' AND CONVERT(nvarchar(128),value)=N'yurt-v3:67ac3c4d:$(Db)')
 THROW 51000,N'Veritabanı bu projeye ait değil',1;
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF SCHEMA_ID(N'yys') IS NULL EXEC(N'CREATE SCHEMA yys AUTHORIZATION dbo');
IF OBJECT_ID(N'dbo.SchemaMigration') IS NULL
 CREATE TABLE dbo.SchemaMigration(Seq int PRIMARY KEY,FileName nvarchar(200) NOT NULL UNIQUE,Checksum char(64) NOT NULL,AppliedAt datetime2(3) NOT NULL DEFAULT SYSUTCDATETIME());
GO
