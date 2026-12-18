-- Exercise 01: Create an audit trail when a new customer is added

-- Real-life problem
-- A retail business needs a record whenever a customer account is created.

-- What you need to understand
-- A DML trigger is a stored program that fires automatically after or instead of INSERT, UPDATE, or DELETE. AFTER
-- INSERT runs after the statement succeeds.

-- Why it works / learning point
-- The inserted pseudo-table contains the new rows. Triggers must handle multiple rows; do not assume one row per
-- execution.

USE RetailEventsTriggersDB;
GO

CREATE OR ALTER TRIGGER dbo.trg_Customers_AfterInsert
ON dbo.Customers
AFTER INSERT
AS
BEGIN
SET NOCOUNT ON;
INSERT dbo.AuditLog (EventType, TableName, EventDescription)
SELECT N'INSERT', N'Customers',
CONCAT(N'Customer created. CustomerID=', i.CustomerID,
N'; Name=', i.CustomerName)
FROM inserted AS i;
END;
GO

USE RetailEventsTriggersDB;
GO

INSERT
    dbo.Customers (
        CustomerID,
        CustomerName,
        Email,
        Phone,
        City
    )
VALUES (
        100,
        N'Test Customer',
        N'test100@example.com',
        '0300-1234567',
        N'Karachi'
    );

SELECT TOP (5) * FROM dbo.AuditLog ORDER BY AuditID DESC;

INSERT
    dbo.Customers (
        CustomerID,
        CustomerName,
        Email,
        Phone,
        City
    )
VALUES (
        101,
        N'Customer One',
        N'customer101@example.com',
        '0300-1111111',
        N'Karachi'
    ),
    (
        102,
        N'Customer Two',
        N'customer102@example.com',
        '0300-2222222',
        N'Lahore'
    ),
    (
        103,
        N'Customer Three',
        N'customer103@example.com',
        '0300-3333333',
        N'Islamabad'
    );

SELECT
    TOP (10) AuditID,
    EventType,
    TableName,
    EventDescription
FROM dbo.AuditLog
WHERE
    TableName = N'Customers'
ORDER BY AuditID DESC;

-- Exercise 02: Log changes to product prices

-- Real-life problem
-- Management wants to know the old and new price whenever a product price changes.

-- What you need to understand
-- For UPDATE triggers, SQL Server exposes deleted (old values) and inserted (new values). Join them by the primary key.

-- Why it works / learning point
-- deleted stores the before-image; inserted stores the after-image. The WHERE clause avoids logging unrelated updates.

USE RetailEventsTriggersDB;
GO

CREATE OR ALTER TRIGGER dbo.trg_Products_PriceAudit
ON dbo.Products
AFTER UPDATE
AS
BEGIN
SET NOCOUNT ON;

INSERT dbo.AuditLog (EventType, TableName, EventDescription)
SELECT N'UPDATE', N'Products',
CONCAT(N'Product ', i.ProductID, N' price changed from ',
d.UnitPrice, N' to ', i.UnitPrice)
FROM inserted i
JOIN deleted d ON d.ProductID = i.ProductID
WHERE i.UnitPrice <> d.UnitPrice;
END;
GO

UPDATE dbo.Products
SET
    UnitPrice = UnitPrice + 10
WHERE
    ProductID = 1;

SELECT
    TOP (10) AuditID,
    EventType,
    TableName,
    EventDescription
FROM dbo.AuditLog
WHERE
    TableName = N'Products'
ORDER BY AuditID DESC;

UPDATE dbo.Products
SET
    ProductName = ProductName + N' Updated'
WHERE
    ProductID = 1;

UPDATE dbo.Products
SET
    UnitPrice = UnitPrice + 5
WHERE
    ProductID IN (1, 2, 3);

-- Exercise 03: Prevent a product price from becoming negative

-- Real-life problem
-- A data-entry mistake must not allow a negative selling price.

-- What you need to understand
-- An AFTER INSERT or UPDATE trigger can validate values using inserted.
-- THROW raises a custom error and rolls back the triggering statement.

-- Why it works / learning point
-- A CHECK constraint is usually the simpler first choice for a single-column rule.
-- This exercise demonstrates how a trigger can enforce the same business rule
-- and raise a custom error.

USE RetailEventsTriggersDB;
GO

-- Step 1: Create the validation trigger

CREATE OR ALTER TRIGGER dbo.trg_Products_ValidatePrice
ON dbo.Products
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted
        WHERE UnitPrice < 0
    )
    BEGIN
        THROW 50001, 'Product price cannot be negative.', 1;
    END;
END;
GO

-- Step 2: Find the existing CHECK constraint on UnitPrice

DECLARE @ConstraintName SYSNAME;

SELECT TOP (1)
    @ConstraintName = name
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID('dbo.Products')
  AND definition LIKE '%UnitPrice%'
  AND is_disabled = 0;

SELECT
    @ConstraintName AS ConstraintName;

-- Step 3: Temporarily disable the CHECK constraint

DECLARE @ConstraintName SYSNAME;
DECLARE @SQL NVARCHAR(MAX);

SELECT TOP (1)
    @ConstraintName = name
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID('dbo.Products')
  AND definition LIKE '%UnitPrice%'
  AND is_disabled = 0;

-- Display the constraint name
SELECT @ConstraintName AS ConstraintName;

-- Disable the constraint
IF @ConstraintName IS NOT NULL
BEGIN
    SET @SQL =
        N'ALTER TABLE dbo.Products NOCHECK CONSTRAINT '
        + QUOTENAME(@ConstraintName) + N';';

    EXEC sys.sp_executesql @SQL;

    PRINT 'CHECK constraint temporarily disabled.';
END

ELSE BEGIN PRINT 'No enabled UnitPrice CHECK constraint was found.';

END;
GO

-- Step 4: Check the original product price

SELECT
    ProductID,
    ProductName,
    UnitPrice AS OriginalPrice
FROM dbo.Products
WHERE
    ProductID = 2;

-- Step 5: Test the trigger
-- Expected result: Custom Error 50001.

BEGIN TRY

    UPDATE dbo.Products
    SET UnitPrice = -50
    WHERE ProductID = 2;

    PRINT 'WARNING: The UPDATE unexpectedly succeeded.';

END

TRY BEGIN CATCH

SELECT
    ERROR_NUMBER () AS ErrorNumber,
    ERROR_MESSAGE () AS ErrorMessage;

END CATCH;

-- Step 6: Verify that the original price remains unchanged

SELECT
    ProductID,
    ProductName,
    UnitPrice AS CurrentPrice
FROM dbo.Products
WHERE
    ProductID = 2;

-- Step 7: Restore the CHECK constraint

ALTER TABLE dbo.Products
WITH CHECK CHECK CONSTRAINT [CK__Products__UnitPr__4222D4EF];
GO

PRINT 'CHECK constraint successfully restored.';
GO

-- Step 8: Verify CHECK constraint status

SELECT
    name AS ConstraintName,
    is_disabled,
    is_not_trusted
FROM sys.check_constraints
WHERE
    parent_object_id = OBJECT_ID ('dbo.Products');

-- Step 9: Verify that the trigger is enabled

SELECT name AS TriggerName, is_disabled
FROM sys.triggers
WHERE
    name = 'trg_Products_ValidatePrice';
GO