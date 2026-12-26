(vl-load-com)

;; Restituisce (perimetro area) di una polilinea o regione
(defun misura (e / o)
	(setq o (vlax-ename->vla-object e))
	(if (= (cdr (assoc 0 (entget e))) "REGION")
		(list (vla-get-Perimeter o) (vla-get-Area o))
		(list (vlax-curve-getDistAtParam e (vlax-curve-getEndParam e))
			(vlax-curve-getArea e))
	)
)
;; ss = selection set di LINE, ARC, CIRCLE, ELLIPSE
;; Restituisce il perimetro esterno, oppure nil
(defun perimetro-esterno (ss / i mn mx p1 p2 pmin pmax d rett ultimo e bb
                             nuovi migliore dati hp)
	;; ingombro complessivo
	(setq i 0)
	(repeat (sslength ss)
		(vla-GetBoundingBox (vlax-ename->vla-object (ssname ss i)) 'mn 'mx)
		(setq p1 (vlax-safearray->list mn)
			  p2 (vlax-safearray->list mx)
			  pmin (if pmin (mapcar 'min pmin p1) p1)
			  pmax (if pmax (mapcar 'max pmax p2) p2)
			  i (1+ i)
		)
	)
	;; rettangolo temporaneo
	(setq d (* 0.1 (distance pmin pmax))
			pmin (list (- (car pmin) d) (- (cadr pmin) d))
			pmax (list (+ (car pmax) d) (+ (cadr pmax) d))
			rett (entmakex
					(list 	'(0 . "LWPOLYLINE") '(100 . "AcDbEntity")
							'(100 . "AcDbPolyline") '(90 . 4) '(70 . 1)
							(cons 10 pmin)
							(list 10 (car pmax) (cadr pmin))
							(cons 10 pmax)
							(list 10 (car pmin) (cadr pmax))
					)
				)
				ultimo rett
				hp (getvar "HPBOUND")
	)
	(setvar "HPBOUND" 1) ; crea polilinee
	(command "_.ZOOM" "_W" "_non" (trans pmin 0 1) "_non" (trans pmax 0 1))
	(command "_.-BOUNDARY" "_A" "_B" "_N" ss rett "" "" "_non" (trans (mapcar '(lambda (c) (+ c (* d 0.5))) pmin) 0 1) "")
	;; raccoglie gli oggetti creati
	(setq e ultimo)
	(while (setq e (entnext e))
		(setq nuovi (cons e nuovi))
	)
	;; scarta il bordo del rettangolo e tiene il contorno di area maggiore
	(foreach e nuovi
		(vla-GetBoundingBox (vlax-ename->vla-object e) 'mn 'mx)
		(setq bb (vlax-safearray->list mn))
		(if (not (equal (list (car bb) (cadr bb)) pmin 1e-4))
			(progn
				(setq dati (misura e))
				(if (or (null migliore) (> (cadr dati) (cadr migliore)))
					(setq migliore dati
						  contorno e
					)
				)
			)
		)
	)
	;; cancella gli oggetti temporanei, tranne il contorno esterno
	(foreach e nuovi
		(if (not (eq e contorno)) (entdel e))
	)
	(entdel rett)
	(command "_.ZOOM" "_P")
	(setvar "HPBOUND" hp)
	(if contorno (list (car migliore) contorno))
)

;; T se l'entità ha almeno un tratto sul contorno
(defun sul-contorno (e cont tol / p0 p1 i n pt)
  (setq p0 (vlax-curve-getStartParam e)
        p1 (vlax-curve-getEndParam e)
        i 1
        n 0)
  (while (and (< i 200) (< n 2))
    (setq pt (vlax-curve-getPointAtParam e (+ p0 (* (- p1 p0) (/ i 200.0)))))
    (if (<= (distance pt (vlax-curve-getClosestPointTo cont pt)) tol)
      (setq n (1+ n))
    )
    (setq i (1+ i))
  )
  (>= n 2)
)

(defun c:PEREST ( / ss ris cont i e interni doc)
  (if (setq ss (ssget "_:L" '((0 . "LINE,ARC,CIRCLE,ELLIPSE"))))
    (progn
      (setq doc (vla-get-ActiveDocument (vlax-get-acad-object)))
      (vla-StartUndoMark doc)
      (if (setq ris (perimetro-esterno ss))
        (progn
          (setq cont (cadr ris)
                i 0)
          (princ (strcat "\nPerimetro esterno: " (rtos (car ris) 2 4)))
          (initget "Si No")
          (if (= (getkword "\nEliminare i contorni interni? [Si/No] <No>: ") "Si")
            (progn
              (setq interni 0)
              (repeat (sslength ss)
                (setq e (ssname ss i)
                      i (1+ i))
                (if (not (sul-contorno e cont 0.001))
                  (progn (entdel e) (setq interni (1+ interni)))
                )
              )
              (princ (strcat "\nEntità eliminate: " (itoa interni)))
            )
          )
          (entdel cont) ; rimuove la polilinea di servizio
        )
        (princ "\nNessun contorno chiuso trovato.")
      )
      (vla-EndUndoMark doc)
    )
  )
  (princ)
)