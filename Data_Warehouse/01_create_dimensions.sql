-- 01_create_dimensions.sql
-- Builds the dimension (lookup) tables of the star schema
-- Source: fraud_lakehouse.dbo.gold_features

-- 1. Product
DROP TABLE IF EXISTS dbo.dim_product;
CREATE TABLE dbo.dim_product AS
SELECT
    ROW_NUMBER() OVER (ORDER BY product_code) AS product_key,
    product_code
FROM (
    SELECT DISTINCT ISNULL(ProductCD, 'Unknown') AS product_code
    FROM fraud_lakehouse.dbo.gold_features
) AS p;

-- 2. Card type (network + debit/credit)
DROP TABLE IF EXISTS dbo.dim_card_type;
CREATE TABLE dbo.dim_card_type AS
SELECT
    ROW_NUMBER() OVER (ORDER BY card_network, card_kind) AS card_type_key,
    card_network,
    card_kind
FROM (
    SELECT DISTINCT
        ISNULL(card4, 'Unknown') AS card_network,
        ISNULL(card6, 'Unknown') AS card_kind
    FROM fraud_lakehouse.dbo.gold_features
) AS c;

-- 3. Email domain grouped into providers (used for purchaser AND recipient)
DROP TABLE IF EXISTS dbo.dim_email;
CREATE TABLE dbo.dim_email AS
SELECT
    ROW_NUMBER() OVER (ORDER BY email_domain) AS email_key,
    email_domain,
    CASE
        WHEN email_domain = 'Unknown'       THEN 'Unknown'
        WHEN email_domain = 'anonymous.com' THEN 'Anonymous'
        WHEN email_domain LIKE 'gmail%'     THEN 'Google'
        WHEN email_domain LIKE 'yahoo%' OR email_domain IN ('ymail.com', 'rocketmail.com') THEN 'Yahoo'
        WHEN email_domain LIKE 'hotmail%' OR email_domain LIKE 'outlook%'
          OR email_domain LIKE 'live%' OR email_domain = 'msn.com' THEN 'Microsoft'
        WHEN email_domain IN ('icloud.com', 'me.com', 'mac.com') THEN 'Apple'
        WHEN email_domain IN ('aol.com', 'aim.com') THEN 'AOL'
        ELSE 'Other'
    END AS email_provider
FROM (
    SELECT ISNULL(P_emaildomain, 'Unknown') AS email_domain FROM fraud_lakehouse.dbo.gold_features
    UNION
    SELECT ISNULL(R_emaildomain, 'Unknown') FROM fraud_lakehouse.dbo.gold_features
) AS e;

-- 4. Device: type + operating system family
DROP TABLE IF EXISTS dbo.dim_device;
CREATE TABLE dbo.dim_device AS
SELECT
    ROW_NUMBER() OVER (ORDER BY device_type, device_info) AS device_key,
    device_type,
    device_info,
    CASE
        WHEN device_info = 'Unknown'    THEN 'Unknown'
        WHEN device_info LIKE 'Windows%' THEN 'Windows'
        WHEN device_info = 'iOS Device' THEN 'iOS'
        WHEN device_info LIKE 'MacOS%'  THEN 'macOS'
        WHEN device_info LIKE '%Build/%' OR device_info LIKE 'SM-%'
          OR device_info LIKE 'SAMSUNG%' THEN 'Android'
        ELSE 'Other'
    END AS device_os
FROM (
    SELECT DISTINCT
        ISNULL(DeviceType, 'Unknown') AS device_type,
        ISNULL(DeviceInfo, 'Unknown') AS device_info
    FROM fraud_lakehouse.dbo.gold_features
) AS d;

-- 5. Day (real dates are hidden, so days are numbered)
DROP TABLE IF EXISTS dbo.dim_day;
CREATE TABLE dbo.dim_day AS
SELECT DISTINCT
    day     AS day_number,
    week    AS week_number,
    day % 7 AS day_of_week   -- 0 to 6, relative (real weekday unknown)
FROM fraud_lakehouse.dbo.gold_features;

-- Check: rows in each dimension
SELECT 'dim_product' AS table_name, COUNT(*) AS row_count FROM dbo.dim_product
UNION ALL SELECT 'dim_card_type', COUNT(*) FROM dbo.dim_card_type
UNION ALL SELECT 'dim_email',     COUNT(*) FROM dbo.dim_email
UNION ALL SELECT 'dim_device',    COUNT(*) FROM dbo.dim_device
UNION ALL SELECT 'dim_day',       COUNT(*) FROM dbo.dim_day;


