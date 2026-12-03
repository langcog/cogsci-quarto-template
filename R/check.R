#' Check a rendered paper against the CogSci submission rules
#'
#' Reads a rendered PDF and checks the things that most often go wrong: the
#' page limit, anonymization, the abstract length, the declaration of
#' generative AI use, the paper size, and fonts that are not embedded.
#'
#' The checks read the text of the PDF, so they are approximate: treat a
#' failure as a prompt to look, and a clean result as necessary but not
#' sufficient. The submission site has the final word.
#'
#' The page limit is checked as follows. A six-page paper may run past six
#' pages only with the declaration of generative AI use, the acknowledgments
#' (camera-ready version only) and the references, so the first of those
#' headings has to appear by the top of page seven. A two-page summary may
#' not be longer than two pages in total.
#'
#' @param pdf Path to the rendered PDF.
#' @param type `"paper"` for a six-page paper (the default) or `"summary"`
#'   for a two-page summary.
#' @param stage `"initial"` for the anonymized submission (the default) or
#'   `"final"` for the camera-ready version. Ignored for summaries, which are
#'   never anonymized.
#'
#' @return A data frame with one row per check and the columns `check`,
#'   `status` (`"pass"`, `"warn"` or `"fail"`) and `message`. It prints as a
#'   short report.
#' @export
#' @examples
#' \dontrun{
#' render_paper("my-paper.qmd")
#' check_submission("my-paper.pdf")
#'
#' render_paper("my-paper.qmd", anonymize = FALSE)
#' check_submission("my-paper.pdf", stage = "final")
#' }
check_submission <- function(pdf,
                             type = c("paper", "summary"),
                             stage = c("initial", "final")) {
  type <- match.arg(type)
  stage <- match.arg(stage)
  if (!requireNamespace("pdftools", quietly = TRUE)) {
    stop("check_submission() needs the pdftools package: install.packages(\"pdftools\").",
         call. = FALSE)
  }
  if (!file.exists(pdf)) {
    stop("Cannot find '", pdf, "'.", call. = FALSE)
  }

  info <- pdftools::pdf_info(pdf)
  lines <- pdf_lines(pdftools::pdf_data(pdf))

  results <- list(
    check_page_size(pdftools::pdf_pagesize(pdf)),
    check_length(lines, info$pages, type),
    check_anonymity(lines, info, type, stage)
  )
  if (type == "paper") {
    results <- c(results, list(check_abstract(lines), check_declaration(lines)))
  }
  results <- c(results, list(check_fonts(pdftools::pdf_fonts(pdf))))

  results <- do.call(rbind, results)
  attr(results, "description") <- paste0(
    basename(pdf), " (",
    if (type == "summary") {
      "two-page summary"
    } else {
      paste0("six-page paper, ", if (stage == "initial") "initial submission" else "final submission")
    },
    ")"
  )
  class(results) <- c("cogsci_check", "data.frame")
  results
}

#' @export
print.cogsci_check <- function(x, ...) {
  cat("CogSci submission check: ", attr(x, "description"), "\n", sep = "")
  labels <- c(pass = "[ ok ]", warn = "[warn]", fail = "[FAIL]")
  for (i in seq_len(nrow(x))) {
    text <- paste0(x$check[i], ": ", x$message[i])
    cat(strwrap(text, width = 0.9 * getOption("width"), exdent = 7,
                initial = paste0(labels[[x$status[i]]], " ")), sep = "\n")
  }
  n_fail <- sum(x$status == "fail")
  n_warn <- sum(x$status == "warn")
  cat(
    if (n_fail == 0 && n_warn == 0) {
      "No problems found."
    } else {
      paste0(n_fail, " failed, ", n_warn, " to look at.")
    },
    "\n",
    sep = ""
  )
  invisible(x)
}

result <- function(check, status, message) {
  data.frame(check = check, status = status, message = message, stringsAsFactors = FALSE)
}

