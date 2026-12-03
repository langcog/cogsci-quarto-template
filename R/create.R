#' Start a CogSci paper
#'
#' Creates a directory containing everything needed to write a CogSci
#' submission in Quarto: a starter document, an example bibliography, and the
#' `cogsci` Quarto extension.
#'
#' @param path Directory to create the paper in. It is created if it does not
#'   exist. The starter document is named after it, so
#'   `create_paper("my-paper")` writes `my-paper/my-paper.qmd`.
#' @param type `"paper"` for a six-page paper (the default), or `"summary"`
#'   for the two-page summary used for symposia, workshops and tutorials.
#' @param format `"pdf"` to typeset with LaTeX (the default) or `"typst"` to
#'   typeset with Typst. Both give the same layout, and you can change your
#'   mind later by editing the `format` line of the document.
#' @param open Open the new document for editing? Defaults to `TRUE` in an
#'   interactive session.
#'
#' @return The path to the new document, invisibly.
#' @seealso [render_paper()] to render it, [check_submission()] to check the
#'   result, and [use_cogsci_extension()] to add or update the extension in a
#'   directory you already have.
#' @export
#' @examples
#' dir <- file.path(tempdir(), "my-paper")
#' create_paper(dir, open = FALSE)
#' list.files(dir)
create_paper <- function(path,
                         type = c("paper", "summary"),
                         format = c("pdf", "typst"),
                         open = interactive()) {
  type <- match.arg(type)
  format <- match.arg(format)
  if (!is.character(path) || length(path) != 1 || is.na(path) || !nzchar(path)) {
    stop("`path` must be a single directory name.", call. = FALSE)
  }

  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(path)) {
    stop("Could not create the directory '", path, "'.", call. = FALSE)
  }
  path <- normalizePath(path)

  document <- file.path(path, paste0(basename(path), ".qmd"))
  bibliography <- file.path(path, "references.bib")
  existing <- c(document, bibliography)[file.exists(c(document, bibliography))]
  if (length(existing) > 0) {
    stop(
      "Not overwriting existing files: ",
      paste0("'", existing, "'", collapse = ", "), ".",
      call. = FALSE
    )
  }

  use_cogsci_extension(path, quiet = TRUE)

  starter <- if (type == "paper") "template.qmd" else "summary.qmd"
  lines <- readLines(bundled(starter), encoding = "UTF-8", warn = FALSE)
  if (format == "typst") {
    lines <- sub("^format: cogsci-pdf$", "format: cogsci-typst", lines)
    lines <- sub(
      "^# cogsci-pdf uses LaTeX; change this to cogsci-typst to use Typst instead\\.$",
      "# cogsci-typst uses Typst; change this to cogsci-pdf to use LaTeX instead.",
      lines
    )
  }
  writeLines(enc2utf8(lines), document, useBytes = TRUE)
  file.copy(bundled("references.bib"), bibliography)

  message("Created a CogSci ", if (type == "paper") "paper" else "two-page summary",
          " in '", path, "'.")
  message("Write in '", basename(document), "', then render it with ",
          "render_paper() or `quarto render`.")

  if (isTRUE(open)) {
    utils::file.edit(document)
  }
  invisible(document)
}

#' Add or update the CogSci Quarto extension
#'
#' Copies the `cogsci` Quarto extension bundled with this package into
#' `_extensions/cogsci` in a directory, replacing any copy already there. Use
#' it to bring an existing paper up to date after updating this package.
#'
#' @param path Directory holding your paper. Defaults to the working
#'   directory.
#' @param quiet Suppress the message?
#'
#' @return The path to the installed extension, invisibly.
#' @export
#' @examples
#' dir <- file.path(tempdir(), "existing-paper")
#' dir.create(dir)
#' use_cogsci_extension(dir)
use_cogsci_extension <- function(path = ".", quiet = FALSE) {
  if (!dir.exists(path)) {
    stop("The directory '", path, "' does not exist.", call. = FALSE)
  }
  parent <- file.path(path, "_extensions")
  target <- file.path(parent, "cogsci")
  dir.create(parent, showWarnings = FALSE)
  unlink(target, recursive = TRUE)
  copied <- file.copy(bundled("_extensions", "cogsci"), parent, recursive = TRUE)
  if (!copied || !file.exists(file.path(target, "_extension.yml"))) {
    stop("Could not copy the extension to '", target, "'.", call. = FALSE)
  }
  if (!quiet) {
    message("Installed the cogsci extension (version ", extension_version(),
            ") in '", target, "'.")
  }
  invisible(target)
}

# Called by the RStudio "New Project" wizard; see
# inst/rstudio/templates/project/cogsci.dcf.
create_paper_project <- function(path, ...) {
  options <- list(...)
  type <- if (identical(options$type, "Two-page summary")) "summary" else "paper"
  format <- if (identical(options$format, "Typst")) "typst" else "pdf"
  create_paper(path, type = type, format = format, open = FALSE)
}

bundled <- function(...) {
  path <- system.file("quarto", ..., package = "cogsciquarto")
  if (!nzchar(path)) {
    stop("Cannot find '", file.path(...), "' in the cogsciquarto package.", call. = FALSE)
  }
  path
}

extension_version <- function() {
  lines <- readLines(bundled("_extensions", "cogsci", "_extension.yml"), warn = FALSE)
  version <- grep("^version:", lines, value = TRUE)
  trimws(sub("^version:", "", version[1]))
}
