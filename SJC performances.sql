USE performance_project;



-- Number of performances by each year
SELECT
    year,
    COUNT(distinct performance_date) AS performance_count_year
FROM performances
GROUP BY year
ORDER BY year;

-- Most performed countries
SELECT
    country,
    COUNT(DISTINCT performance_date) AS performance_count
FROM performances
GROUP BY country
ORDER BY performance_count DESC;

-- Coverting date failed due to the type of original date data
SELECT
    performance_date,
    CAST(performance_date AS DATE) AS converted_date,
    country
FROM concert_dates
LIMIT 20;


-- change date text to date number
SELECT
    performance_date AS original_date,
    DATE_FORMAT(
        STR_TO_DATE(TRIM(performance_date), '%m/%d/%Y'),
        '%Y-%m-%d'
    ) AS converted_date_text
FROM concert_dates
LIMIT 20;


-- Analyze year-over-year activity

WITH cleaned_dates AS (
    SELECT
        STR_TO_DATE(performance_date, '%m/%d/%Y') AS concert_date,
        country
    FROM concert_dates
),
annual_counts AS (
    SELECT
        YEAR(concert_date) AS performance_year,
        COUNT(*) AS performance_count
    FROM cleaned_dates
    WHERE concert_date <= CURRENT_DATE()
    GROUP BY YEAR(concert_date)
),
annual_comparison AS (
    SELECT
        performance_year,
        performance_count,
        LAG(performance_year) OVER (
            ORDER BY performance_year
        ) AS previous_year,
        LAG(performance_count) OVER (
            ORDER BY performance_year
        ) AS previous_year_count
    FROM annual_counts
)
SELECT
    performance_year,
    performance_count,
    previous_year_count,
    CASE
        WHEN performance_year = previous_year + 1
        THEN ROUND(
            100.0 * (performance_count - previous_year_count)
            / NULLIF(previous_year_count, 0),
            1
        )
    END AS year_over_year_change_pct
FROM annual_comparison
ORDER BY performance_year;


-- Rank top 3 countries within each year

WITH cleaned_dates AS (
    SELECT DISTINCT
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        ) AS concert_date,
        TRIM(country) AS country
    FROM concert_dates
),
country_year_counts AS (
    SELECT
        YEAR(concert_date) AS performance_year,
        country,
        COUNT(*) AS performance_count
    FROM cleaned_dates
    WHERE concert_date <= CURRENT_DATE()
    GROUP BY
        YEAR(concert_date),
        country
),
ranked_countries AS (
    SELECT
        performance_year,
        country,
        performance_count,
        DENSE_RANK() OVER (
            PARTITION BY performance_year
            ORDER BY performance_count DESC
        ) AS country_rank
    FROM country_year_counts
)
SELECT
    performance_year,
    country,
    performance_count,
    country_rank
FROM ranked_countries
WHERE country_rank <= 3
ORDER BY
    performance_year,
    country_rank,
    country;


-- Number of Countries visited per year

WITH cleaned_dates AS (
    SELECT DISTINCT
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        ) AS concert_date,
        TRIM(country) AS country
    FROM concert_dates
)
SELECT
    YEAR(concert_date) AS performance_year,
    COUNT(DISTINCT country) AS countries_visited,
    COUNT(*) AS performance_count
FROM cleaned_dates
WHERE concert_date <= CURRENT_DATE()
GROUP BY YEAR(concert_date)
ORDER BY performance_year;



-- Monthly activity across years

WITH parsed_dates AS (
    SELECT DISTINCT
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        ) AS concert_date,
        TRIM(country) AS country
    FROM concert_dates
)
SELECT
    MONTH(concert_date) AS month_number,
    MONTHNAME(concert_date) AS month_name,
    COUNT(*) AS performance_count
FROM parsed_dates
WHERE concert_date <= CURRENT_DATE()
GROUP BY
    MONTH(concert_date),
    MONTHNAME(concert_date)
ORDER BY month_number;


-- Each country’s share of annual activity

WITH cleaned_dates AS (
    SELECT DISTINCT
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        ) AS concert_date,
        TRIM(country) AS country
    FROM concert_dates
),
country_year_counts AS (
    SELECT
        YEAR(concert_date) AS performance_year,
        country,
        COUNT(*) AS performance_count
    FROM cleaned_dates
    WHERE concert_date <= CURRENT_DATE()
    GROUP BY
        YEAR(concert_date),
        country
)
SELECT
    performance_year,
    country,
    performance_count,
    SUM(performance_count) OVER (
        PARTITION BY performance_year
    ) AS annual_total,
    ROUND(
        100.0 * performance_count
        / SUM(performance_count) OVER (
            PARTITION BY performance_year
        ),
        1
    ) AS annual_share_pct
FROM country_year_counts
ORDER BY
    performance_year,
    annual_share_pct DESC,
    country;


-- Most frequently performed composers by performance date

WITH unique_work_performances AS (
    SELECT DISTINCT
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        ) AS concert_date,
        TRIM(country) AS country,
        TRIM(composer) AS composer,
        TRIM(program) AS work_title
    FROM performances
    WHERE NULLIF(TRIM(composer), '') IS NOT NULL
      AND NULLIF(TRIM(program), '') IS NOT NULL
)
SELECT
    composer,
    COUNT(concert_date) AS work_performance_count
FROM unique_work_performances
WHERE concert_date <= CURRENT_DATE()
GROUP BY composer
ORDER BY work_performance_count DESC, composer
LIMIT 10;


-- Most frequently performed works

WITH unique_work_performances AS (
    SELECT DISTINCT
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        ) AS concert_date,
        TRIM(country) AS country,
        TRIM(composer) AS composer,
        TRIM(program) AS work_title
    FROM performances

)
SELECT
    composer,
    work_title,
    COUNT(concert_date) AS performance_count
FROM unique_work_performances

GROUP BY composer, work_title
ORDER BY performance_count DESC, composer, work_title
LIMIT 20;

-- Checking the title variations
SELECT
    composer,
    program,
    COUNT(*) AS stored_rows,

    COUNT(
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        )
    ) AS rows_with_valid_dates,

    COUNT(DISTINCT
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        ),
        TRIM(country)
    ) AS unique_date_country_count

FROM performances
WHERE composer LIKE '%Chopin%'
  AND program LIKE '%Concerto%'
GROUP BY composer, program
ORDER BY stored_rows DESC;


-- Checling the hidden characters in the title
SELECT
    program,
    CHAR_LENGTH(program) AS title_length,
    HEX(program) AS title_hex,
    COUNT(*) AS stored_rows
FROM performances
WHERE composer LIKE '%Chopin%'
  AND program LIKE '%Concerto%'
GROUP BY program
ORDER BY program;


-- Final -- Most frequently performed works
WITH cleaned_records AS (
    SELECT
        STR_TO_DATE(
            TRIM(performance_date), '%m/%d/%Y'
        ) AS concert_date,

        TRIM(country) AS country,
        TRIM(composer) AS composer,

        TRIM(
            REPLACE(
                REPLACE(program, CHAR(13), ''),
                CHAR(10), ''
            )
        ) AS work_title

    FROM performances
),
unique_work_performances AS (
    SELECT DISTINCT
        concert_date,
        country,
        composer,
        work_title
    FROM cleaned_records
    WHERE concert_date IS NOT NULL
      AND NULLIF(composer, '') IS NOT NULL
      AND NULLIF(work_title, '') IS NOT NULL
)
SELECT
    composer,
    work_title,
    COUNT(*) AS performance_count
FROM unique_work_performances
GROUP BY composer, work_title
ORDER BY performance_count DESC, composer, work_title
LIMIT 15;
