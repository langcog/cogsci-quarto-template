# Copy the Quarto extension and the starter files from the top of the
# repository, where Quarto looks for them, into inst/quarto, where the R
# package ships them. Run this after changing either:
#
#   Rscript dev/sync.R
#
# tests/testthat/test-bundle.R fails if the two copies differ.

if (!file.exists("DESCRIPTION") || !dir.exists("_extensions/cogsci")) {
  stop("Run this from the top of the repository.")
}

unlink("inst/quarto/_extensions", recursive = TRUE)
dir.create("inst/quarto/_extensions", recursive = TRUE)
file.copy("_extensions/cogsci", "inst/quarto/_extensions", recursive = TRUE)
file.copy(c("template.qmd", "references.bib"), "inst/quarto", overwrite = TRUE)

message("inst/quarto is up to date.")
