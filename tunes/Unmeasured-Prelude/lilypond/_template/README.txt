UNMEASURED PRELUDE - generating the SVGs

From the repo root:
  cd .\tunes\Unmeasured-Prelude\lilypond\_template
  powershell -ExecutionPolicy Bypass -File .\generate.ps1 DAnglebert-Gminor-01
  (one key only, for a quick test:  ... generate.ps1 DAnglebert-Gminor-01 ees)

Source:  ..\sources\DAnglebert-Gminor-01.ly   (must contain "\transpose bes TARGET")
Output:  ..\DAnglebert-Gminor-01\<key>\<wide|medium|narrow>\stage1.svg / stage5.svg
         15 keys x 3 layouts x 2 stages = 90 SVGs

Layout widths / horizontal spacing are in $Layouts at the top of the loop section of generate.ps1.
Line breaks are automatic (invisible \bar "" points in the "brk" voice); custodes are drawn at line ends.
