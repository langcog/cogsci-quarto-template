$if(bibliography)$
$if(csl)$
#set bibliography(style: "$csl$")
$elseif(bibliographystyle)$
#set bibliography(style: "$bibliographystyle$")
$endif$
$for(cogsci-nocite)$
#cite(label($it$), form: none)
$endfor$

#bibliography(($for(bibliography)$"$bibliography$"$sep$, $endfor$)$if(cogsci-nocite-all)$, full: true$endif$)
$endif$
