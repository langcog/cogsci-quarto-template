test_that("create_paper() writes a paper, a bibliography and the extension", {
  document <- local_paper()
  dir <- dirname(document)

  expect_equal(basename(document), "paper.qmd")
  expect_true(file.exists(document))
  expect_true(file.exists(file.path(dir, "references.bib")))
  # Every file of the extension has to survive R CMD build.
  expect_setequal(
    list.files(file.path(dir, "_extensions", "cogsci"), recursive = TRUE),
    c(
      "_extension.yml", "cogsci.lua", "cogsci-floats.lua",
      "cogsci.sty", "cogsci-template.tex",
      "typst-template.typ", "typst-show.typ", "page.typ", "biblio.typ",
      "fonts/GUST-FONT-LICENSE.txt",
      paste0("fonts/texgyretermes-", c("regular", "bold", "italic", "bolditalic", "math"), ".otf")
    )
  )

  lines <- readLines(document)
  expect_true("format: cogsci-pdf" %in% lines)
  expect_true("anonymize: true" %in% lines)
})

test_that("create_paper() can start a Typst paper and a two-page summary", {
  lines <- readLines(local_paper(format = "typst"))
  expect_true("format: cogsci-typst" %in% lines)
  expect_false(any(grepl("change this to cogsci-typst", lines)))

  lines <- readLines(local_paper(type = "summary"))
  expect_true("two-page-summary: true" %in% lines)
  expect_false(any(grepl("^abstract:", lines)))
})

test_that("create_paper() does not overwrite an existing paper", {
  document <- local_paper()
  writeLines("my work", document)
  expect_error(
    suppressMessages(create_paper(dirname(document), open = FALSE)),
    "Not overwriting"
  )
  expect_equal(readLines(document), "my work")
})

test_that("use_cogsci_extension() replaces an old copy of the extension", {
  dir <- tempfile("cogsci-")
  dir.create(file.path(dir, "_extensions", "cogsci"), recursive = TRUE)
  on.exit(unlink(dir, recursive = TRUE))
  writeLines("old", file.path(dir, "_extensions", "cogsci", "stale.lua"))

  expect_message(use_cogsci_extension(dir), "Installed the cogsci extension")
  expect_false(file.exists(file.path(dir, "_extensions", "cogsci", "stale.lua")))
  expect_true(file.exists(file.path(dir, "_extensions", "cogsci", "cogsci.lua")))
  expect_error(use_cogsci_extension(file.path(dir, "nowhere")), "does not exist")
})

test_that("the RStudio project template maps its menu choices", {
  dir <- file.path(tempfile("cogsci-"), "talk")
  on.exit(unlink(dirname(dir), recursive = TRUE))
  suppressMessages(
    cogsciquarto:::create_paper_project(dir, type = "Two-page summary", format = "Typst")
  )
  lines <- readLines(file.path(dir, "talk.qmd"))
  expect_true("two-page-summary: true" %in% lines)
  expect_true("format: cogsci-typst" %in% lines)
})
