# tests/test_pipeline.R
# testthat test suite for carbon emissions pipeline
# Run with: testthat::test_file("tests/test_pipeline.R")

library(testthat)
library(dplyr)
library(lubridate)

source("R/clean.R")
source("R/calculate.R")

# ── Test fixtures ──────────────────────────────────────────────────────────────

make_valid_record <- function(n = 1) {
  tibble(
    installation_id     = paste0("INS", sprintf("%04d", seq_len(n))),
    uprn                = paste0("123456789", seq_len(n)),
    address_line_1      = "1 Test Street",
    postcode            = "SW1A 1AA",
    local_authority     = "Westminster",
    region              = "London",
    measure_type        = "cavity_wall_insulation",
    floor_area_m2       = 85.0,
    baseline_epc_rating = "E",
    installation_date   = as.Date("2024-06-01"),
    installer_id        = "INST001",
    scheme_code         = "ECO4",
    created_at          = Sys.time()
  )
}

# ── Validation tests ───────────────────────────────────────────────────────────

test_that("valid record passes all validation rules", {
  result <- validate(make_valid_record())
  expect_equal(result$validation_flag, "PASS")
  expect_equal(result$validation_issues, "")
})

test_that("missing UPRN is flagged", {
  df <- make_valid_record()
  df$uprn <- NA
  result <- validate(df)
  expect_equal(result$validation_flag, "FAIL")
  expect_true(grepl("MISSING_UPRN", result$validation_issues))
})

test_that("invalid EPC rating is flagged", {
  df <- make_valid_record()
  df$baseline_epc_rating <- "Z"
  result <- validate(df)
  expect_equal(result$validation_flag, "FAIL")
  expect_true(grepl("INVALID_EPC", result$validation_issues))
})

test_that("floor area below minimum is flagged", {
  df <- make_valid_record()
  df$floor_area_m2 <- 5.0
  result <- validate(df)
  expect_equal(result$validation_flag, "FAIL")
  expect_true(grepl("INVALID_FLOOR_AREA", result$validation_issues))
})

test_that("floor area above maximum is flagged", {
  df <- make_valid_record()
  df$floor_area_m2 <- 1500.0
  result <- validate(df)
  expect_equal(result$validation_flag, "FAIL")
})

test_that("future installation date is flagged", {
  df <- make_valid_record()
  df$installation_date <- Sys.Date() + 30
  result <- validate(df)
  expect_equal(result$validation_flag, "FAIL")
  expect_true(grepl("INVALID_DATE", result$validation_issues))
})

test_that("invalid scheme code is flagged", {
  df <- make_valid_record()
  df$scheme_code <- "INVALID"
  result <- validate(df)
  expect_equal(result$validation_flag, "FAIL")
})

test_that("EPC is normalised to uppercase", {
  df <- make_valid_record()
  df$baseline_epc_rating <- "e"
  result <- validate(df)
  expect_equal(result$baseline_epc_rating, "E")
})

test_that("multiple issues captured in validation_issues string", {
  df <- make_valid_record()
  df$uprn               <- NA
  df$baseline_epc_rating <- "Z"
  result <- validate(df)
  expect_true(grepl("MISSING_UPRN", result$validation_issues))
  expect_true(grepl("INVALID_EPC",  result$validation_issues))
})

# ── Carbon calculation tests ───────────────────────────────────────────────────

test_that("cavity wall insulation carbon calculation is correct", {
  result <- calculate_carbon_reduction("cavity_wall_insulation", 85, "E")
  # 85 * 90 * 0.18 = 1377 kgCO2/yr; lifetime = 1377 * 25 / 1000 = 34.425 tCO2e
  expect_equal(result$annual_kgco2,   1377.00)
  expect_equal(result$lifetime_tco2e, 34.4250)
  expect_equal(result$crediting_years, 25L)
})

test_that("heat pump has higher carbon saving than cavity wall insulation", {
  hp  <- calculate_carbon_reduction("air_source_heat_pump",    85, "E")
  cwi <- calculate_carbon_reduction("cavity_wall_insulation",  85, "E")
  expect_gt(hp$annual_kgco2, cwi$annual_kgco2)
})

test_that("higher EPC band produces higher carbon saving", {
  g_band <- calculate_carbon_reduction("loft_insulation", 85, "G")
  c_band <- calculate_carbon_reduction("loft_insulation", 85, "C")
  expect_gt(g_band$annual_kgco2, c_band$annual_kgco2)
})

test_that("larger floor area produces proportionally higher carbon saving", {
  small <- calculate_carbon_reduction("loft_insulation", 50,  "E")
  large <- calculate_carbon_reduction("loft_insulation", 100, "E")
  expect_equal(large$annual_kgco2, small$annual_kgco2 * 2)
})

test_that("unknown measure type returns NA", {
  result <- calculate_carbon_reduction("unknown_measure", 85, "E")
  expect_true(is.na(result$annual_kgco2))
  expect_true(is.na(result$lifetime_tco2e))
})

test_that("calculate_all processes a tibble correctly", {
  df <- make_valid_record(5)
  result <- calculate_all(df)
  expect_equal(nrow(result), 5)
  expect_true("annual_carbon_kgco2"   %in% names(result))
  expect_true("lifetime_carbon_tco2e" %in% names(result))
  expect_true(all(result$annual_carbon_kgco2 > 0))
})

test_that("social value score is between 0 and 100", {
  df <- make_valid_record(10) |>
    calculate_all() |>
    calculate_social_value()
  expect_true(all(df$social_value_score >= 0))
  expect_true(all(df$social_value_score <= 100))
})

test_that("G-band EPC has higher social value score than C-band", {
  df <- bind_rows(
    make_valid_record(1) |> mutate(baseline_epc_rating = "G", installation_id = "G1"),
    make_valid_record(1) |> mutate(baseline_epc_rating = "C", installation_id = "C1")
  ) |> calculate_all() |> calculate_social_value()
  g_score <- df |> filter(installation_id == "G1") |> pull(social_value_score)
  c_score <- df |> filter(installation_id == "C1") |> pull(social_value_score)
  expect_gt(g_score, c_score)
})

message("All tests defined. Run with: testthat::test_file('tests/test_pipeline.R')")
