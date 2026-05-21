# dashboard/app.R
# Interactive Shiny dashboard for carbon emissions pipeline results
# Shows regional heatmaps, measure breakdowns, trends, and data quality scorecard

library(shiny)
library(dplyr)
library(ggplot2)
library(plotly)
library(readr)
library(lubridate)

# ── Load data ──────────────────────────────────────────────────────────────────
load_data <- function() {
  files <- list.files("outputs", pattern = "^ECO4_submission|^GBIS_submission",
                      full.names = TRUE)
  if (length(files) == 0) {
    # Use synthetic demo data if no real outputs present
    return(demo_data())
  }
  bind_rows(lapply(files, read_csv, show_col_types = FALSE))
}

demo_data <- function() {
  set.seed(42)
  n <- 500
  tibble(
    Installation_ID       = paste0("INS", sprintf("%05d", seq_len(n))),
    Region                = sample(c("North West","Yorkshire","East Midlands",
                                     "West Midlands","South East","London",
                                     "South West","East of England"), n, replace = TRUE),
    Local_Authority       = sample(paste("LA", seq_len(50)), n, replace = TRUE),
    Measure_Type          = sample(c("cavity_wall_insulation","loft_insulation",
                                     "air_source_heat_pump","solar_pv",
                                     "solid_wall_insulation"), n, replace = TRUE),
    Baseline_EPC          = sample(c("D","E","F","G"), n, replace = TRUE,
                                   prob = c(0.3, 0.35, 0.2, 0.15)),
    Floor_Area_m2         = round(runif(n, 50, 200), 1),
    Installation_Date     = sample(seq(as.Date("2023-01-01"), Sys.Date(), by = "day"),
                                   n, replace = TRUE),
    Lifetime_Carbon_tCO2e = round(runif(n, 0.5, 15), 2),
    Social_Value_Score    = round(runif(n, 20, 95), 1),
    Scheme_Code           = sample(c("ECO4","GBIS"), n, replace = TRUE)
  )
}

