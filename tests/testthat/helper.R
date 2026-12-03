local_paper <- function(..., env = parent.frame()) {
  dir <- file.path(tempfile("cogsci-"), "paper")
  withr::defer(unlink(dirname(dir), recursive = TRUE), envir = env)
  # R CMD check sets R_TESTS, which stops the R that Quarto launches for
  # knitr from starting anywhere but the tests directory.
  withr::local_envvar(R_TESTS = "", .local_envir = env)
  suppressMessages(create_paper(dir, ..., open = FALSE))
}

skip_if_cannot_render <- function() {
  skip_on_cran()
  skip_if_not_installed("pdftools")
  skip_if_not_installed("knitr")
  skip_if_not_installed("rmarkdown")
  skip_if_not_installed("ggplot2")
  quarto <- tryCatch(cogsciquarto:::find_quarto(), error = function(e) "")
  skip_if(!nzchar(quarto), "Quarto 1.9 or later is not available")
}

# Render, and treat a failure as a failure unless there is no network (the
# first render downloads the official Typst package).
render_or_skip <- function(...) {
  tryCatch(
    render_paper(..., quiet = TRUE),
    error = function(e) {
      online <- tryCatch(
        {
          connection <- url("https://packages.typst.org", open = "r")
          close(connection)
          TRUE
        },
        error = function(e) FALSE,
        warning = function(w) FALSE
      )
      if (online) {
        stop(e)
      }
      skip("Quarto could not render, and the Typst package server is unreachable")
    }
  )
}
