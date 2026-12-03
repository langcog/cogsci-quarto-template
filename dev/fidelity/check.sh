#!/usr/bin/env bash
# Render the official sample paper and 2-page summary through both Quarto
# formats and compare every word position with the official PDFs.
#
# Usage: dev/fidelity/check.sh /path/to/cogscisoc   (a clone of
#        https://github.com/neilbramley/cogscisoc)
set -euo pipefail
official="${1:?usage: check.sh /path/to/cogscisoc}"
cd "$(dirname "$0")"
status=0

run() { # qmd format anonymize official-pdf
  local name="$(basename "$1" .qmd)-$2.pdf"
  local out="out/$name"
  quarto render "$1" --to "cogsci-$2" -M "anonymize:$3" --output "$name" --quiet
  mkdir -p out && mv "$name" "$out"
  echo "== $out vs ${4#"$official"/}"
  python3 compare.py "$out" "$4" --tolerance 0.1 || status=1
}

run paper.qmd pdf false "$official/latex/cogsci_full_paper_template_deanonymized.pdf"
run paper.qmd typst false "$official/typst/cogsci_full_paper_template_deanonymized.pdf"
run paper-anonymized.qmd pdf true "$official/latex/cogsci_full_paper_template_anonymized.pdf"
run paper-anonymized.qmd typst true "$official/typst/cogsci_full_paper_template_anonymized.pdf"
run summary.qmd pdf false "$official/latex/cogsci_2page_short_summary_template.pdf"
run summary.qmd typst false "$official/typst/cogsci_2page_short_summary_template.pdf"

exit $status
