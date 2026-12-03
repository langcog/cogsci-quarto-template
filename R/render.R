#' Render a CogSci paper
#'
#' Runs `quarto render` on a paper, optionally overriding the `anonymize` and
#' `format` settings in its header. This lets you produce the anonymized
#' submission and the camera-ready version from one document without editing
#' it.
#'
#' @param input Path to the `.qmd` file.
#' @param anonymize `TRUE` for the anonymized initial submission, `FALSE` for
#'   the camera-ready version with authors and acknowledgments. The default,
#'   `NULL`, uses the setting in the document (which is anonymized unless it
#'   says otherwise).
#' @param format `"pdf"` or `"typst"`. The default, `NULL`, uses the format
#'   named in the document.
#' @param output_file Name for the PDF, such as `"paper-anonymized.pdf"`.
#'   Defaults to the name of the document with the extension `.pdf`. A PDF
#'   rendered earlier under the default name is left in place.
#' @param quiet Suppress Quarto's progress output?
#'
#' @return The path to the PDF, invisibly.
#' @export
#' @examples
#' \dontrun{
#' render_paper("my-paper.qmd")
#'
#' # Both versions, side by side
#' render_paper("my-paper.qmd", anonymize = TRUE, output_file = "my-paper-anonymized.pdf")
#' render_paper("my-paper.qmd", anonymize = FALSE, output_file = "my-paper-final.pdf")
#' }
render_paper <- function(input,
                         anonymize = NULL,
                         format = NULL,
                         output_file = NULL,
                         quiet = FALSE) {
  if (!file.exists(input)) {
    stop("Cannot find '", input, "'.", call. = FALSE)
  }
  quarto <- find_quarto()

  args <- c("render", shQuote(basename(input)))
  if (!is.null(format)) {
    format <- match.arg(format, c("pdf", "typst"))
    args <- c(args, "--to", paste0("cogsci-", format))
  }
  if (!is.null(anonymize)) {
    if (!is.logical(anonymize) || length(anonymize) != 1 || is.na(anonymize)) {
      stop("`anonymize` must be TRUE, FALSE or NULL.", call. = FALSE)
    }
    args <- c(args, "-M", paste0("anonymize:", tolower(anonymize)))
  }
  if (is.null(output_file)) {
    output_file <- paste0(sub("\\.[^.]*$", "", basename(input)), ".pdf")
  } else {
    if (basename(output_file) != output_file) {
      stop("`output_file` must be a file name, without a directory.", call. = FALSE)
    }
    args <- c(args, "--output", shQuote(output_file))
  }
  if (quiet) {
    args <- c(args, "--quiet")
  }

  directory <- dirname(normalizePath(input))
  old <- setwd(directory)
  on.exit(setwd(old), add = TRUE)

  # Quarto renders to the default name and then renames, which would delete
  # a PDF rendered earlier under the default name. Keep it.
  default <- paste0(sub("\\.[^.]*$", "", basename(input)), ".pdf")
  if (output_file != default && file.exists(default)) {
    kept <- tempfile("cogsci-", tmpdir = directory, fileext = ".pdf")
    file.rename(default, kept)
    on.exit(
      if (file.exists(file.path(directory, default))) {
        unlink(kept)
      } else {
        file.rename(kept, file.path(directory, default))
      },
      add = TRUE
    )
  }
  status <- system2(quarto, args)
  if (!identical(status, 0L)) {
    stop("Quarto could not render '", basename(input), "' (see the messages above).",
         call. = FALSE)
  }
  invisible(file.path(directory, output_file))
}

MINIMUM_QUARTO <- "1.9.0"

find_quarto <- function() {
  quarto <- Sys.getenv("QUARTO_PATH", unset = "")
  if (!nzchar(quarto) || !file.exists(quarto)) {
    quarto <- unname(Sys.which("quarto"))
  }
  if (!nzchar(quarto)) {
    stop(
      "Cannot find Quarto. Install version ", MINIMUM_QUARTO,
      " or later from https://quarto.org/docs/get-started/.",
      call. = FALSE
    )
  }
  version <- tryCatch(
    suppressWarnings(system2(quarto, "--version", stdout = TRUE, stderr = FALSE)),
    error = function(e) character()
  )
  version <- sub("^([0-9]+\\.[0-9]+\\.[0-9]+).*$", "\\1", trimws(version[1]))
  if (length(version) == 1 && grepl("^[0-9]+\\.[0-9]+\\.[0-9]+$", version) &&
      utils::compareVersion(version, MINIMUM_QUARTO) < 0) {
    stop(
      "The CogSci formats need Quarto ", MINIMUM_QUARTO, " or later; found ", version,
      ". Update from https://quarto.org/docs/get-started/.",
      call. = FALSE
    )
  }
  quarto
}
