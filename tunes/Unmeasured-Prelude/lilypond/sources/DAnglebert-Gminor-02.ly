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
  \n 19 d' 11.5 #DOWN
  \n 31.5 bes' 0 #UP
  \n 40.5 bes' 0 #UP
  \n 58 d' 10 #DOWN
  \n 72.5 a' 0 #UP
  \npr 88 g' 5.5 #UP
  \stemDown \at 101.5 { g'8 } \stemUp
  \n 105 a' 0 #UP
  \n 108 bes' 0 #UP
  \n 254.5 c'' 8 #UP
  \n 269 c'' 0 #UP
  \n 289 d' 10.5 #DOWN
  \nl 303 bes' 0 #UP
  \stemDown \at 307 { a'16[ } \at 312 { bes'16] } \stemUp
  \n 318 c'' 0 #UP
  \n 321 a' 0 #UP
  \at 333 { fis'8[ } \at 338.5 { g'8 } \at 342 { a'8] }
  \at 344.5 { bes'4 }
  \n 355 c'' 0 #UP
  \n 374.5 d' 13.5 #DOWN
  \n 401.5 d' 9 #DOWN
  \n 427.5 g' 18 #DOWN
  \n 451 d'' 0 #UP
  \stemDown \at 458 { d''8[ } \at 460.5 { d''8 } \at 462 { a'8 } \at 464.5 { fis'8 } \at 466.5 { d'8] } \stemUp
  \n 469.5 d'' 0 #UP
}
rhB = {
  \resetClock
  \at 23.5 { fis'8 }
  \n 27.5 g' 6.5 #DOWN
  \n 60.5 g' 10.5 #DOWN
  \n 90.5 c' 0 #UP
  \n 257.5 e' 8.5 #UP
  \n 293 a' 8 #DOWN
  \hc 339 345.5 g' #DOWN 0.15 0.9
  \n 378.5 g' 10 #DOWN
  \n 405 a' 6.5 #DOWN
  \at 431 { b'16[ } \at 433.5 { cis''16 } \at 435.5 { d''16 } \at 437 { cis''!16] }
  \nprn 441 cis'' 0 #UP
  \at 445.5 { b'16[ } \at 447.5 { cis''!16] }
  \hc 460.5 467 d'' #UP 0.42 1.5
}
rhC = {
  \resetClock
  \n 63 bes' 0 #UP
  \n 259.5 c' 8.5 #DOWN
  \n 297 c'' 0 #UP
  \hc 344.5 350 bes' #UP 0.15 0.9
  \n 383 d'' 10 #UP
  \n 409.5 d'' 0 #UP
  \hc 462.5 467 a' #UP 0.42 1.5
}
rhD = {
  \resetClock
  \n 344.5 d' 15 #DOWN
  \hc 465 470 fis' #UP 0.42 1.5
}
rhE = {
  \resetClock
  \hc 467 471 d' #DOWN 0.42 1.5
}
rhXA = {
  \resetClock
  \at 93.5 { \bar "|" }
  \cm 106.5 g'
  \at 350 { \bar "|" }
  \at 472 { \bar "|" }
}
lhA = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \n 4.5 bes, 13 #DOWN
  \n 36 a, 0 #UP
  \n 45.5 g, 25 #DOWN
  \n 75 c 12 #DOWN
  \n 94 bes, 10.5 #DOWN
  \n 244.5 a, 10.5 #DOWN
  \n 264.5 g, 0 #UP
  \n 274 fis, 14 #DOWN
  \n 325.5 g, 11 #DOWN
  \n 351 a, 0 #UP
  \at 360 { a,8 }
  \n 364 bes, 20 #DOWN
  \at 385 { e8 }
  \n 389 a, 33.5 #DOWN
  \n 452 d 11.5 #UP
}
lhB = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \n 9.5 d 8.5 #DOWN
  \n 49.5 d 8 #DOWN
  \n 69 f 0 #UP
  \n 80 e 9 #DOWN
  \n 97.5 g 0 #UP
  \n 248 a 14 #UP
  \n 279 d 9 #DOWN
  \n 331.5 g 19 #UP
  \n 367 d 10 #DOWN
  \n 393 f 9 #DOWN
  \npr 407 e 0 #UP
  \at 413.5 { d8 }
  \n 418.5 e 8 #DOWN
  \n 455.5 d, 0 #UP
}
lhC = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \n 15 g 23.5 #UP
  \n 52 g 0 #UP
  \n 83.5 g 10 #UP
  \n 283 a 0 #UP
  \n 370 g 0 #UP
  \n 396.5 a 0 #UP
  \n 422 a 0 #UP
}
lhXA = {
  \resetClock
  \at 93.5 { \bar "|" }
  \at 350 { \bar "|" }
  \at 472 { \bar "|" }
}
brk = {
  \resetClock
  \at 23.5 { \bar "" }
  \at 27.5 { \bar "" }
  \at 31.5 { \bar "" }
  \at 36 { \bar "" }
  \at 40.5 { \bar "" }
  \at 45.5 { \bar "" }
  \at 49.5 { \bar "" }
  \at 52 { \bar "" }
  \at 58 { \bar "" }
  \at 60.5 { \bar "" }
  \at 63 { \bar "" }
  \at 69 { \bar "" }
  \at 72.5 { \bar "" }
  \at 75 { \bar "" }
  \at 80 { \bar "" }
  \at 83.5 { \bar "" }
  \at 88 { \bar "" }
  \at 90.5 { \bar "" }
  \at 94 { \bar "" }
  \at 97.5 { \bar "" }
  \at 105 { \bar "" }
  \at 108 { \bar "" }
  \at 244.5 { \bar "" }
  \at 248 { \bar "" }
  \at 254.5 { \bar "" }
  \at 257.5 { \bar "" }
  \at 259.5 { \bar "" }
  \at 264.5 { \bar "" }
  \at 269 { \bar "" }
  \at 274 { \bar "" }
  \at 279 { \bar "" }
  \at 283 { \bar "" }
  \at 289 { \bar "" }
  \at 293 { \bar "" }
  \at 297 { \bar "" }
  \at 303 { \bar "" }
  \at 307 { \bar "" }
  \at 318 { \bar "" }
  \at 321 { \bar "" }
  \at 325.5 { \bar "" }
  \at 331.5 { \bar "" }
  \at 344.5 { \bar "" }
  \at 351 { \bar "" }
  \at 355 { \bar "" }
  \at 360 { \bar "" }
  \at 364 { \bar "" }
  \at 367 { \bar "" }
  \at 370 { \bar "" }
  \at 374.5 { \bar "" }
  \at 378.5 { \bar "" }
  \at 383 { \bar "" }
  \at 385 { \bar "" }
  \at 389 { \bar "" }
  \at 393 { \bar "" }
  \at 396.5 { \bar "" }
  \at 401.5 { \bar "" }
  \at 405 { \bar "" }
  \at 407 { \bar "" }
  \at 409.5 { \bar "" }
  \at 413.5 { \bar "" }
  \at 418.5 { \bar "" }
  \at 422 { \bar "" }
  \at 427.5 { \bar "" }
  \at 431 { \bar "" }
  \at 445.5 { \bar "" }
  \at 451 { \bar "" }
  \at 455.5 { \bar "" }
  \at 458 { \bar "" }
  \at 469.5 { \bar "" }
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
          \new Voice { \stemUp \rhE }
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
