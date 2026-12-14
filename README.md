# Layoffs Data Cleaning with MySQL

## Project Overview

This project uses MySQL to clean a company-layoffs dataset. The workflow focuses on identifying duplicate records, standardizing inconsistent values, converting columns to appropriate data types, investigating missing values, and preparing a cleaned table for exploratory data analysis.

The project is based on the layoffs dataset used in Alex The Analyst's SQL portfolio-project lessons.

## Dataset

**Source file:** `data/raw/layoffs.csv`

The supplied dataset contains 2,361 rows and nine columns:

| Column | Description |
|---|---|
| `company` | Company name |
| `location` | Location associated with the layoffs |
| `industry` | Company industry |
| `total_laid_off` | Number of employees laid off |
| `percentage_laid_off` | Reported share of the workforce laid off |
| `date` | Date of the layoff event |
| `stage` | Company funding or development stage |
| `country` | Country associated with the record |
| `funds_raised_millions` | Funds raised, in millions |

## Tools and SQL Concepts

- **MySQL 8.0+** — SQL queries, CTEs, and window functions.
- **CSV** — source data.

Techniques used include `CREATE TABLE ... LIKE`, `INSERT INTO ... SELECT`, `ROW_NUMBER()`, `PARTITION BY`, `TRIM()`, `STR_TO_DATE()`, `UPDATE`, `DELETE`, `ALTER TABLE`, `IS NULL`, and data validation queries.

## Cleaning Workflow

1. Inspect the raw table and copy it into a staging table so the source remains unchanged.
2. Identify exact duplicate records using `ROW_NUMBER()` partitioned by all nine dataset columns.
3. Remove duplicate copies while retaining one record from each duplicate group.
4. Standardize company names, industry labels beginning with `Crypto`, and country names with trailing periods.
5. Convert the source date strings from month/day/year text into the MySQL `DATE` type.
6. Investigate missing values. Fill the missing industry for Airbnb, Carvana, and Juul using other records for those companies. Leave unsupported values, such as the missing industry for Bally's Interactive, blank rather than guessing.
7. Convert `percentage_laid_off` to `DECIMAL(5,4)` and preserve decimal precision in `funds_raised_millions` using `DECIMAL(12,2)`.
8. Remove rows where both `total_laid_off` and `percentage_laid_off` are missing.
9. Run validation queries to check the final row count, remaining duplicates, and missing layoff measures.

## Results

For the supplied CSV, the expected record counts are:

| Stage | Records |
|---|---:|
| Raw dataset | 2,361 |
| After duplicate removal | 2,356 |
| After removing rows with both layoff measures missing | 1,995 |

The cleaned result is stored in the MySQL table `layoffs_staging2`. The original imported table, `layoffs`, is not modified by the script.

## Repository Structure

```text
layoffs-data-cleaning-mysql/
├── README.md
├── data/
│   └── raw/
│       └── layoffs.csv
├── sql/
│   └── 01_layoffs_data_cleaning.sql
└── docs/                  # Optional: screenshots or project notes
```


## How to Run

1. Use MySQL 8.0 or later.
2. Create a database named `layoffs` if necessary:

   ```sql
   CREATE DATABASE layoffs;
   ```

3. Import `data/raw/layoffs.csv` into a table named `layoffs`. Keep the nine source column names shown above.
4. Open `sql/01_layoffs_data_cleaning.sql` in MySQL Workbench or another MySQL client.
5. Execute the script from top to bottom.
6. Review the validation results at the end. The cleaned table will be named `layoffs_staging2`.

**Important:** The script assumes the raw CSV has already been imported into MySQL. It drops and recreates only `layoffs_staging` and `layoffs_staging2`; it does not drop or modify the original `layoffs` table.

## Data Quality Decisions and Limitations

- Exact duplicates are defined as records where all nine dataset columns match.
- The three industry values that are filled are supported by other records for the same company. Other unknown industries are left missing rather than guessed.
- A row is removed only when both layoff measures are missing. Rows with one available measure are retained.
- Missing dates remain `NULL`; the script does not infer dates.
- `funds_raised_millions` is stored as a decimal to avoid truncating fractional values.

## AI Assistance and Acknowledgment

I used ChatGPT as an AI assistance tool during the preparation of this portfolio project. Specifically, it helped me:

- Review and clean up the SQL script, including removing an outdated `GROUP BY` insertion approach after I chose to use `ROW_NUMBER()` for duplicate detection.
- Improve the readability and organization of the SQL script and suggest checks for data types and data quality.
- Draft and refine this README and suggest a clear GitHub folder structure for presenting the project.

The project is part of my own SQL learning and practice, based on the layoffs dataset used in Alex The Analyst's lessons. AI assistance supported the review, editing, and documentation process; I am responsible for reviewing the final queries, running them in MySQL, and understanding the cleaning decisions before presenting the results.

