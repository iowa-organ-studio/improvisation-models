\version "2.24.0"

% crop the SVG to the music (same as -dcrop)
#(ly:set-option 'crop #t)

% =========================================================
% USER SETTINGS
% =========================================================



% Historical/original intavolatura lines, TOP TO BOTTOM.

% RH: soprano clef (C1)  -> lines C4 E4 G4 B4 D5
#(define RH-original
   '("D5" "B4" "G4" "E4" "C4"))

% LH: baritone clef (F3 on the middle line) -> lines B2 D3 F3 A3 C4
#(define LH-original
   '("C4" "A3" "F3" "D3" "B2"))


% Modern five-line staff, TOP TO BOTTOM.

#(define RH-modern
   '("F5" "D5" "B4" "G4" "E4"))

#(define LH-modern
   '("A3" "F3" "D3" "B2" "G2"))

%How to change the staff
 % % Prepare the OLD RH staff for the custos.
     % \prepareRHStaffChange #'("D5" "B4" "G4" "E4" "C4")
     % \break

     % % Change to the NEW RH staff for the following system.
     % \changeRHStaff #'("B4" "G4" "E4" "C4" "A3")


% Stage:
%
% 1 = fully modern
% 2 = almost modern
% 3 = intermediate
% 4 = almost historical
% 5 = historical

#(define stage 1)


% =========================================================
% PITCH FUNCTIONS
% =========================================================

#(define (pitch-in-list? pitch lst)
   (if (member pitch lst)
       #t
       #f))


#(define (pitch-letter-index pitch)
   (let ((letter
          (substring pitch 0 1)))
     (cond
       ((string=? letter "C") 0)
       ((string=? letter "D") 1)
       ((string=? letter "E") 2)
       ((string=? letter "F") 3)
       ((string=? letter "G") 4)
       ((string=? letter "A") 5)
       ((string=? letter "B") 6)
       (else
        (error "Unrecognized pitch" pitch)))))


#(define (pitch-octave pitch)
   (string->number
    (substring pitch 1)))


#(define (pitch-diatonic-number pitch)
   (+ (* 7 (pitch-octave pitch))
      (pitch-letter-index pitch)))


% The top line of the modern staff is assigned +4.
% Each diatonic step downward changes the position by 1.

#(define (pitch-position pitch modern)
   (+ 4
      (- (pitch-diatonic-number pitch)
         (pitch-diatonic-number
          (car modern)))))


% =========================================================
% LINE STATUS
% =========================================================

#(define (line-status pitch original modern)
   (cond
     ((and (pitch-in-list? pitch original)
           (pitch-in-list? pitch modern))
      '=)

     ((pitch-in-list? pitch modern)
      '+)

     ((pitch-in-list? pitch original)
      '-)

     (else
      'unknown)))


% =========================================================
% BUILD THE UNION OF TWO STAFF DEFINITIONS
% =========================================================

#(define (append-unique first second)
   (let loop ((remaining second)
              (result first))
     (if (null? remaining)
         result
         (let ((item (car remaining)))
           (if (member item result)
               (loop (cdr remaining) result)
               (loop (cdr remaining)
                     (append result (list item))))))))


#(define (sorted-pitches pitches modern)
   (sort
    pitches
    (lambda (a b)
      (> (pitch-position a modern)
         (pitch-position b modern)))))


% =========================================================
% FIND THE COMMON (=) LINES
% =========================================================

#(define (common-pitches original modern)
   (let loop ((remaining modern)
              (result '()))
     (if (null? remaining)
         result
         (let ((pitch (car remaining)))
           (if (pitch-in-list? pitch original)
               (loop (cdr remaining)
                     (append result (list pitch)))
               (loop (cdr remaining)
                     result))))))


% =========================================================
% FIND THE NON-COMMON (+ AND -) LINES
% =========================================================

#(define (extra-pitches original modern)
   (let ((all
          (append-unique original modern)))
     (sorted-pitches
      (filter
       (lambda (pitch)
         (not
          (and (pitch-in-list? pitch original)
               (pitch-in-list? pitch modern))))
       all)
      modern)))


% =========================================================
% STAFF COLORS
% =========================================================

#(define (gray value)
   (rgb-color value value value))


% +:
%
% Stage 1 = black
% Stage 2 = almost black
% Stage 3 = light gray
% Stage 4 = medium gray
% Stage 5 = invisible

#(define plus-gray
   (cond
     ((= stage 1) 0.00)
     ((= stage 2) 0.10)
     ((= stage 3) 0.33)
     ((= stage 4) 0.67)
     ((= stage 5) 1.00)
     (else
      (error "Stage must be 1 through 5"))))


% -:
%
% Stage 1 = invisible
% Stage 2 = almost invisible
% Stage 3 = light gray
% Stage 4 = dark gray
% Stage 5 = black

#(define minus-gray
   (cond
     ((= stage 1) 1.00)
     ((= stage 2) 0.90)
     ((= stage 3) 0.67)
     ((= stage 4) 0.33)
     ((= stage 5) 0.00)
     (else
      (error "Stage must be 1 through 5"))))


