/*
Project: Layoffs Data Cleaning with MySQL
Dataset: Alex The Analyst layoffs dataset (2,361 source records)
Requirement: MySQL 8.0+ (uses ROW_NUMBER())

Before running:
1. Import layoffs.csv into a database named `layoffs`.
2. Name the imported raw table `layoffs` and keep its column names unchanged.

This script drops and rebuilds ONLY the two staging tables below.
It does not modify or delete data from the original `layoffs` table.
*/

USE layoffs;

-- ============================================================
-- 1. INSPECT THE RAW DATA
-- ============================================================

SELECT COUNT(*) AS raw_record_count
FROM layoffs;

SELECT *
FROM layoffs
LIMIT 20;

-- ============================================================
-- 2. CREATE A STAGING COPY
-- ============================================================

-- Rebuild staging tables so the script can be run again safely.
-- The original raw table remains untouched.

DROP TABLE IF EXISTS layoffs_staging2;
DROP TABLE IF EXISTS layoffs_staging;

CREATE TABLE layoffs_staging LIKE layoffs;

INSERT INTO layoffs_staging
SELECT *
FROM layoffs;

SELECT COUNT(*) AS staging_record_count
FROM layoffs_staging;

-- ============================================================
-- 3. IDENTIFY DUPLICATES WITH ROW_NUMBER()
-- ============================================================

-- Rows are considered duplicates when all nine dataset columns match.
-- Exact duplicate rows are interchangeable, so it does not matter which
-- copy receives row number 1 and is retained.

WITH duplicate_check AS (
    SELECT
        company,
        location,
        industry,
        total_laid_off,
        percentage_laid_off,
        `date`,
        stage,
        country,
        funds_raised_millions,
        ROW_NUMBER() OVER (
            PARTITION BY
                company,
                location,
                industry,
                total_laid_off,
                percentage_laid_off,
                `date`,
                stage,
                country,
                funds_raised_millions
        ) AS row_num
    FROM layoffs_staging
)
SELECT *
FROM duplicate_check
WHERE row_num > 1;

-- ============================================================
-- 4. CREATE A SECOND STAGING TABLE AND REMOVE DUPLICATES
-- ============================================================

-- percentage_laid_off is kept as text for now and converted to DECIMAL
-- after blank values have been handled. funds_raised_millions uses DECIMAL
-- so values such as 214.5 are not truncated.

