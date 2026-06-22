
-- prepare the schema as follows:
--   CREATE SCHEMA `world_layoffs` ;
-- then use the "MySQL Workbench"-import-wizard to import the data "layoffs.csv" as a table of the newly created schema:
--   1. refresh the Schemas-tab of "MySQL Workbench" to see the newly created schema
--   2. right on the newly created schema
--   3. choose: "Table Data Import Wizard" to import the data

-- 1. Remove Duplicates
-- 2. Standardize the Data
-- 3. NULL values or Blank values
-- 4. Remove Unnecessary Columns

USE `world_layoffs`;

-- create a "Staging"-Copy of the raw data `layoffs` (but only if it doesnt exist already):
CREATE TABLE IF NOT EXISTS layoffs_staging LIKE layoffs;
INSERT INTO layoffs_staging SELECT * FROM layoffs;

SELECT * FROM layoffs_staging;

-- 1. Remove Duplicates

-- create a second copy with one additional column: `row_numb`
CREATE TABLE IF NOT EXISTS `layoffs_staging_2` (
  `company` text,
  `location` text,
  `industry` text,
  `total_laid_off` int DEFAULT NULL,
  `percentage_laid_off` text,
  `date` text,
  `stage` text,
  `country` text,
  `funds_raised_millions` int DEFAULT NULL,
  `row_numb` int
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

INSERT INTO layoffs_staging_2 (
	WITH temp_table AS (
		-- we create a row-number by partitioning over every column
		SELECT 
		*, 
		row_number() over(partition by company, 
									   location, 
								       industry, 
                                       total_laid_off, 
                                       percentage_laid_off, 
                                       `date`,
                                       stage,
                                       country,
                                       funds_raised_millions) AS row_numb
        FROM layoffs_staging
    )
    -- to remove duplicates we take only those rows where row-number != 2:
	SELECT *
	FROM temp_table
	WHERE row_numb = 1
);

SELECT *
FROM layoffs_staging_2
WHERE row_numb = 1;

-- check that duplicates were removed:
SELECT *
FROM layoffs_staging_2
WHERE row_numb > 1;

-- 2. Standardize the Data

UPDATE layoffs_staging_2 SET company = TRIM(company);

SELECT *
FROM layoffs_staging_2
WHERE industry LIKE '%Crypto%';

UPDATE layoffs_staging_2 
SET industry = 'Crypto'
WHERE industry LIKE '%Crypto%';

SELECT DISTINCT country
FROM layoffs_staging_2
WHERE country LIKE '%United States%';

UPDATE layoffs_staging_2
SET country = TRIM(TRAILING '.' FROM country);

SELECT 
  `date`, str_to_date(`date`, '%m/%d/%Y') as new_date
FROM
  layoffs_staging_2;

UPDATE layoffs_staging_2
SET `date` = str_to_date(`date`, '%m/%d/%Y');

ALTER TABLE layoffs_staging_2
MODIFY COLUMN `date` DATE;

-- 3. NULL values or Blank values

-- we'll do (just) the following:
--   where the column "industry" is missing a value, and if we can find a second row in the dataset 
--   with a non-missing "industry"-column for the same company, we will populate the column of the
--   first row with the value of the second row

UPDATE layoffs_staging_2
SET industry = NULL
WHERE industry = '';

-- let's have a look at what we are interested in:
SELECT t1.industry, t2.industry
FROM 
  layoffs_staging_2 t1
  JOIN 
  layoffs_staging_2 t2
  ON t1.company = t2.company AND t1.location = t2.location
WHERE
  t1.industry IS NULL AND t2.industry IS NOT NULL;

-- now let's do the update:
UPDATE layoffs_staging_2 t1
  JOIN layoffs_staging_2 t2
  ON t1.company = t2.company AND t1.location = t2.location
SET t1.industry = t2.industry
  WHERE t1.industry IS NULL AND t2.industry IS NOT NULL;

-- we'll also delete rows where both 'total_laid_off' and 'percentage_laid_off' are NULL

DELETE
FROM layoffs_staging_2
WHERE 
  total_laid_off IS NULL AND percentage_laid_off IS NULL;

-- 4. Remove Unnecessary Columns

ALTER TABLE layoffs_staging_2 DROP COLUMN row_numb;

-- Finally have a look on all the data

SELECT *
FROM layoffs_staging_2;