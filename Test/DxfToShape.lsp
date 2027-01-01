(vl-load-com)

;; Cerchio -> LWPOLYLINE chiusa formata da due archi
(defun SH:cerchio (e / d c r n)
  (setq d (entget e)
        c (trans (cdr (assoc 10 d)) e 0)
        r (cdr (assoc 40 d)))
  (setq n (entmakex
            (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (assoc 8 d)
                  '(100 . "AcDbPolyline") '(90 . 2) '(70 . 1) (cons 38 (caddr c))
                  (list 10 (- (car c) r) (cadr c)) '(42 . 1.0)
                  (list 10 (+ (car c) r) (cadr c)) '(42 . 1.0))))
  (entdel e)
  n)

;; Ellisse o arco ellittico -> LWPOLYLINE (180 segmenti per giro completo)
(defun SH:ellisse (e / d p0 p1 chiusa n i pts nuova)
  (setq d      (entget e)
        p0     (vlax-curve-getStartParam e)
        p1     (vlax-curve-getEndParam e)
        chiusa (vlax-curve-isClosed e)
        n      (max 8 (fix (+ 0.999 (* 180.0 (/ (- p1 p0) (* 2.0 pi))))))
        i      (if chiusa (1- n) n))
  (while (>= i 0)
    (setq pts (cons (vlax-curve-getPointAtParam e
                      (if (= i n) p1 (+ p0 (* i (/ (- p1 p0) n)))))
                    pts)
          i (1- i)))
  (setq nuova
    (entmakex
      (append
        (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (assoc 8 d)
              '(100 . "AcDbPolyline") (cons 90 (length pts))
              (cons 70 (if chiusa 1 0))
              (cons 38 (caddr (car pts))))
        (mapcar '(lambda (p) (list 10 (car p) (cadr p))) pts))))
  (entdel e)
  nuova)

;; POLYLINE 2D (vecchio tipo) -> LWPOLYLINE, mantenendo gli archi
(defun SH:leggera (e / d f v vd p pts num nuova)
  (setq d (entget e)
        f (cdr (assoc 70 d)))
  (if (/= 0 (logand f 88)) ; polilinee 3D e mesh: non convertite
    e
    (progn
      (setq v (entnext e) num 0)
      (while (= "VERTEX" (cdr (assoc 0 (setq vd (entget v)))))
        (if (= 0 (logand (cdr (assoc 70 vd)) 16)) ; salta i punti di controllo
          (setq p   (cdr (assoc 10 vd))
                pts (append pts (list (list 10 (car p) (cadr p))
                                      (assoc 42 vd)))
                num (1+ num)))
        (setq v (entnext v)))
      (setq nuova
        (entmakex
          (append
            (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (assoc 8 d)
                  '(100 . "AcDbPolyline") (cons 90 num)
                  (cons 70 (logand f 1))
                  (cons 38 (cadddr (assoc 10 d))))
            pts
            (list (assoc 210 d)))))
      (if nuova
        (progn (entdel e) nuova)
        e))))

;; Campiona la curva (serve per gestire correttamente gli archi)
(defun SH:punti (e / p fine lst)
  (setq p 0.0
        fine (vlax-curve-getEndParam e))
  (while (< p fine)
    (setq lst (cons (vlax-curve-getPointAtParam e p) lst)
          p (+ p 0.05)))
  (reverse lst))
;; Punto dentro poligono (ray casting)
(defun SH:dentro (pt poly / p1 p2 in)
	(setq p1 (last poly))
	(foreach p2 poly
		(if (and (not (eq (> (cadr p1) (cadr pt)) (> (cadr p2) (cadr pt))))
				(< (car pt)
					(+ (car p1)
						(/ (* (- (car p2) (car p1)) (- (cadr pt) (cadr p1)))
						   (- (cadr p2) (cadr p1))
						)
					)
				)
			)
			(setq in (not in))
		)
		(setq p1 p2)
	)
	in
)
;; lista = enames, fuzz = tolleranza di unione
;; ritorna (esterna interna1 interna2 ...)
(defun GetShapes (lista fuzz / e tipo aperte chiuse marker oldecho oldacc oldtype
                               tutte esterna poly)
	;; conversione preliminare di ellissi e vecchie polilinee
	(setq lista (mapcar '(lambda (x / t1)
							(setq t1 (cdr (assoc 0 (entget x))))
							(cond
								((= t1 "ELLIPSE") (SH:ellisse x))
								((= t1 "POLYLINE") (SH:leggera x))
								(T x)
							)
						)
					lista
				)
	)
	(setq aperte (ssadd))
	(foreach e lista
		(setq tipo (cdr (assoc 0 (entget e))))
		(cond
			((= tipo "CIRCLE") (setq chiuse (cons e chiuse)))
			((not (member tipo '("LINE" "ARC" "LWPOLYLINE")))
				(prompt (strcat "\nTipo ignorato: " tipo))
			)
			((vlax-curve-isClosed e) (setq chiuse (cons e chiuse)))
			(T 
				(ssadd e aperte)
			)
		)
	)
	(if (> (sslength aperte) 0)
		(progn
			(setq oldecho (getvar "CMDECHO")
				  oldacc  (getvar "PEDITACCEPT")
				  oldtype (getvar "PLINETYPE")
				  marker  (entlast)
			)
			(setvar "CMDECHO" 0)
			(setvar "PEDITACCEPT" 1)
			(setvar "PLINETYPE" 2)
			(command "_.PEDIT" "_M" aperte "" "_J" fuzz "")
			(setvar "CMDECHO" oldecho)
			(setvar "PEDITACCEPT" oldacc)
			(setvar "PLINETYPE" oldtype)
			;; originali sopravvissute + nuove entità create da PEDIT
			(foreach e lista
				(if (and (ssmemb e aperte) (entget e))
					(setq tutte (cons e tutte))
				)
			)
			(while (setq marker (entnext marker))
				(if (and (= (cdr (assoc 0 (entget marker))) "LWPOLYLINE")
						 (not (member marker tutte))
					)
					(setq tutte (cons marker tutte))
				)
			)
			(foreach e tutte
				(cond
					((vlax-curve-isClosed e) (setq chiuse (cons e chiuse)))
					((equal (vlax-curve-getStartPoint e) (vlax-curve-getEndPoint e) fuzz)
						(vla-put-Closed (vlax-ename->vla-object e) :vlax-true)
						(setq chiuse (cons e chiuse))
					)
					(T 
						(prompt "\nAttenzione: profilo aperto ignorato.")
					)
				)
			)
		)
	)

	(if chiuse
		(progn
			(setq chiuse (vl-sort chiuse '(lambda (a b) (> (vlax-curve-getArea a) (vlax-curve-getArea b))
										  )
						)
				  esterna (car chiuse)
			)
			;; solo il contorno esterno viene convertito, se è un cerchio
			(if (= (cdr (assoc 0 (entget esterna))) "CIRCLE")
				(setq esterna (SH:cerchio esterna))
			)
			(setq poly (SH:punti esterna))
			(cons esterna (vl-remove-if-not '(lambda (x) (SH:dentro (vlax-curve-getStartPoint x) poly)) (cdr chiuse)))
		)
	)
)
;; Comando di prova: elabora tutto lo spazio modello
(defun c:SHAPES (/ ss i lst)
	(if (setq ss (ssget "_X" '((0 . "LINE,ARC,CIRCLE,LWPOLYLINE,POLYLINE,ELLIPSE") (410 . "Model"))))
		(progn
			(repeat (setq i (sslength ss))
				(setq lst (cons (ssname ss (setq i (1- i))) lst))
			)
			(setq lst (GetShapes lst 0.01))
			(prompt (strcat "\nProfili trovati: " (itoa (length lst))))
		)
	)
	(princ)
)