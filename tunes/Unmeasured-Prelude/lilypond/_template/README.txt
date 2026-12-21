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

LeRoux-Dminor-02: wrong key in the generated SVGs

Symptom: the trainer said E minor, but the SVG showed G minor.
Cause: generate.ps1 treats the folder names (c, e, g, …) as major keys. Minor phrases must therefore use their relative major as the source pitch in \transpose SOURCE SOURCE. LeRoux-Dminor-02 had \transpose d d instead of the relative major, F.
Fix: change it to \transpose f f on both lines (the treble and bass staves). The same rule gives bes bes for G minor and f f for D minor. A major key uses its own tonic, such as g g.
Octave: I briefly shifted the notes down an octave because the phrase looked high. That pushed the low keys too low, so I reverted it. The generator already takes the shortest route to each key, so leave the notes at their original register.
Regenerate: run .\generate.ps1 LeRoux-Dminor-02 from tunes/Unmeasured-Prelude/lilypond/_template. Don't run two generations of the same phrase at once, because they share one temp folder and collide.