#(define plus-color
   (gray plus-gray))

#(define minus-color
   (gray minus-gray))

#(define equal-color
   (gray 0.00))


#(define (line-color pitch original modern)
   (let ((status
          (line-status pitch original modern)))
     (cond
       ((eq? status '+)
        plus-color)

       ((eq? status '-)
        minus-color)

       ((eq? status '=)
        equal-color)

       (else
        (gray 1.00)))))


% =========================================================
% GUIDE LINE
% =========================================================

#(define (make-guide x1 x2 y color thickness)
   (stencil-with-color
    (make-line-stencil thickness x1 y x2 y)
    color))


% =========================================================
% DRAW EXTRA LINES
% =========================================================

#(define (add-extra-guides base pitches original modern
                           x1 x2 thickness)
   (if (null? pitches)
       base
       (let* ((pitch
               (car pitches))

              (position
               (pitch-position pitch modern))

              (y
               (/ position 2.0))

              (color
               (line-color pitch original modern)))

         (add-extra-guides
          (ly:stencil-add
           base
           (make-guide
            x1 x2
            y
            color
            thickness))
          (cdr pitches)
          original
          modern
          x1
          x2
          thickness))))


% =========================================================
% ADAPTIVE STAFF STENCIL
% =========================================================

#(define (make-adaptive-staff-stencil original modern)
   (lambda (grob)
     (let* ((base
             (ly:staff-symbol::print grob))

            (x-ext
             (ly:stencil-extent base X))

            (x1
             (car x-ext))

            (x2
             (cdr x-ext))

            (thickness
             0.12)

            (extras
             (extra-pitches original modern)))

       (add-extra-guides
        base
        extras
        original
        modern
        x1
        x2
        thickness))))


% =========================================================
% ADAPTIVE STAFF LINE POSITIONS
% =========================================================

#(define (core-line-positions original modern)
   (sort
    (map
     (lambda (pitch)
       (pitch-position pitch modern))
     (common-pitches original modern))
    <))


% =========================================================
% ORIGINAL STAFF CHANGES AT SYSTEM BREAKS
%
% First prepare the OLD staff for the custos, then break,
% then change to the NEW staff for the following system.
%
% RH:
%   \prepareRHStaffChange #'(...)
%   \break
%   \changeRHStaff #'(...)
%
% LH:
%   \prepareLHStaffChange #'(...)
%   \changeLHStaff #'(...)
%
% The RH supplies the actual system break, so the LH does
% not need a second \break at the same musical point.
% =========================================================

#(define (original-line-positions original modern)
   (sort
    (map
     (lambda (pitch)
       (pitch-position pitch modern))
     original)
    <))


prepareRHStaffChange =
#(define-music-function
     (parser location original)
     (scheme?)
  #{
    \override Staff.Custos.ledger-positions =
      #(original-line-positions original RH-modern)
    \override Staff.Custos.no-ledgers = ##f
  #})


prepareLHStaffChange =
#(define-music-function
     (parser location original)
     (scheme?)
  #{
    \override Staff.Custos.ledger-positions =
      #(original-line-positions original LH-modern)
    \override Staff.Custos.no-ledgers = ##f
  #})


