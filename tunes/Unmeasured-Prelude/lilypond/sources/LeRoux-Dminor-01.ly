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


ncc = #(define-music-function (t p h dir) (number? ly:pitch? number? number?)
  (let* ((len (if (> h 0) (* h stretch) (* 2 stretch)))
         (arts (if (> h 0) (list (slur-ev START)) '()))
         (vis (mk-note p len arts))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    (for-each (lambda (e) (if (eq? (ly:music-property e 'name) 'NoteEvent)
        (begin (ly:music-set-property! e 'force-accidental #t))))
      (ly:music-property vis 'elements))
    #{ \at #t
       { \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         \once \override Slur.direction = #dir
         #vis
         #(if (> h 0) #{ \hideNotes #end \unHideNotes #} (nothing)) } #}))
nuu = #(define-music-function (t p h dir) (number? ly:pitch? number? number?)
  (let* ((len (if (> h 0) (* h stretch) (* 2 stretch)))
         (arts (append (if (> h 0) (list (slur-ev START)) '()) (list (make-music 'ArticulationEvent 'articulation-type 'upprall))))
         (vis (mk-note p len arts))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    #{ \at #t
       { \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         \once \omit Dots
         \once \override Slur.direction = #dir
         \once \override Script.direction = #dir
         #vis
         #(if (> h 0) #{ \hideNotes #end \unHideNotes #} (nothing)) } #}))
nu = #(define-music-function (t p h dir) (number? ly:pitch? number? number?) #{ \nuu #t #p #h #dir #})
#(define (make-wave-stencil n amp)
  (lambda (grob)
    (let* ((cp (ly:grob-property grob 'control-points))
           (p0 (list-ref cp 0)) (p1 (list-ref cp 1)) (p2 (list-ref cp 2)) (p3 (list-ref cp 3))
           (bz (lambda (t)
                 (let* ((u (- 1.0 t)) (a (* u u u)) (b (* 3.0 u u t)) (c (* 3.0 u t t)) (d (* t t t)))
                   (cons (+ (* a (car p0)) (* b (car p1)) (* c (car p2)) (* d (car p3)))
                         (+ (* a (cdr p0)) (* b (cdr p1)) (* c (cdr p2)) (* d (cdr p3)))))))
           (N 120)
           (pt (lambda (i)
                 (let* ((t (/ i N))
                        (a (bz (max 0.0 (- t 0.004)))) (b (bz (min 1.0 (+ t 0.004))))
                        (dx (- (car b) (car a))) (dy (- (cdr b) (cdr a)))
                        (len (sqrt (+ (* dx dx) (* dy dy)))) (nx (/ (- dy) len)) (ny (/ dx len))
                        (c (bz t))
                        (w (* amp (sin (* 3.14159265 n t)))))
                   (cons (+ (car c) (* nx w)) (+ (cdr c) (* ny w))))))
           (pts (map pt (iota (+ N 1))))
           (path (append (list 'moveto (car (car pts)) (cdr (car pts)))
                         (append-map (lambda (q) (list 'lineto (car q) (cdr q))) (cdr pts)))))
      (make-path-stencil path 0.14 1 1 #f))))
nww = #(define-music-function (t p h dir n amp) (number? ly:pitch? number? number? number? number?)
  (let* ((len (* h stretch))
         (vis (mk-note p len (list (slur-ev START))))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    #{ \at #t
       { \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         \once \omit Dots
         \once \override Slur.direction = #dir
         \once \override Slur.height-limit = #0.3
         \once \override Slur.ratio = #0.15
         \once \override Slur.stencil = #(make-wave-stencil n amp)
         #vis
         \hideNotes #end \unHideNotes } #}))
nw = #(define-music-function (t p h dir n amp) (number? ly:pitch? number? number? number? number?) #{ \nww #t #p #h #dir #n #amp #})
#(define (make-freeline-stencil n amp y1 y2 bulge)
  (lambda (grob)
    (let* ((cp (ly:grob-property grob 'control-points))
           (x0 (car (list-ref cp 0))) (x3 (car (list-ref cp 3)))
           (dx (- x3 x0))
           (p0 (cons x0 y1)) (p3 (cons x3 y2))
           (p1 (cons (+ x0 (/ dx 3)) (+ y1 (/ (- y2 y1) 3) bulge)))
           (p2 (cons (+ x0 (* 2 (/ dx 3))) (+ y1 (* 2 (/ (- y2 y1) 3)) bulge)))
           (bz (lambda (t)
                 (let* ((u (- 1.0 t)) (a (* u u u)) (b (* 3.0 u u t)) (c (* 3.0 u t t)) (d (* t t t)))
                   (cons (+ (* a (car p0)) (* b (car p1)) (* c (car p2)) (* d (car p3)))
                         (+ (* a (cdr p0)) (* b (cdr p1)) (* c (cdr p2)) (* d (cdr p3)))))))
           (N 120)
           (pt (lambda (i)
                 (let* ((t (/ i N))
                        (a (bz (max 0.0 (- t 0.004)))) (b (bz (min 1.0 (+ t 0.004))))
                        (ddx (- (car b) (car a))) (ddy (- (cdr b) (cdr a)))
                        (len (sqrt (+ (* ddx ddx) (* ddy ddy)))) (nx (/ (- ddy) len)) (ny (/ ddx len))
                        (c (bz t))
                        (w (* amp (sin (* 3.14159265 n t)))))
                   (cons (+ (car c) (* nx w)) (+ (cdr c) (* ny w))))))
           (pts (map pt (iota (+ N 1))))
           (path (append (list 'moveto (car (car pts)) (cdr (car pts)))
                         (append-map (lambda (q) (list 'lineto (car q) (cdr q))) (cdr pts)))))
      (make-path-stencil path 0.14 1 1 #f))))
wl = #(define-music-function (t1 t2 y1 y2 n amp dir hl) (number? number? number? number? number? number? number? number?)
  (let* ((len (inexact->exact (round (* (- t2 t1) stretch))))
         (p (ly:make-pitch 0 4 0))
         (start (mk-note p len (list (slur-ev START))))
         (end (mk-note p 1 (list (slur-ev STOP)))))
    #{ \at #t1 { \once \override Slur.direction = #dir
                 \once \override Slur.stencil = #(make-freeline-stencil n amp (/ y1 2) (/ y2 2) (* dir hl))
                 \hideNotes #start #end \unHideNotes } #}))
nc = #(define-music-function (t p h dir) (number? ly:pitch? number? number?) #{ \ncc #t #p #h #dir #})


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

#(define (hideNotes-wrap end) #{ \hideNotes #end \unHideNotes #})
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
         \once \omit Dots
         \once \override Slur.direction = #dir
         #vis
         #(if (> h 0) #{ \hideNotes #end \unHideNotes #} (nothing)) } #}))
ntt = #(define-music-function (t p h dir tp qa qb) (number? ly:pitch? number? number? ly:pitch? number? number?)
  (let* ((len (* h stretch))
         (vis (mk-note p len (list (slur-ev START))))
         (end (mk-note tp 1 (list (slur-ev STOP)))))
    #{ \at #t
       { \once \override NoteHead.duration-log = #0
         \once \override Stem.stencil = ##f
         \once \override Flag.stencil = ##f
         \once \omit Dots
         \once \override Slur.direction = #dir
         \once \override Slur.positions = #(cons qa qb)
         \once \override Slur.extra-offset = #(cons 0 (if (and (> qa 1.9) (< qa 2.1)) 1.6 (* 0.8 dir)))
         \once \override Slur.height-limit = #(if (and (> qa 1.9) (< qa 2.1)) 2.6 1.2)
         \once \override Slur.ratio = #(if (and (> qa 1.9) (< qa 2.1)) 0.55 0.3)
         #vis
         #(hideNotes-wrap end) } #}))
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
         \once \omit Dots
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
         \once \omit Dots
         \once \override Slur.direction = #dir
         \once \override Script.direction = #dir
         \once \omit Accidental
         #vis
         #(if (> h 0) #{ \hideNotes #end \unHideNotes #} (nothing)) } #}))
#(define (orn-music t p stencil xext . rest)
   (let ((note (mk-note p 1 '())) (dx (if (null? rest) 0 (car rest))) (dy (if (or (null? rest) (null? (cdr rest))) 0 (cadr rest))))
     #{ \at #t
        { \once \override NoteHead.stencil = #stencil
          \once \override NoteHead.extra-offset = #(cons dx dy)
          \once \override NoteHead.X-extent = #xext
          \once \override Stem.stencil = ##f
          \once \override Flag.stencil = ##f
         \once \omit Dots
          \once \omit Accidental
          \once \omit Dots
          \once \override NoteHead.no-ledgers = ##t
          #note } #}))
cm  = #(define-music-function (t p) (number? ly:pitch?) (orn-music t p comma-stencil '(0 . 0.6)))
cmx = #(define-music-function (t p dx dy) (number? ly:pitch? number? number?) (orn-music t p comma-stencil '(0 . 0.6) dx dy))
tr  = #(define-music-function (t p) (number? ly:pitch?) (orn-music t p trill-stencil '(0 . 2.6)))
str = #(define-music-function (t p) (number? ly:pitch?) (orn-music t p stroke-trill-stencil '(0 . 1.7)))

rhA = {
  \resetClock
  \n 8 d'' 0 #UP
  \n 10.5 c'' 0 #UP
  \n 13.5 bes' 0 #UP
  \n 16.5 a' 0 #UP
  \n 19.5 g' 0 #UP
  \n 22.5 f' 0 #UP
  \n 25 e' 0 #UP
  \ntt 28.5 f' 3 #UP d' 1.6 -0.4
  \n 34.5 bes' 0 #UP
  \n 37.5 e' 0 #UP
  \ntt 41 a' 3 #UP g' 3.6 2.6
  \n 47.5 a' 0 #UP
  \wl 50 88 5.8 6 8 0.25 #UP 0.05
  \ntt 90 e' 4 #DOWN a' -4.6 -1.6
  \wl 94.5 105 5.8 6 5 0.25 #UP 0.05
  \wl 107.5 119 -7.2 -7.12 5 -0.25 #DOWN 0.05
  \n 122 d' 0 #UP
  \ntt 126.5 d' 4 #UP cis' 2 1.6
  \n 137 a' 0 #UP
  \n 297.5 g' 0 #UP
  \n 301 f' 0 #UP
  \n 304.5 e' 0 #UP
  \n 308.5 f' 0 #UP
  \npr 316 f' 0 #DOWN
  \wl 323 330.5 0.65 0.53 3 0.25 #UP 0.05
}
rhB = {
  \resetClock
  \wl 9.5 26 5.5 2 0 0 #UP 1.2
  \n 31.5 d' 5 #DOWN
  \wl 38 54.5 -7.53 -7.33 4 -0.25 #DOWN 0.05
  \n 57 g' 0 #UP
  \n 60 e' 0 #UP
  \nw 63.5 f' 22.5 #DOWN 4 -0.3
  \n 94 a' 0 #UP
  \ntt 101.5 e' 3.5 #DOWN d' -4.6 -5.6
  \n 109 a' 0 #UP
  \ntt 113.5 a' 4 #UP g' 3.6 2.6
  \wl 122 135.5 5.8 6 7 0.25 #UP 0.05
  \wl 298 307.5 0.51 0.33 4 0.25 #UP 0.05
  \n 323 e' 0 #UP
  \n 326.5 f' 0 #UP
  \n 330 e' 0 #UP
}
rhC = {
  \resetClock
  \n 44 g' 3.5 #DOWN
  \n 50.5 g' 0 #UP
  \n 53.5 f' 0 #UP
  \n 105 d' 0 #UP
  \n 117.5 g' 0 #UP
  \nw 130.5 cis' 13 #DOWN 4 0.3
}
rhXA = {
  \resetClock
  \cmx 47.5 a' -0.1 0.7
  \cmx 63.5 f' -0.1 0
  \cmx 308.5 f' 2.05 0
  \at 346.5 { \bar "|" }
}
rhXB = {
  \resetClock
  \cmx 63.5 f' 2.05 0
}
lhA = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \n 2 d 0 #UP
  \nw 4 d, 60.5 #DOWN 6 -0.6
  \n 67 d' 0 #UP
  \wl 70 87 7.7 5.6 2 0.4 #UP 0.05
  \n 97.5 f 0 #UP
  \n 113.5 e 0 #UP
  \wl 117.5 144.5 -6.2 -6 8 -0.25 #DOWN 0.05
  \n 294 d 0 #UP
  \n 311.5 a 0 #UP
  \n 319 b 0 #UP
  \n 334 a 0 #UP
  \n 337.5 b 0 #UP
  \n 341 cis' 0 #UP
}
lhB = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \nw 6 d 20 #UP 5 0.25
  \n 70 c' 0 #UP
  \n 73 bes 0 #UP
  \n 76.5 a 0 #UP
  \n 79.5 g 0 #UP
  \n 83 f 0 #UP
  \n 86 e 0 #UP
  \wl 295 325.5 -6.3 -6 4 -0.35 #DOWN 0.05
  \wl 334 341 7.07 8.78 3 0.3 #UP 0.6
}
lhC = {
  \resetClock
  \override Slur.height-limit = #2.4 \override Slur.ratio = #0.3 \override Slur.thickness = #1.8
  \wl 334.5 342.5 -5.2 -0.2 4 0.4 #DOWN 0.2
}
lhXA = {
  \resetClock
  \at 346.5 { \bar "|" }
}
brk = {
  \resetClock
  \at 22.5 { \bar "" }
  \at 25 { \bar "" }
  \at 28.5 { \bar "" }
  \at 31.5 { \bar "" }
  \at 34.5 { \bar "" }
  \at 37.5 { \bar "" }
  \at 41 { \bar "" }
  \at 44 { \bar "" }
  \at 47.5 { \bar "" }
  \at 50.5 { \bar "" }
  \at 53.5 { \bar "" }
  \at 57 { \bar "" }
  \at 60 { \bar "" }
  \at 67 { \bar "" }
  \at 70 { \bar "" }
  \at 73 { \bar "" }
  \at 76.5 { \bar "" }
  \at 79.5 { \bar "" }
  \at 83 { \bar "" }
  \at 86 { \bar "" }
  \at 90 { \bar "" }
  \at 94 { \bar "" }
  \at 97.5 { \bar "" }
  \at 101.5 { \bar "" }
  \at 105 { \bar "" }
  \at 109 { \bar "" }
  \at 113.5 { \bar "" }
  \at 117.5 { \bar "" }
  \at 122 { \bar "" }
  \at 126.5 { \bar "" }
  \at 137 { \bar "" }
  \at 294 { \bar "" }
  \at 297.5 { \bar "" }
  \at 301 { \bar "" }
  \at 304.5 { \bar "" }
  \at 308.5 { \bar "" }
  \at 311.5 { \bar "" }
  \at 316 { \bar "" }
  \at 319 { \bar "" }
  \at 323 { \bar "" }
  \at 326.5 { \bar "" }
  \at 330 { \bar "" }
  \at 334 { \bar "" }
  \at 337.5 { \bar "" }
  \at 341 { \bar "" }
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
      \transpose f f {
        \cadenzaOn \key d \minor
        <<
          \new Voice { \stemUp \rhA }
          \new Voice { \stemUp \rhB }
          \new Voice { \stemUp \rhC }
          \new Voice { \stemUp \rhXA }
          \new Voice { \stemUp \rhXB }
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
      \transpose f f {
        \cadenzaOn \key d \minor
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
