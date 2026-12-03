# cogsciquarto 1.0.0

A new package for writing CogSci papers in Quarto, replacing the `cogsci2016`
R Markdown package. It follows the 2027 submission rules and the official
2027 templates (`cogsci.sty` 2.2027.0 and the `cogsci-conference` 0.1.3 Typst
package).

* Two Quarto formats, `cogsci-pdf` (LaTeX) and `cogsci-typst` (Typst), for
  six-page papers and two-page summaries. Both reproduce the official sample
  PDFs exactly; `dev/fidelity/check.sh` tests this.
* Papers are anonymized by default: `anonymize: true` replaces the author
  line, keeps author names out of the PDF metadata, and leaves out the
  Acknowledgments section. `anonymize: false` gives the camera-ready version.
* `two-page-summary: true` gives the two-page summary format used for
  symposia, workshops and tutorials.
* Figures and tables follow the official template. `column: page` sets one
  across both columns, and `fig-pos` and `tbl-pos` float one to the top or
  bottom of a column.
* `create_paper()` starts a paper, also available as an RStudio project
  template. `use_cogsci_extension()` adds or updates the extension in an
  existing directory.
* `render_paper()` renders the anonymized or the camera-ready version without
  editing the paper.
* `check_submission()` checks a rendered PDF against the page limit,
  anonymization, abstract length, the declaration of generative AI use, paper
  size and font embedding.
* The extension can be used without R: `quarto use template langcog/cogsci-quarto-template`.

The R Markdown format `cogsci2016::cogsci_paper` has been removed. The README
describes how to move a paper over. The last version of `cogsci2016` remains
available at commit `1646e8d`.

# cogsci2016 1.0

* Anonymized submissions, a requirement from CogSci 2019, using an updated
  `cogsci.sty`. Uncommenting `final-submission: \cogscifinalcopy` in the
  header produced the de-anonymized version.
* Added `yaml`, `tools` and `utils` as dependencies, and `cogsci.sty`,
  `apacite.sty` and `apacite.bst` to the template files.

# cogsci2016 0.9

* Initial package release.