changeRHStaff =
#(define-music-function
     (parser location original)
     (scheme?)
  #{
    \stopStaff
    \override Staff.StaffSymbol.line-positions =
      #(core-line-positions original RH-modern)
    \override Staff.StaffSymbol.line-count =
      #(length (core-line-positions original RH-modern))
    \override Staff.StaffSymbol.stencil =
      #(make-adaptive-staff-stencil original RH-modern)
    \startStaff
  #})


changeLHStaff =
#(define-music-function
     (parser location original)
     (scheme?)
  #{
    \stopStaff
    \override Staff.StaffSymbol.line-positions =
      #(core-line-positions original LH-modern)
    \override Staff.StaffSymbol.line-count =
      #(length (core-line-positions original LH-modern))
    \override Staff.StaffSymbol.stencil =
      #(make-adaptive-staff-stencil original LH-modern)
    \startStaff
  #})

% =========================================================
% CLEFS
% =========================================================

#(define (stacked-treble-and-c-clef grob)
   (let* ((g-clef
           (grob-interpret-markup grob
             #{
               \markup
               \scale #'(0.50 . 0.50)
               \musicglyph "clefs.G"
             #}))
          (c-clef
           (grob-interpret-markup grob
             #{
               \markup
               \scale #'(0.45 . 0.45)
               \musicglyph "clefs.C"
             #}))
          (c-clef-down
           (ly:stencil-translate-axis
            c-clef
            -2.0
            Y)))
     (ly:stencil-add
      g-clef
      c-clef-down)))


% (LH needs no stacked clef: the baritone F clef and the modern bass F clef
%  both sit on F3, so one bass clef serves both versions.)

% =========================================================
% UPPER STAFF
% =========================================================

#(define upper-staff-with-colored-lines
   (make-adaptive-staff-stencil
    RH-original
    RH-modern))


% =========================================================
% LOWER STAFF
% =========================================================

#(define lower-staff-with-colored-lines
   (make-adaptive-staff-stencil
    LH-original
    LH-modern))



% =========================================================
% PRELUDE MUSIC  (see HOW TO TWEAK)
% =========================================================
%% ============================================================================
%%  Unmeasured prelude, page 29, system 1  (music, in the key as printed: D minor)
%%
%%  HOW TO TWEAK
%%    stretch      horizontal spacing; everything scales (try 1.5 ... 3)
%%    \n  T P H D  a note: time T, pitch P, hold-curve length H (0 = no curve),
%%                 curve direction D (#UP or #DOWN).  Printed as a whole note.
%%    \nt          same, with a trill
%%    \ni T P D    a note with a curve coming IN from the left
%%    \at T { ... } any ordinary LilyPond music (the beamed runs and 8ths)
%%    Times are in 16ths, before `stretch`.  Notes with the same T line up.
%%    Each voiceX block is one "layer": notes in a layer must not overlap
%%    (a note + its curve occupies T ... T+H).  Move a note to another layer
%%    if you add one that overlaps.
%%    Slur look: see "slur settings" in prelude-score.ily
%% ============================================================================
#(define clock 0)
#(define stretch 2)
#(define in-width 6)          % length of a curve arriving from the left (base units)

resetClock = #(define-void-function () () (set! clock 0))

at = #(define-music-function (t m) (number? ly:music?)
  (let* ((tt (* t stretch))
         (gap (inexact->exact (round (- tt clock))))
         (len (inexact->exact (round (* 16 (ly:moment-main (ly:music-length m)))))))
    (if (< gap 0) (ly:warning "overlap at time ~a: move this note to another layer" t))
    (set! clock (+ (max tt clock) len))
    (make-music 'SequentialMusic 'elements
      (if (> gap 0)
          (list (make-music 'SkipMusic 'duration (ly:make-duration 4 0 gap 1)) m)
          (list m)))))

#(define (mk-note p len arts)
   (make-music 'EventChord 'elements
     (list (make-music 'NoteEvent 'pitch p
             'duration (ly:make-duration 4 0 (inexact->exact (round len)) 1) 'articulations arts))))
#(define (slur-ev span) (make-music 'SlurEvent 'span-direction span))
#(define (trill-ev) (make-music 'ArticulationEvent 'articulation-type 'trill))
#(define (nothing) (make-music 'SequentialMusic 'elements '()))

