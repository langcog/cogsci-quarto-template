#show: cogsci.with(
$if(title)$
  title: [$title$],
$endif$
$if(anonymize)$
$else$
$if(by-author)$
  author-info: format-authors(
    authors: (
$for(by-author)$
      (
        name: [$it.name.literal$],
$if(it.cogsci-email)$
        email: [$it.cogsci-email$],
$endif$
$if(it.affiliations)$
        super: [$for(it.affiliations)$$it.number$$sep$,$endfor$],
$endif$
      ),
$endfor$
    ),
    affiliations: (
$for(affiliations)$
      (super: [$it.number$], affil: [$if(it.department)$$it.department$, $endif$$it.name$]),
$endfor$
    ),
  ),
$endif$
$endif$
$if(abstract)$
  abstract: [$abstract$],
$elseif(two-page-summary)$
$if(summary-abstract-heading)$
$else$
  // Summaries have no abstract. Left unset, the package prints an empty
  // "Abstract" heading, as the official Typst sample does; the submission
  // rules and the official LaTeX sample have none.
  abstract: none,
$endif$
$endif$
$if(cogsci-keywords)$
  keywords: ($for(cogsci-keywords)$$it$, $endfor$),
$endif$
  anonymize: $if(anonymize)$true$else$false$endif$,
  hyphenate: $if(hyphenate)$true$else$false$endif$,
$if(cogsci-a4)$
  // The left and top margins are fixed; the right and bottom ones follow from
  // the 7in x 9.25in text block.
  page-kwargs: (
    paper: "a4",
    margin: (left: 0.75in, right: 210mm - 7.75in, top: 1in, bottom: 297mm - 10.25in),
  ),
$endif$
)

// Quarto writes captions as `[\n text \n]`, which puts a second space after the
// "Figure 1:" separator. Rebuild the caption without the stray spaces.
#let cogsci-trim(body) = {
  if body.has("children") {
    let children = body.children
    while children.len() > 0 and children.first() == [ ] {
      children = children.slice(1)
    }
    while children.len() > 0 and children.last() == [ ] {
      children = children.slice(0, -1)
    }
    children.join()
  } else {
    body
  }
}
#show figure.caption: it => {
  if it.body.has("children") and it.body.children.len() > 0 and it.body.children.first() == [ ] {
    block[#it.supplement~#context it.counter.display(it.numbering)#it.separator#cogsci-trim(it.body)]
  } else {
    it
  }
}

// Quarto gives its cross-referenceable floats their own figure kinds, so the
// package's table rules (which match `kind: table`) have to be repeated here.
#show figure.where(kind: "quarto-float-tbl"): set block(above: 21pt, below: 22.5pt)
#show figure.where(kind: "quarto-float-tbl"): set figure(gap: 10pt)