CREATE TABLE layoffs_staging2 (
    company TEXT,
    location TEXT,
    industry TEXT,
    total_laid_off INT DEFAULT NULL,
    percentage_laid_off TEXT,
    `date` TEXT,
    stage TEXT,
    country TEXT,
    funds_raised_millions DECIMAL(12,2) DEFAULT NULL,
    row_num INT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO layoffs_staging2 (
    company,
    location,
    industry,
    total_laid_off,
    percentage_laid_off,
    `date`,
    stage,
    country,
    funds_raised_millions,
    row_num
)
SELECT
    company,
    location,
    industry,
    total_laid_off,
    percentage_laid_off,
    `date`,
    stage,
    country,
    funds_raised_millions,
    ROW_NUMBER() OVER (
        PARTITION BY
            company,
            location,
            industry,
            total_laid_off,
            percentage_laid_off,
            `date`,
            stage,
            country,
            funds_raised_millions
    ) AS row_num
FROM layoffs_staging;

-- Review the rows marked for removal before deleting them.
SELECT *
FROM layoffs_staging2
WHERE row_num > 1;

SELECT COUNT(*) AS duplicate_rows_to_remove
FROM layoffs_staging2
WHERE row_num > 1;

DELETE FROM layoffs_staging2
WHERE row_num > 1;

SELECT COUNT(*) AS record_count_after_deduplication
FROM layoffs_staging2;

-- ============================================================
-- 5. STANDARDIZE TEXT VALUES
-- ============================================================

-- Remove leading and trailing spaces from company names.
UPDATE layoffs_staging2
SET company = TRIM(company)
WHERE company IS NOT NULL;

-- Standardize industry names that begin with "Crypto".
UPDATE layoffs_staging2
SET industry = 'Crypto'
WHERE industry IS NOT NULL
  AND LOWER(TRIM(industry)) LIKE 'crypto%';

-- Remove whitespace and the trailing period found in some country names.
UPDATE layoffs_staging2
SET country = TRIM(TRAILING '.' FROM TRIM(country))
WHERE country IS NOT NULL;

-- Review standardized values.
SELECT DISTINCT industry
FROM layoffs_staging2
ORDER BY industry;

SELECT DISTINCT country
FROM layoffs_staging2
ORDER BY country;

-- ============================================================
-- 6. STANDARDIZE DATE VALUES
-- ============================================================

-- The source dates use the month/day/year format, for example 3/6/2023.
-- Missing dates remain NULL; no dates are invented.

UPDATE layoffs_staging2
SET `date` = STR_TO_DATE(NULLIF(TRIM(`date`), ''), '%m/%d/%Y');

ALTER TABLE layoffs_staging2
MODIFY COLUMN `date` DATE DEFAULT NULL;

SELECT `date`
FROM layoffs_staging2
ORDER BY `date`;

-- ============================================================
-- 7. INVESTIGATE AND HANDLE MISSING VALUES
-- ============================================================

-- Check missing or blank values before making changes.
SELECT *
FROM layoffs_staging2
WHERE company IS NULL OR TRIM(company) = '';

SELECT *
FROM layoffs_staging2
WHERE location IS NULL OR TRIM(location) = '';

SELECT *
FROM layoffs_staging2
WHERE industry IS NULL OR TRIM(industry) = '';

-- Review company records to identify industries supported by other rows.
SELECT *
FROM layoffs_staging2
WHERE company IN ('Airbnb', 'Carvana', 'Juul', 'Bally''s Interactive')
ORDER BY company;

-- Fill missing industries only where another record for the same company
-- provides a reasonable basis for the value.
UPDATE layoffs_staging2
SET industry = 'Travel'
WHERE company = 'Airbnb'
  AND (industry IS NULL OR TRIM(industry) = '');

UPDATE layoffs_staging2
SET industry = 'Transportation'
WHERE company = 'Carvana'
  AND (industry IS NULL OR TRIM(industry) = '');

UPDATE layoffs_staging2
SET industry = 'Consumer'
WHERE company = 'Juul'
  AND (industry IS NULL OR TRIM(industry) = '');

-- Bally's Interactive remains NULL because the dataset does not provide
-- enough information in another row to confidently fill its industry.

-- Convert blank percentage values to NULL before changing the data type.
UPDATE layoffs_staging2
SET percentage_laid_off = NULLIF(TRIM(percentage_laid_off), '')
WHERE percentage_laid_off IS NOT NULL;

ALTER TABLE layoffs_staging2
MODIFY COLUMN percentage_laid_off DECIMAL(5,4) DEFAULT NULL;

-- Recheck missing industry values after the updates.
SELECT company, industry
FROM layoffs_staging2
WHERE industry IS NULL OR TRIM(industry) = '';

-- ============================================================
-- 8. REMOVE ROWS WITH NO LAYOFF MEASURE
-- ============================================================

-- These records have neither a total number nor a percentage of employees
-- laid off. They are removed because neither main layoff measure is present.

SELECT COUNT(*) AS rows_missing_both_layoff_measures
FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

DELETE FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

-- Remove the helper column used for duplicate identification.
ALTER TABLE layoffs_staging2
DROP COLUMN row_num;

-- ============================================================
-- 9. FINAL VALIDATION
-- ============================================================

SELECT COUNT(*) AS final_cleaned_record_count
FROM layoffs_staging2;

-- Confirm that no exact duplicate rows remain.
WITH duplicate_check AS (
    SELECT
        ROW_NUMBER() OVER (
            PARTITION BY
                company,
                location,
                industry,
                total_laid_off,
                percentage_laid_off,
                `date`,
                stage,
                country,
                funds_raised_millions
        ) AS row_num
    FROM layoffs_staging2
)
SELECT COUNT(*) AS duplicate_rows_remaining
FROM duplicate_check
WHERE row_num > 1;

-- Confirm that no records remain with both layoff measures missing.
SELECT COUNT(*) AS rows_still_missing_both_layoff_measures
FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

-- Review remaining missing values and the cleaned data.
SELECT *
FROM layoffs_staging2
WHERE industry IS NULL OR TRIM(industry) = '';

SELECT *
FROM layoffs_staging2
LIMIT 20;

-- Final cleaned table: layoffs_staging2
-- Expected counts for the supplied CSV:
--   Raw records:                         2,361
--   After duplicate removal:             2,356
--   After removing both-measures-missing: 1,995