# Text -----------------------------------------------------------------------

# One row per line of text within a column: page, column (1 = left,
# 2 = right), y (points from the top of the page) and text. Lines are in
# reading order. Text that spans both columns, such as the title, is split
# at the middle of the page, which does not matter for the checks below.
pdf_lines <- function(pages) {
  out <- vector("list", length(pages))
  for (p in seq_along(pages)) {
    words <- pages[[p]]
    if (is.null(words) || nrow(words) == 0) {
      next
    }
    middle <- COLUMN_BOUNDARY
    words$column <- ifelse(words$x + words$width / 2 < middle, 1L, 2L)
    words <- words[order(words$column, words$y, words$x), ]
    # Words on one line share a baseline, give or take a few points for
    # superscripts and font changes.
    new_line <- c(TRUE, diff(words$column) != 0 | diff(words$y) > 4)
    words$line <- cumsum(new_line)
    out[[p]] <- do.call(rbind, lapply(split(words, words$line), function(line) {
      line <- line[order(line$x), ]
      data.frame(
        page = p,
        column = line$column[1],
        y = min(line$y),
        text = paste(line$text, collapse = " "),
        stringsAsFactors = FALSE
      )
    }))
  }
  lines <- do.call(rbind, out)
  if (is.null(lines)) {
    lines <- data.frame(page = integer(), column = integer(), y = numeric(),
                        text = character(), stringsAsFactors = FALSE)
  }
  rownames(lines) <- NULL
  lines
}

# Row numbers of the lines that consist of exactly this heading.
find_heading <- function(lines, headings) {
  which(tolower(trimws(lines$text)) %in% tolower(headings))
}

# The gap between the columns is centered 4.25in from the left edge of the
# page, on US letter and on A4 (the left margin is 0.75in on both).
COLUMN_BOUNDARY <- 4.25 * 72

DECLARATION <- "Declaration of Generative AI Use"
ACKNOWLEDGMENTS <- c("Acknowledgments", "Acknowledgements", "Acknowledgment", "Acknowledgement")
REFERENCES <- "References"
ANONYMOUS <- "Anonymous CogSci submission"

# Checks ---------------------------------------------------------------------

check_page_size <- function(sizes) {
  is_size <- function(width, height) {
    all(abs(sizes$width - width) < 1.5 & abs(sizes$height - height) < 1.5)
  }
  if (is_size(612, 792)) {
    result("Paper size", "pass", "US letter.")
  } else if (is_size(595.28, 841.89)) {
    result("Paper size", "pass", "A4.")
  } else {
    result("Paper size", "fail", "The pages are neither US letter nor A4.")
  }
}

check_length <- function(lines, n_pages, type) {
  if (type == "summary") {
    if (n_pages <= 2) {
      return(result("Length", "pass", paste0(n_pages, " of 2 pages.")))
    }
    return(result("Length", "fail", paste0(
      "The summary is ", n_pages, " pages; everything, including references, ",
      "must fit on two."
    )))
  }

  back_matter <- find_heading(lines, c(DECLARATION, ACKNOWLEDGMENTS, REFERENCES))
  if (length(back_matter) == 0) {
    if (n_pages <= 6) {
      return(result("Length", "pass", paste0(n_pages, " pages.")))
    }
    return(result("Length", "warn", paste0(
      "The paper is ", n_pages, " pages and has no References heading, so the ",
      "six-page limit could not be checked."
    )))
  }

  first <- lines[min(back_matter), ]
  # The text may fill page six exactly, leaving the heading at the top of
  # page seven with nothing above it.
  starts_page_seven <- first$page == 7 && first$column == 1 &&
    !any(lines$page == 7 & lines$y < first$y - 4)
  if (first$page <= 6 || starts_page_seven) {
    body_pages <- if (starts_page_seven) 6 else first$page
    return(result("Length", "pass", paste0(
      "The text ends on page ", body_pages, " of 6 (", n_pages, " pages in all)."
    )))
  }
  result("Length", "fail", paste0(
    "The text runs onto page ", first$page, " before \"", first$text, "\". The ",
    "paper must fit on six pages; only the declaration of generative AI use, ",
    "acknowledgments and references may go beyond."
  ))
}