# ── UI ─────────────────────────────────────────────────────────────────────────
ui <- fluidPage(
  tags$head(tags$style(HTML("
    body { font-family: Arial, sans-serif; background: #f8f9fa; }
    .metric-box { background: white; border-radius: 8px; padding: 20px;
                  text-align: center; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
    .metric-value { font-size: 32px; font-weight: bold; color: #2E5FAC; }
    .metric-label { font-size: 13px; color: #6B7280; margin-top: 5px; }
    h2 { color: #1B2A4A; border-bottom: 3px solid #2E5FAC; padding-bottom: 8px; }
  "))),

  titlePanel(
    div(h2("Carbon Emissions Pipeline — Analytics Dashboard"),
        p(style = "color: #6B7280; margin-top: -10px;", "PNZ Carbon · Retrofit Installation Analysis"))
  ),

  # ── KPI row ────────────────────────────────────────────────────────────────
  fluidRow(
    column(3, div(class = "metric-box",
      div(class = "metric-value", textOutput("kpi_total")),
      div(class = "metric-label", "Total Installations"))),
    column(3, div(class = "metric-box",
      div(class = "metric-value", textOutput("kpi_carbon")),
      div(class = "metric-label", "Total Carbon Savings (tCO2e)"))),
    column(3, div(class = "metric-box",
      div(class = "metric-value", textOutput("kpi_avg_carbon")),
      div(class = "metric-label", "Avg Carbon per Installation (tCO2e)"))),
    column(3, div(class = "metric-box",
      div(class = "metric-value", textOutput("kpi_social")),
      div(class = "metric-label", "Avg Social Value Score")))
  ),

  br(),

  # ── Filters ────────────────────────────────────────────────────────────────
  fluidRow(
    column(3, selectInput("scheme_filter", "Scheme", choices = c("All","ECO4","GBIS"))),
    column(3, selectInput("region_filter", "Region", choices = c("All"))),
    column(3, dateRangeInput("date_filter", "Date Range",
                             start = Sys.Date() - 365, end = Sys.Date()))
  ),

  # ── Charts ─────────────────────────────────────────────────────────────────
  fluidRow(
    column(6,
      h4("Carbon Savings by Region"),
      plotlyOutput("plot_region", height = "320px")),
    column(6,
      h4("Installations by Measure Type"),
      plotlyOutput("plot_measure", height = "320px"))
  ),

  br(),

  fluidRow(
    column(12,
      h4("Monthly Installation Trend"),
      plotlyOutput("plot_trend", height = "260px"))
  ),

  br(),

  fluidRow(
    column(12,
      h4("Data Quality Scorecard"),
      tableOutput("table_dq"))
  )
)

# ── Server ─────────────────────────────────────────────────────────────────────
server <- function(input, output, session) {
  raw <- reactive({ load_data() })

  # Update region choices
  observe({
    regions <- c("All", sort(unique(raw()$Region)))
    updateSelectInput(session, "region_filter", choices = regions)
  })

  filtered <- reactive({
    df <- raw()
    if (input$scheme_filter != "All") df <- df |> filter(Scheme_Code == input$scheme_filter)
    if (input$region_filter != "All") df <- df |> filter(Region == input$region_filter)
    df |> filter(
      Installation_Date >= input$date_filter[1],
      Installation_Date <= input$date_filter[2]
    )
  })

  output$kpi_total     <- renderText(format(nrow(filtered()), big.mark = ","))
  output$kpi_carbon    <- renderText(
    format(round(sum(filtered()$Lifetime_Carbon_tCO2e, na.rm = TRUE), 1), big.mark = ","))
  output$kpi_avg_carbon <- renderText(
    round(mean(filtered()$Lifetime_Carbon_tCO2e, na.rm = TRUE), 2))
  output$kpi_social    <- renderText(
    round(mean(filtered()$Social_Value_Score, na.rm = TRUE), 1))

  output$plot_region <- renderPlotly({
    df <- filtered() |>
      group_by(Region) |>
      summarise(total_carbon = sum(Lifetime_Carbon_tCO2e, na.rm = TRUE), .groups = "drop") |>
      arrange(desc(total_carbon))
    plot_ly(df, x = ~reorder(Region, total_carbon), y = ~total_carbon,
            type = "bar", marker = list(color = "#2E5FAC")) |>
      layout(xaxis = list(title = ""), yaxis = list(title = "tCO2e"),
             margin = list(b = 80))
  })

  output$plot_measure <- renderPlotly({
    df <- filtered() |>
      count(Measure_Type, name = "count") |>
      arrange(desc(count))
    plot_ly(df, labels = ~Measure_Type, values = ~count, type = "pie",
            marker = list(colors = RColorBrewer::brewer.pal(min(nrow(df),8), "Blues"))) |>
      layout(showlegend = TRUE)
  })

  output$plot_trend <- renderPlotly({
    df <- filtered() |>
      mutate(month = floor_date(Installation_Date, "month")) |>
      group_by(month) |>
      summarise(installations = n(), .groups = "drop")
    plot_ly(df, x = ~month, y = ~installations, type = "scatter", mode = "lines+markers",
            line = list(color = "#2E5FAC", width = 2),
            marker = list(color = "#2E5FAC", size = 6)) |>
      layout(xaxis = list(title = ""), yaxis = list(title = "Installations"))
  })

  output$table_dq <- renderTable({
    filtered() |>
      group_by(Scheme_Code) |>
      summarise(
        `Total Records`        = n(),
        `Avg Floor Area (m²)`  = round(mean(Floor_Area_m2, na.rm = TRUE), 1),
        `Total Carbon (tCO2e)` = round(sum(Lifetime_Carbon_tCO2e, na.rm = TRUE), 2),
        `Avg Social Value`     = round(mean(Social_Value_Score, na.rm = TRUE), 1),
        .groups = "drop"
      )
  })
}

shinyApp(ui, server)
