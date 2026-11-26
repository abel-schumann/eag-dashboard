# Blank startup, explicit links, and clearing a highlight must agree with the UI.
options(eag.no_refresh = TRUE)
source("global.R")
Sys.unsetenv("EAG_DEFAULT_COUNTRY")
ui_env <- new.env()
source("ui.R", local = ui_env)
options_html <- paste(as.character(tagList(ui_env$.country_opts())), collapse = "")
stopifnot(grepl('<option value="" selected="selected">', options_html, fixed = TRUE),
          !grepl('<option value="DEU" selected=', options_html, fixed = TRUE))
stopifnot(!any(bar_color(c("DEU", "FRA"), "", NULL) == HL_COLOR))

profile_server <- PAGES$profile$server
# Exercise the actual router without starting any data queries.
PAGES <- list(overview = list(title = "Overview", subtitle = "", ui = function() div()))
server_fn <- source("server.R", local = new.env())$value
shiny::testServer(server_fn, {
  session$clientData <- reactiveValues(url_search = "")
  session$flushReact()
  stopifnot(identical(rv$country, ""))
  session$setInputs(country = "DEU")
  stopifnot(identical(rv$country, "DEU"))
  session$setInputs(country = "")
  stopifnot(identical(rv$country, ""))
  session$clientData$url_search <- "?country=FRA"
  session$flushReact()
  stopifnot(identical(rv$country, "FRA"))
  session$clientData$url_search <- "?country="
  session$flushReact()
  stopifnot(identical(rv$country, ""))
})
rv <- reactiveValues(country = "", country2 = NULL)
wrapper <- function(input, output, session) profile_server(input, output, session, rv)
shiny::testServer(wrapper, {
  stopifnot(identical(output$pf_title, "Select a country in the bar above"),
            grepl("Select a country in the bar above", output$pf_grid$html, fixed = TRUE))
})
cat("COUNTRY SELECTION CHECKS PASS\n")
