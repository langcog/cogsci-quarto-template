# CogSci papers in Quarto

Write a submission to the [Annual Meeting of the Cognitive Science
Society](https://cognitivesciencesociety.org/submissions/) in
[Quarto](https://quarto.org), with your analysis code in the paper.

This repository is a Quarto extension and an R package, `cogsciquarto`, that
wraps it. It replaces the `cogsci2016` R Markdown package.

- Two formats, **`cogsci-pdf`** (LaTeX) and **`cogsci-typst`**
  ([Typst](https://typst.app)), covering six-page papers and two-page
  summaries.
- Both are built on the [official 2027 style
  files](https://github.com/neilbramley/cogscisoc) and reproduce the official
  sample PDFs word for word, position for position. CogSci desk-rejects papers
  that deviate from the template, so this is [tested](#how-this-relates-to-the-official-templates).
- Anonymized by default. One setting switches between the initial submission
  and the camera-ready version.
- `check_submission()` checks the rendered PDF against the page limit and the
  other rules that are easy to trip over.

## Getting started

You need [Quarto](https://quarto.org/docs/get-started/) 1.9 or later.

**With R.** Install the package and start a paper:

```r
# install.packages("remotes")
remotes::install_github("langcog/cogsci-quarto-template")

cogsciquarto::create_paper("my-paper")
```

In RStudio you can instead use *File > New Project > New Directory > CogSci
Paper (Quarto)*.

**Without the R package.** Ask Quarto for the template:

```bash
quarto use template langcog/cogsci-quarto-template
```

Either way you get a directory with a starter paper (`my-paper.qmd`), an
example bibliography (`references.bib`) and the extension (`_extensions/`).
Write in the `.qmd` file and render it with the Render button in RStudio or
Positron, or from the command line:

```bash
quarto render my-paper.qmd
```

The starter paper has R code chunks, so rendering it needs R with the
`knitr`, `rmarkdown` and `ggplot2` packages. Replace the chunks with Python
or Julia ones, or delete them, if you work in something else.

### LaTeX or Typst?

The two formats give the same layout. Pick one on the `format` line of your
paper, and change your mind whenever you like.

| | `cogsci-pdf` | `cogsci-typst` |
|---|---|---|
| Typeset by | LaTeX (pdfLaTeX, biblatex and biber) | Typst |
| You need | A LaTeX distribution: `quarto install tinytex` | Nothing more. Typst comes with Quarto; the first render downloads the official style package |
| Speed | Tens of seconds | A second or two |
| Choose it if | You want raw LaTeX in your paper, or your co-authors expect a `.tex` file (add `keep-tex: true`) | You want fast rendering and no LaTeX installation |

## Initial and final submissions

Papers are reviewed double-blind. While the header of your paper says

```yaml
anonymize: true
```

the author line is replaced by "Anonymous CogSci submission", no author names
are written to the PDF's metadata, and the Acknowledgments section is left
out. Keep your real author details in the header throughout. For the
camera-ready version, change the setting to `false`.

You can also render either version without editing the paper:

```r
library(cogsciquarto)
render_paper("my-paper.qmd", anonymize = TRUE,  output_file = "my-paper-anonymized.pdf")
render_paper("my-paper.qmd", anonymize = FALSE, output_file = "my-paper-final.pdf")
```

```bash
quarto render my-paper.qmd -M anonymize:false
```

Anonymizing the text itself (self-citations, links to repositories, file
names in figures) is still up to you.

## Checking your paper

```r
check_submission("my-paper.pdf")                   # initial submission
check_submission("my-paper.pdf", stage = "final")  # camera-ready
```

```
CogSci submission check: my-paper.pdf (six-page paper, initial submission)
[ ok ] Paper size: US letter.
[ ok ] Length: The text ends on page 6 of 6 (8 pages in all).
[ ok ] Anonymization: No author line, author metadata or acknowledgments.
       Check the text and any links for identifying details yourself.
[ ok ] Abstract: About 143 words (limit 150).
[ ok ] AI declaration: "Declaration of Generative AI Use" section found.
[warn] Fonts: Not embedded: Helvetica. These usually come from figures. ...
0 failed, 1 to look at.
```

The rules it checks, as of the 2027 call:

- **Six pages** for the paper. Only the declaration of generative AI use, the
  acknowledgments (camera-ready version only) and the references may run past
  page six, without limit.
- **Two pages** for a two-page summary, everything included.
- An **abstract** of at most 150 words.
- A section titled **Declaration of Generative AI Use**, in both the initial
  and the final submission, describing any use of AI tools.
- **US letter** paper (A4 is accepted "if you must").

The checks read the text of the PDF and are approximate. The [submissions
page](https://cognitivesciencesociety.org/submissions/) has the rules and the
deadlines, and the final word.

## Options

Set these in the header of your paper.

| Option | Default | |
|---|---|---|
| `format` | | `cogsci-pdf` or `cogsci-typst` |
| `anonymize` | `true` | `false` for the camera-ready version |
| `two-page-summary` | `false` | `true` for symposia, workshops and tutorials. Summaries are never anonymized and have no abstract |
| `papersize` | `letter` | `a4` if you must. The text block stays the same size |
| `hyphenate` | `true` | `false` turns hyphenation off, which helps when proofreading |

Authors and affiliations use [Quarto's standard
fields](https://quarto.org/docs/journals/authors.html). CogSci prints only
the corresponding author's email address, so mark that author with
`corresponding: true`; other email addresses are left out.

```yaml
author:
  - name: Author N. One
    email: a1@uni.edu
    corresponding: true
    affiliations:
      - ref: hyp
affiliations:
  - id: hyp
    department: Department of Hypothetical Sciences
    name: University of Illustrations
```

For a two-page summary, start from
[`inst/quarto/summary.qmd`](inst/quarto/summary.qmd), or use
`create_paper("my-symposium", type = "summary")`.

## Figures and tables

A code chunk whose label starts with `fig-` or `tbl-` becomes a numbered
figure or table that you can refer to as `@fig-label` or `@tbl-label`.
Captions go below figures and above tables, as the template requires.

````markdown
```{r}
#| label: fig-results
#| fig-cap: "Accuracy by condition."
#| fig-width: 3.3
#| fig-height: 2.5
ggplot(d, aes(condition, accuracy)) + geom_boxplot()
```
````

| Chunk option | |
|---|---|
| `fig-width`, `fig-height` | Size in inches. A column is 3.375 inches wide and the default is 3.3 by 2.5. Draw figures at the size they are printed, so that text in them stays legible |
| `column: page` | Sets the figure or table across both columns, at the top of a page. A page is 7 inches wide |
| `fig-pos`, `tbl-pos` | `t` or `b` floats it to the top or bottom of a column. By default it stays where you wrote it |
| `column: page` with `fig-pos: b` | In `cogsci-typst`, sets it across the bottom of the page instead. LaTeX has no such placement, so `cogsci-pdf` keeps it at the top |
| `fig-subcap`, `layout-ncol` | [Subfigures](https://quarto.org/docs/authoring/figures.html#subfigures) |

The two formats place two-column figures a little differently. LaTeX never
puts one on the page where it is written, so it lands at the top of the next
page. Typst puts it at the top of the page where it is written, which on the
first page means between the title and the abstract: write it later in the
paper, or give it `fig-pos: b`.

Tables written in Markdown or produced by `knitr::kable()` work in both
formats. Packages that write their own LaTeX or HTML (`kableExtra`, `gt`
and so on) work only as far as they support the format you render to.

**Fonts in figures.** R's default PDF graphics device does not embed fonts,
which shows up in `check_submission()` as "Not embedded: Helvetica" for
`cogsci-pdf` papers. To embed them, add this to the header of your paper (on
macOS it needs [XQuartz](https://www.xquartz.org)):

```yaml
knitr:
  opts_chunk:
    dev: cairo_pdf
```

## References

Put your references in a BibTeX file and name it in the header
(`bibliography: references.bib`). Cite with `@key` or `[@key]`. Both formats
produce APA 7 references, sorted and formatted for you: `cogsci-pdf` with
biblatex-apa and biber, as in the official LaTeX template, and
`cogsci-typst` with Typst's built-in APA style.

The two read `.bib` files a little differently. If an entry looks wrong in
`cogsci-typst`, compare it with the official [Typst bibliography
examples](https://github.com/neilbramley/cogscisoc/blob/main/typst/cogsci_bibliography_template.bib),
which show how to write each entry type so that Typst formats it correctly.

## Updating

To update the extension in an existing paper, update the R package and run
`cogsciquarto::use_cogsci_extension()` in the paper's directory, or run:

```bash
quarto update extension langcog/cogsci-quarto-template
```

## Coming from cogsci2016

The R Markdown format, `cogsci2016::cogsci_paper`, is gone. To move a paper
over, rename it from `.Rmd` to `.qmd`, run
`cogsciquarto::use_cogsci_extension()` next to it, and change the header:

| cogsci2016 | Now |
|---|---|
| `output: cogsci2016::cogsci_paper` | `format: cogsci-pdf` |
| `author-information:` with raw LaTeX | `author:` and `affiliations:` lists, as above |
| `final-submission: \cogscifinalcopy` | `anonymize: false` |
| `keywords:` as one string | `keywords:` as a list |
| `csl: apa6.csl` | Not needed |
| `fig.env = "figure*"` | `column: page` |
| `fig.pos = "tb"` | `fig-pos: t` |

The last version of the old package can still be installed with
`remotes::install_github("langcog/cogsci-quarto-template@1646e8d")`.

## How this relates to the official templates

The formats do not reimplement the CogSci layout. They hand your paper to the
official style files:

- `cogsci-pdf` uses the official `cogsci.sty` (version 2.2027.0), included
  here unchanged, with a document template that mirrors the official `.tex`
  sample.
- `cogsci-typst` imports the official Typst package,
  [`cogsci-conference`](https://typst.app/universe/package/cogsci-conference)
  0.1.3.

[`dev/fidelity`](dev/fidelity) holds the official sample paper and two-page
summary written as Quarto documents. `dev/fidelity/check.sh` renders them
through both formats, anonymized and not, and compares the position of every
word with the official PDFs. All six comparisons match to within 0.1 point,
and this runs on every change.

One deliberate difference: the official Typst sample of the two-page summary
prints an empty "Abstract" heading. The submission rules say summaries have
no abstract, and the official LaTeX sample has none, so `cogsci-typst` leaves
the heading out. (`summary-abstract-heading: true` puts it back.)

To move to a new version of the official templates, replace
`_extensions/cogsci/cogsci.sty`, update the version of the Typst package in
`_extensions/cogsci/typst-template.typ`, run the fidelity check, and run
`Rscript dev/sync.R` to copy the extension into the R package.

## Credits

Kyle MacDonald wrote the original `cogsci2016` package. The official LaTeX,
Typst and Word templates are maintained for the Cognitive Science Society at
[neilbramley/cogscisoc](https://github.com/neilbramley/cogscisoc); the Typst
package is by Dae Houlihan. The bundled TeX Gyre Termes fonts are distributed
under the GUST Font License.
