# The extension lives at the top of the repository (for `quarto use template`)
# and is copied into inst/quarto (for the R package) by dev/sync.R. This only
# runs from a source checkout, where both copies are present.
test_that("the bundled extension matches the one at the top of the repository", {
  root <- test_path("..", "..")
  skip_if_not(dir.exists(file.path(root, "_extensions", "cogsci")), "not a source checkout")

  hashes <- function(dir) {
    files <- sort(list.files(dir, recursive = TRUE))
    stats::setNames(unname(tools::md5sum(file.path(dir, files))), files)
  }
  expect_identical(
    hashes(system.file("quarto", "_extensions", "cogsci", package = "cogsciquarto")),
    hashes(file.path(root, "_extensions", "cogsci")),
    info = "Run `Rscript dev/sync.R`."
  )
  for (file in c("template.qmd", "references.bib")) {
    expect_identical(
      unname(tools::md5sum(system.file("quarto", file, package = "cogsciquarto"))),
      unname(tools::md5sum(file.path(root, file))),
      info = "Run `Rscript dev/sync.R`."
    )
  }
})
