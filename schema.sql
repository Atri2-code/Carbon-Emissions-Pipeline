-- sql/schema.sql
-- BigQuery table definitions for the carbon emissions pipeline

-- Raw installations table
CREATE TABLE IF NOT EXISTS `retrofit_data.installations` (
  installation_id    STRING    NOT NULL,
  uprn               STRING,
  address_line_1     STRING,
  postcode           STRING,
  local_authority    STRING,
  region             STRING,
  measure_type       STRING,
  floor_area_m2      FLOAT64,
  baseline_epc_rating STRING,
  installation_date  DATE,
  installer_id       STRING,
  scheme_code        STRING,
  created_at         TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
)
PARTITION BY installation_date
CLUSTER BY region, scheme_code
OPTIONS (
  description = "Raw retrofit installation records — partitioned by date, clustered by region and scheme"
);

-- Processed results table
CREATE TABLE IF NOT EXISTS `retrofit_data.carbon_results` (
  installation_id        STRING    NOT NULL,
  uprn                   STRING,
  local_authority        STRING,
  region                 STRING,
  measure_type           STRING,
  floor_area_m2          FLOAT64,
  baseline_epc_rating    STRING,
  installation_date      DATE,
  scheme_code            STRING,
  annual_carbon_kgco2    FLOAT64,
  lifetime_carbon_tco2e  FLOAT64,
  crediting_years        INT64,
  social_value_score     FLOAT64,
  validation_flag        STRING,
  validation_issues      STRING,
  pipeline_run_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
)
PARTITION BY installation_date
CLUSTER BY region, scheme_code, validation_flag
OPTIONS (
  description = "Processed carbon reduction results with validation flags"
);

-- Audit log table
CREATE TABLE IF NOT EXISTS `retrofit_data.pipeline_audit` (
  run_timestamp       TIMESTAMP,
  total_records       INT64,
  pass_count          INT64,
  fail_count          INT64,
  pass_rate_pct       FLOAT64,
  total_carbon_tco2e  FLOAT64,
  schemes_present     STRING,
  top_issue           STRING
)
OPTIONS (
  description = "Pipeline run audit trail — one row per pipeline execution"
);