check_anonymity <- function(lines, info, type, stage) {
  # The title and author lines span both columns, so put the two halves of
  # each line back together. They sit above the text, which starts 2.75in
  # down the first page.
  top <- lines[lines$page == 1 & lines$y < 2.7 * 72, ]
  top <- paste(top$text[order(top$y, top$column)], collapse = " ")
  anonymous <- grepl(ANONYMOUS, top, fixed = TRUE)

  if (type == "summary" || stage == "final") {
    if (anonymous) {
      return(result("Authors", "fail", paste0(
        "The author line reads \"", ANONYMOUS, "\". ",
        if (type == "summary") {
          "Two-page summaries are not anonymized."
        } else {
          "Set `anonymize: false` for the final submission."
        }
      )))
    }
    return(result("Authors", "pass", "The author line is shown."))
  }

  problems <- character()
  if (!anonymous) {
    problems <- c(problems, paste0(
      "the author line is not \"", ANONYMOUS, "\" (set `anonymize: true`)"
    ))
  }
  # The official Typst package records the author as "Anonymous".
  author <- info$keys$Author
  if (!is.null(author) && nzchar(trimws(author)) && !grepl("^anonymous", tolower(trimws(author)))) {
    problems <- c(problems, paste0("the PDF metadata names the author (\"", author, "\")"))
  }
  if (length(find_heading(lines, ACKNOWLEDGMENTS)) > 0) {
    problems <- c(problems, "there is an Acknowledgments section")
  }
  if (length(problems) > 0) {
    return(result("Anonymization", "fail", paste0(
      "Not anonymized: ", paste(problems, collapse = "; "), "."
    )))
  }
  result("Anonymization", "pass", paste0(
    "No author line, author metadata or acknowledgments. Check the text and ",
    "any links for identifying details yourself."
  ))
}

check_abstract <- function(lines) {
  first_page <- lines[lines$page == 1, ]
  start <- find_heading(first_page, "Abstract")
  end <- grep("^Keywords:", first_page$text)
  if (length(start) == 0 || length(end) == 0 || end[1] <= start[1] + 1) {
    return(result("Abstract", "warn", "Could not find an abstract followed by keywords."))
  }
  text <- first_page$text[(start[1] + 1):(end[1] - 1)]
  # Rejoin words hyphenated across lines so they are counted once.
  # (Typst marks those breaks with a soft hyphen.)
  text <- gsub("(-|\u00ad) ", "", paste(text, collapse = " "))
  n <- length(strsplit(trimws(text), "\\s+")[[1]])
  if (n > 150) {
    return(result("Abstract", "warn", paste0(
      "About ", n, " words; the limit is 150."
    )))
  }
  result("Abstract", "pass", paste0("About ", n, " words (limit 150)."))
}

check_declaration <- function(lines) {
  if (length(find_heading(lines, DECLARATION)) > 0) {
    return(result("AI declaration", "pass", paste0("\"", DECLARATION, "\" section found.")))
  }
  result("AI declaration", "warn", paste0(
    "No \"", DECLARATION, "\" section. Use of AI tools must be described in a ",
    "section with this title, in both the initial and the final submission."
  ))
}

check_fonts <- function(fonts) {
  missing <- unique(fonts$name[!fonts$embedded])
  if (length(missing) == 0) {
    return(result("Fonts", "pass", "All fonts are embedded."))
  }
  result("Fonts", "warn", paste0(
    "Not embedded: ", paste(missing, collapse = ", "), ". These usually come from ",
    "figures. For R plots, add `knitr: {opts_chunk: {dev: cairo_pdf}}` to the ",
    "header of your document, or use the cogsci-typst format."
  ))
}
