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