nn = #(define-music-function (t p h dir tr) (number? ly:pitch? number? number? boolean?)
  (let* ((len (if (> h 0) (* h stretch) (* 2 stretch)))
         (arts (append (if (> h 0) (list (slur-ev START)) '())
                       (if tr (list (trill-ev)) '())))
         (vis (mk-note p len arts))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    #{ \at #t
       { \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         \once \override Slur.direction = #dir
         #vis
         #(if (> h 0) #{ \hideNotes #end \unHideNotes #} (nothing)) } #}))
n  = #(define-music-function (t p h dir) (number? ly:pitch? number? number?) #{ \nn #t #p #h #dir ##f #})
nt = #(define-music-function (t p h dir) (number? ly:pitch? number? number?) #{ \nn #t #p #h #dir ##t #})

ni = #(define-music-function (t p dir) (number? ly:pitch? number?)
  (let* ((w (* in-width stretch))
         (start (mk-note p w (list (slur-ev START))))
         (vis (mk-note p (* 2 stretch) (list (slur-ev STOP)))))
    #{ \at #(- t in-width)
       { \once \override Slur.direction = #dir
         \hideNotes #start \unHideNotes
         \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         #vis } #}))



%% ---- ornaments: comma, trill, long-stroke trill --------------------------
%% comma style: 'stroke (slanted stroke like the original print) or 'glyph (font comma)
#(define comma-style 'stroke)
#(define (wave-path n amp w)   ; n half-waves
   (append '((moveto 0 0))
     (apply append
       (map (lambda (i) (let ((s (if (even? i) 1 -1)))
              (list (list 'rcurveto (* 0.33 w) (* s amp 1.35) (* 0.67 w) (* s amp 1.35) w 0))))
            (iota n)))))
#(define comma-markup-stroke
   (markup #:override '(thickness . 2.4) #:draw-line '(-0.42 . -0.95)))
#(define comma-markup-glyph (markup #:musicglyph "scripts.rcomma"))
#(define (comma-stencil grob)
   (grob-interpret-markup grob
     (if (eq? comma-style 'glyph) comma-markup-glyph comma-markup-stroke)))
#(define (trill-stencil grob)   ; wavy line, rising hook
   (grob-interpret-markup grob
     (markup #:path 0.12 (append (wave-path 6 0.28 0.38)
                                 '((rcurveto 0.1 0.3 0.3 0.45 0.55 0.55))))))
#(define (stroke-trill-stencil grob)  ; long vertical stroke, wavy tail
   (grob-interpret-markup grob
     (markup #:combine
       (#:path 0.14 '((moveto 0 0) (lineto 0 1.7)))
       (#:path 0.12 (append '((moveto 0.12 0.05)) (cdr (wave-path 5 0.12 0.28)))))))

#(define (lp-ev) (make-music 'ArticulationEvent 'articulation-type 'lineprall))
nl = #(define-music-function (t p h dir) (number? ly:pitch? number? number?)
  (let* ((len (if (> h 0) (* h stretch) (* 2 stretch)))
         (arts (append (if (> h 0) (list (slur-ev START)) '()) (list (lp-ev))))
         (vis (mk-note p len arts))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    #{ \at #t
       { \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         \once \override Slur.direction = #dir
         #vis
         #(if (> h 0) #{ \hideNotes #end \unHideNotes #} (nothing)) } #}))
hc = #(define-music-function (t1 t2 p dir r hl) (number? number? ly:pitch? number? number? number?)
  (let* ((len (inexact->exact (round (* (- t2 t1) stretch))))
         (start (mk-note p len (list (slur-ev START))))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    #{ \at #t1 { \once \override Slur.direction = #dir
                 \once \override Slur.ratio = #r
                 \once \override Slur.height-limit = #hl
                 \hideNotes #start #end \unHideNotes } #}))
#(define (pr-ev) (make-music 'ArticulationEvent 'articulation-type 'prall))
npr = #(define-music-function (t p h dir) (number? ly:pitch? number? number?)
  (let* ((len (if (> h 0) (* h stretch) (* 2 stretch)))
         (arts (append (if (> h 0) (list (slur-ev START)) '()) (list (pr-ev))))
         (vis (mk-note p len arts))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    #{ \at #t
       { \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         \once \override Slur.direction = #dir
         \once \override Script.direction = #dir
         #vis
         #(if (> h 0) #{ \hideNotes #end \unHideNotes #} (nothing)) } #}))
nprn = #(define-music-function (t p h dir) (number? ly:pitch? number? number?)
  (let* ((len (if (> h 0) (* h stretch) (* 2 stretch)))
         (arts (append (if (> h 0) (list (slur-ev START)) '()) (list (pr-ev))))
         (vis (mk-note p len arts))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    #{ \at #t
       { \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         \once \override Slur.direction = #dir
         \once \override Script.direction = #dir
         \once \omit Accidental
         #vis
         #(if (> h 0) #{ \hideNotes #end \unHideNotes #} (nothing)) } #}))
#(define (orn-music t p stencil xext)
   (let ((note (mk-note p 1 '())))
     #{ \at #t
        { \once \override NoteHead.stencil = #stencil
          \once \override NoteHead.X-extent = #xext
          \once \override Stem.stencil = ##f
          \once \override Flag.stencil = ##f
          \once \omit Accidental
          \once \omit Dots
          \once \override NoteHead.no-ledgers = ##t
          #note } #}))
cm  = #(define-music-function (t p) (number? ly:pitch?) (orn-music t p comma-stencil '(0 . 0.6)))
tr  = #(define-music-function (t p) (number? ly:pitch?) (orn-music t p trill-stencil '(0 . 2.6)))
str = #(define-music-function (t p) (number? ly:pitch?) (orn-music t p stroke-trill-stencil '(0 . 1.7)))

rhA = {
  \resetClock
  \n 5 a' 5.5 #DOWN
  \n 11.5 fis'' 0 #UP
  \n 18 fis'' 0 #UP
  \n 38 b' 10 #DOWN
  \stemDown \at 52.5 { d''8[ } \at 55 { e''8 } \at 58 { f''8] } \stemUp
  \npr 60.5 f'' 0 #UP
  \stemDown \at 65 { e''16[ } \at 67.5 { f''16] } \stemUp
  \stemDown \at 70 { g''16 } \stemUp
  \n 75 g' 5 #DOWN
  \n 81 e'' 2 #DOWN
  \at 107 { a'8[ } \at 110 { bes'8 } \at 112 { c''8] }
  \n 115.5 e'' 0 #UP
  \nl 126 bes' 0 #UP
  \stemDown \at 128.5 { a'16[ } \at 130.5 { bes'16] } \stemUp
  \n 132 g' 7.5 #DOWN
  \npr 147.5 a' 10 #DOWN
  \stemDown \at 166.5 { f''8 } \stemUp
  \n 169 f'' 0 #UP
  \at 362 { f'8[ } \at 365 { bes'8 } \at 367 { d''8] }
  \n 370 f'' 8 #UP
  \n 386.5 g' 9 #DOWN
  \at 402 { a'8[ } \at 404 { bes'8 } \at 406.5 { c''8 } \at 409.5 { ees''8] }
  \stemDown \at 417.5 { bes'8[ } \at 420 { c''8 } \at 422 { a'8 } \at 424.5 { bes'8 } \at 427 { g'8] } \stemUp
  \stemDown \at 433 { a'8[ } \at 435.5 { g'8] } \stemUp
  \at 439.5 { fis'8[ } \at 442 { a'8 } \at 444 { d''8] }
  \n 449.5 d' 6 #DOWN
  \at 461 { d'8[ } \at 463.5 { g'8 } \at 466 { bes'8] }
  \n 469 d'' 6.5 #UP
  \at 482 { fis'8[ } \at 484.5 { g'8 } \at 487 { a'8 } \at 489.5 { c''8] }
  \n 492 d' 0 #UP
  \n 509 d' 9 #DOWN
  \n 714 d' 5 #DOWN
  \n 720 bes' 0 #UP
  \n 727.5 e' 8.5 #DOWN
  \stemDown \at 741 { g'8 } \stemUp
  \n 744.5 fis' 0 #UP
  \stemDown \at 754 { bes'16[ } \at 756 { a'16 } \at 758 { g'16 } \at 760.5 { a'16] } \stemUp
  \npr 764 a' 0 #UP
  \stemDown \at 768 { g'16[ } \at 771.5 { a'16] } \stemUp
  \n 774.5 g' 0 #UP
  \stemDown \at 785 { g'8 } \stemUp
  \stemDown \at 788 { g'8[ } \at 790.5 { d'8 } \at 793 { b8 } \at 796.5 { g8] } \stemUp
  \n 802.5 g' 0 #UP
}
rhB = {
  \resetClock
  \n 8.5 d'' 5.5 #DOWN
  \n 42 d'' 8 #DOWN
  \at 77 { b'8 }
  \n 79 c'' 4.5 #DOWN
  \hc 107.5 118 a' #DOWN 0.15 0.9
  \n 135 c'' 6.5 #DOWN
  \n 151 c'' 5 #DOWN
  \hc 362.5 369 f' #DOWN 0.15 0.9
  \stemDown \at 372.5 { a'8 } \stemUp
  \at 390 { bes'8[ } \at 392 { c''8 } \at 395 { d''8] }
  \hc 402.5 410.5 a' #DOWN 0.15 0.9
  \hc 425 429.5 bes' #UP 0.15 0.9
  \hc 439.5 447.5 fis' #DOWN 0.15 0.9
  \at 453.5 { d''8 }
  \hc 461.5 468 d' #DOWN 0.15 0.9
  \n 471 e' 0 #UP
  \hc 482.5 490.5 fis' #DOWN 0.15 0.9
  \at 511.5 { fis'8 }
  \n 513.5 g' 7.5 #DOWN
  \n 718 g' 7.5 #DOWN
  \n 732.5 a' 12.5 #UP
  \hc 788 795 g' #UP 0.15 0.9
  \hc 796.5 801.5 g #UP 0.15 0.9
}
rhC = {
  \resetClock
  \n 45 g'' 0 #UP
  \hc 112.5 117.5 c'' #DOWN 0.15 0.9
  \n 137 e'' 0 #UP
  \n 154.5 f'' 7 #UP
  \hc 365.5 369.5 bes' #DOWN 0.15 0.9
  \hc 390 396 bes' #DOWN 0.15 0.9
  \hc 406.5 412 c'' #DOWN 0.15 0.9
  \hc 442 445.5 a' #DOWN 0.15 0.9
  \hc 464 468.5 g' #DOWN 0.15 0.9
  \hc 487 491.5 a' #DOWN 0.15 0.9
  \n 517.5 bes' 0 #UP
  \hc 790.5 797.5 d' #UP 0.15 0.9
}
rhD = {
  \resetClock
  \n 156 f' 14.5 #DOWN
  \hc 409.5 419.5 ees'' #UP 0.15 0.9
  \hc 444 449.5 d'' #UP 0.15 0.9
  \hc 793.5 799.5 b #UP 0.15 0.9
}
rhXA = {
  \resetClock
  \at 84.5 { \bar "|" }
  \at 172.5 { \bar "|" }
  \at 811.5 { \bar "|" }
}
lhA = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \n 2 d' 0 #UP
  \npr 15.5 c' 0 #DOWN
  \stemDown \at 21.5 { c'8 } \stemUp
  \n 26 b 8 #DOWN
  \n 48 g 0 #UP
  \n 69.5 c' 8 #UP
  \stemDown \at 87 { g8[ } \at 89.5 { a8 } \at 91.5 { bes8] } \stemUp
  \npr 94 bes 0 #UP
  \stemDown \at 96 { a16[ } \at 98 { bes16] } \stemUp
  \n 101 a 6.5 #DOWN
  \stemDown \at 118.5 { a8 } \stemUp
  \n 120.5 g 7 #DOWN
  \n 139.5 f 10 #DOWN
  \n 160 ees 8.5 #DOWN
  \at 350.5 { d8[ } \at 353 { f8 } \at 355.5 { bes8] }
  \n 358.5 d' 0 #UP
  \at 375.5 { ees8[ } \at 378.5 { g8 } \at 381 { bes8 } \at 383 { d'8] }
  \n 398 c' 14.5 #UP
  \n 413 c 18 #DOWN
  \n 453 bes, 9 #DOWN
  \npr 471 c 0 #UP
  \at 474 { bes,16[ } \at 476 { c16] }
  \n 479 d 0 #UP
  \at 493.5 { ees8[ } \at 496 { d8 } \at 498 { c8 } \at 500.5 { bes,8 } \at 503 { a,8] }
  \n 506.5 g, 0 #UP
  \at 692.5 { a,8[ } \at 694.5 { bes,8 } \at 697 { c8 } \at 699.5 { bes,8 } \at 701.5 { a,8 } \at 704 { g,8 } \at 706 { f,8 } \at 708 { e,8] }
  \n 711.5 d, 0 #UP
  \n 723.5 c, 0 #UP
  \n 736 d, 14.5 #DOWN
  \n 775.5 g, 8 #UP
  \n 807 g, 0 #UP
}
lhB = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \n 29.5 d' 4.5 #DOWN
  \n 72 c 0 #UP
  \n 103.5 c' 0 #UP
  \n 122.5 c' 0 #UP
  \n 142 a 6 #DOWN
  \n 163.5 c' 0 #UP
  \hc 351 360 d #DOWN 0.3 2.4
  \hc 376 396.5 ees #DOWN 0.3 2.4
  \n 429 a 0 #UP
  \n 457 bes 0 #UP
  \n 748 d 0 #UP
  \n 780 g,, 25.5 #DOWN
}
lhC = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \n 33 g' 15 #UP
  \n 144.5 c' 0 #UP
  \hc 353.5 360.5 f #DOWN 0.3 2.4
  \hc 378.5 386 g #DOWN 0.3 2.4
}
lhD = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \hc 356 361 bes #DOWN 0.3 2.4
  \hc 381 387 bes #DOWN 0.3 2.4
}
lhXA = {
  \resetClock
  \cm 71 c'
  \at 84.5 { \bar "|" }
  \at 172.5 { \bar "|" }
  \cm 808.5 g,
  \at 811.5 { \bar "|" }
}
brk = {
  \resetClock
  \at 26 { \bar "" }
  \at 29.5 { \bar "" }
  \at 33 { \bar "" }
  \at 38 { \bar "" }
  \at 42 { \bar "" }
  \at 45 { \bar "" }
  \at 48 { \bar "" }
  \at 52.5 { \bar "" }
  \at 60.5 { \bar "" }
  \at 65 { \bar "" }
  \at 69.5 { \bar "" }
  \at 72 { \bar "" }
  \at 75 { \bar "" }
  \at 77 { \bar "" }
  \at 79 { \bar "" }
  \at 81 { \bar "" }
  \at 87 { \bar "" }
  \at 94 { \bar "" }
  \at 96 { \bar "" }
  \at 101 { \bar "" }
  \at 103.5 { \bar "" }
  \at 107 { \bar "" }
  \at 115.5 { \bar "" }
  \at 120.5 { \bar "" }
  \at 122.5 { \bar "" }
  \at 126 { \bar "" }
  \at 128.5 { \bar "" }
  \at 132 { \bar "" }
  \at 135 { \bar "" }
  \at 137 { \bar "" }
  \at 139.5 { \bar "" }
  \at 142 { \bar "" }
  \at 144.5 { \bar "" }
  \at 147.5 { \bar "" }
  \at 151 { \bar "" }
  \at 154.5 { \bar "" }
  \at 160 { \bar "" }
  \at 163.5 { \bar "" }
  \at 169 { \bar "" }
  \at 350.5 { \bar "" }
  \at 358.5 { \bar "" }
  \at 362 { \bar "" }
  \at 370 { \bar "" }
  \at 375.5 { \bar "" }
  \at 386.5 { \bar "" }
  \at 390 { \bar "" }
  \at 398 { \bar "" }
  \at 402 { \bar "" }
  \at 413 { \bar "" }
  \at 417.5 { \bar "" }
  \at 429 { \bar "" }
  \at 433 { \bar "" }
  \at 439.5 { \bar "" }
  \at 449.5 { \bar "" }
  \at 453 { \bar "" }
  \at 457 { \bar "" }
  \at 461 { \bar "" }
  \at 469 { \bar "" }
  \at 471 { \bar "" }
  \at 474 { \bar "" }
  \at 479 { \bar "" }
  \at 482 { \bar "" }
  \at 492 { \bar "" }
  \at 506.5 { \bar "" }
  \at 509 { \bar "" }
  \at 511.5 { \bar "" }
  \at 513.5 { \bar "" }
  \at 517.5 { \bar "" }
  \at 692.5 { \bar "" }
  \at 711.5 { \bar "" }
  \at 714 { \bar "" }
  \at 718 { \bar "" }
  \at 720 { \bar "" }
  \at 723.5 { \bar "" }
  \at 727.5 { \bar "" }
  \at 732.5 { \bar "" }
  \at 736 { \bar "" }
  \at 744.5 { \bar "" }
  \at 748 { \bar "" }
  \at 754 { \bar "" }
  \at 764 { \bar "" }
  \at 768 { \bar "" }
  \at 774.5 { \bar "" }
  \at 780 { \bar "" }
  \at 788 { \bar "" }
  \at 802.5 { \bar "" }
  \at 807 { \bar "" }
}

% =========================================================
% PAPER
% =========================================================

\paper {
  indent = 0
  paper-width = #(* 1 mm 900)
  line-width = #(* 1 mm 800)
  ragged-right = ##t
  ragged-bottom = ##t
  tagline = ##f
}

% =========================================================
% SCORE
% =========================================================

\score {
  \new PianoStaff <<

    \new Staff \with {
      \remove "Time_signature_engraver"
      \consists "Custos_engraver"
      \override Custos.style = #'mensural
      \override Custos.neutral-direction = #UP

      \override StaffSymbol.line-count =
        #(length (core-line-positions RH-original RH-modern))
      \override StaffSymbol.line-positions =
        #(core-line-positions RH-original RH-modern)
      \override StaffSymbol.stencil =
        #upper-staff-with-colored-lines
      \override Clef.stencil =
        #stacked-treble-and-c-clef
    } {
      \clef treble
      \accidentalStyle forget
      \transpose bes bes {
        \cadenzaOn \key g \minor
        <<
          \new Voice { \stemUp \rhA }
          \new Voice { \stemUp \rhB }
          \new Voice { \stemUp \rhC }
          \new Voice { \stemUp \rhD }
          \new Voice { \stemUp \rhXA }
          \new Voice { \stemUp \brk }
        >>
      }
    }

    \new Staff \with {
      \remove "Time_signature_engraver"
      \consists "Custos_engraver"
      \override Custos.style = #'mensural
      \override Custos.neutral-direction = #UP

      \override StaffSymbol.line-count =
        #(length (core-line-positions LH-original LH-modern))
      \override StaffSymbol.line-positions =
        #(core-line-positions LH-original LH-modern)
      \override StaffSymbol.stencil =
        #lower-staff-with-colored-lines
    } {
      \clef bass
      \accidentalStyle forget
      \transpose bes bes {
        \cadenzaOn \key g \minor
        <<
          \new Voice { \stemUp \lhA }
          \new Voice { \stemUp \lhB }
          \new Voice { \stemUp \lhC }
          \new Voice { \stemUp \lhD }
          \new Voice { \stemUp \lhXA }
        >>
      }
    }
  >>

  \layout {
    \context {
      \Score
      proportionalNotationDuration = #(ly:make-moment 2/3)
      \override SpacingSpanner.uniform-stretching = ##t
      \override SpacingSpanner.strict-note-spacing = ##t
    }
    \context {
      \Voice
      % ---- hold-curve (slur) look: flatter = smaller height-limit / ratio
      \remove "Auto_beam_engraver"
      \override Slur.height-limit = #0.9
      \override Slur.ratio = #0.15
      \override Slur.thickness = #1.6
      \override NoteColumn.ignore-collision = ##t
    }
    \context {
      \PianoStaff
      \remove "Span_bar_engraver"
      \override SystemStartBrace.stencil = ##f
      \override SystemStartBracket.stencil = ##f
      \override StaffGrouper.staff-staff-spacing =
        #'((basic-distance . 14)
           (minimum-distance . 12)
           (padding . 3))
    }
  }
}
