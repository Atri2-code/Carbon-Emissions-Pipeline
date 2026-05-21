-- sql/validation_rules.sql
-- SQL-based validation checks for BigQuery
-- Run after ingestion to flag non-compliant records

CREATE OR REPLACE VIEW `retrofit_data.v_validation_results` AS
SELECT
  installation_id,
  uprn,
  postcode,
  measure_type,
  floor_area_m2,
  baseline_epc_rating,
  installation_date,
  scheme_code,

  -- Individual rule flags
  CASE WHEN uprn IS NULL OR TRIM(uprn) = ''
       THEN TRUE ELSE FALSE END                                   AS flag_missing_uprn,

  CASE WHEN UPPER(baseline_epc_rating) NOT IN ('A','B','C','D','E','F','G')
       THEN TRUE ELSE FALSE END                                   AS flag_invalid_epc,

  CASE WHEN measure_type NOT IN (
    'cavity_wall_insulation','loft_insulation','solid_wall_insulation',
    'underfloor_insulation','air_source_heat_pump','ground_source_heat_pump',
    'solar_pv','solar_thermal','double_glazing','triple_glazing','draught_proofing'
  ) THEN TRUE ELSE FALSE END                                      AS flag_invalid_measure,

  CASE WHEN floor_area_m2 IS NULL
         OR floor_area_m2 < 10
         OR floor_area_m2 > 1000
       THEN TRUE ELSE FALSE END                                   AS flag_invalid_floor_area,

  CASE WHEN installation_date IS NULL
         OR installation_date < DATE '2020-01-01'
         OR installation_date > CURRENT_DATE()
       THEN TRUE ELSE FALSE END                                   AS flag_invalid_date,

  CASE WHEN scheme_code NOT IN ('ECO4','GBIS','HUG2','LAD3')
       THEN TRUE ELSE FALSE END                                   AS flag_invalid_scheme,

  -- Overall pass/fail
  CASE WHEN
    (uprn IS NULL OR TRIM(uprn) = '') OR
    (UPPER(baseline_epc_rating) NOT IN ('A','B','C','D','E','F','G')) OR
    (floor_area_m2 IS NULL OR floor_area_m2 < 10 OR floor_area_m2 > 1000) OR
    (installation_date IS NULL OR installation_date < DATE '2020-01-01') OR
    (scheme_code NOT IN ('ECO4','GBIS','HUG2','LAD3'))
  THEN 'FAIL' ELSE 'PASS' END                                    AS validation_flag

FROM `retrofit_data.installations`;

-- Validation summary by scheme
CREATE OR REPLACE VIEW `retrofit_data.v_validation_summary` AS
SELECT
  scheme_code,
  COUNT(*)                                                         AS total_records,
  COUNTIF(validation_flag = 'PASS')                               AS pass_count,
  COUNTIF(validation_flag = 'FAIL')                               AS fail_count,
  ROUND(COUNTIF(validation_flag = 'PASS') * 100.0 / COUNT(*), 2) AS pass_rate_pct,
  COUNTIF(flag_missing_uprn)                                      AS missing_uprn_count,
  COUNTIF(flag_invalid_epc)                                       AS invalid_epc_count,
  COUNTIF(flag_invalid_measure)                                   AS invalid_measure_count,
  COUNTIF(flag_invalid_floor_area)                                AS invalid_floor_area_count,
  COUNTIF(flag_invalid_date)                                      AS invalid_date_count
FROM `retrofit_data.v_validation_results`
GROUP BY scheme_code
ORDER BY scheme_code;
