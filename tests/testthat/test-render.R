# These render real papers, so they need Quarto, and the first run downloads
# the official Typst package. The Typst format is used because it needs no
# LaTeX installation.

status_of <- function(checks, name) {
  checks$status[checks$check == name]
}

test_that("a new paper renders anonymized and passes the checks", {
  skip_if_cannot_render()
  document <- local_paper(format = "typst")
  pdf <- render_or_skip(document)

  expect_true(file.exists(pdf))
  checks <- check_submission(pdf)
  expect_s3_class(checks, "cogsci_check")
  expect_true(all(checks$status == "pass"), info = paste(checks$message, collapse = "\n"))
  expect_output(print(checks), "No problems found")

  # The same PDF is not a final submission.
  expect_equal(status_of(check_submission(pdf, stage = "final"), "Authors"), "fail")
})

test_that("the camera-ready version shows authors and acknowledgments", {
  skip_if_cannot_render()
  document <- local_paper(format = "typst")
  pdf <- render_or_skip(document, anonymize = FALSE, output_file = "final.pdf")

  expect_equal(basename(pdf), "final.pdf")
  expect_true(file.exists(pdf))
  # Rendering under another name leaves an earlier PDF alone.
  writeLines("earlier", file.path(dirname(pdf), "paper.pdf"))
  render_paper(document, anonymize = TRUE, output_file = "anonymized.pdf", quiet = TRUE)
  expect_equal(readLines(file.path(dirname(pdf), "paper.pdf")), "earlier")
  expect_true(file.exists(file.path(dirname(pdf), "anonymized.pdf")))
  text <- paste(pdftools::pdf_text(pdf), collapse = "\n")
  expect_match(text, "Author N. One (a1@uni.edu)", fixed = TRUE)
  expect_match(text, "Acknowledgments", fixed = TRUE)

  expect_true(all(check_submission(pdf, stage = "final")$status == "pass"))
  expect_equal(status_of(check_submission(pdf, stage = "initial"), "Anonymization"), "fail")
})

test_that("a paper that is too long fails the length check", {
  skip_if_cannot_render()
  document <- local_paper(format = "typst")
  lines <- readLines(document)
  section <- which(lines == "# Declaration of Generative AI Use")
  filler <- rep(c(paste(rep("All work and no play makes a long paper.", 40), collapse = " "), ""), 90)
  writeLines(c(lines[seq_len(section - 1)], filler, lines[section:length(lines)]), document)
  pdf <- render_or_skip(document)

  checks <- check_submission(pdf)
  expect_equal(status_of(checks, "Length"), "fail")
  expect_output(print(checks), "1 failed")
})

test_that("a two-page summary renders with authors and no abstract", {
  skip_if_cannot_render()
  document <- local_paper(type = "summary", format = "typst")
  pdf <- render_or_skip(document)

  text <- paste(pdftools::pdf_text(pdf), collapse = "\n")
  expect_match(text, "Author N. One (a1@uni.edu)", fixed = TRUE)
  expect_no_match(text, "Abstract", fixed = TRUE)
  expect_true(all(check_submission(pdf, type = "summary")$status == "pass"))
})

test_that("render_paper() and check_submission() reject bad input", {
  expect_error(render_paper(file.path(tempdir(), "no-such-paper.qmd")), "Cannot find")
  skip_if_not_installed("pdftools")
  expect_error(check_submission(file.path(tempdir(), "no-such-paper.pdf")), "Cannot find")
})
