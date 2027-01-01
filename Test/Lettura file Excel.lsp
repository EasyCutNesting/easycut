;; Confronto tabelle con tolleranza sui reali.
;; Ritorna la lista dei numeri di riga diversi (1 = prima riga letta).

;; Percorso di excel.exe dal registro (nil se non trovato)

;; Ritorna: "MODIFIED" "UNCHANGED" "NOTFOUND" "OPENERR" "READERR"
;; Globali: WatchBefore$, WatchData$, WatchDiff$
(defun EditExcelCompare (FileName ReadSpec / Before After sh cmd res)

	(defun CompareTables (A B / i n diff ra rb)
		(setq i 0 n (max (length A) (length B)))
		(while (< i n)
			(setq ra (nth i A) rb (nth i B))
			(if (or (null ra) (null rb)
					(/= (length ra) (length rb))
					(vl-some '(lambda (x y)
								(not (if (and (numberp x) (numberp y))
									(equal x y 1e-6)
									(equal x y))))
						 ra rb)
				)
				(setq diff (cons (1+ i) diff)))
				(setq i (1+ i))
		)
		(reverse diff)
	)
	;
	(defun GetExcelExe (/ p)
		(setq p (vl-registry-read "HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\App Paths\\excel.exe"))
		(if (and p (findfile p)) 
			p 
			"excel.exe"
		)
	)
	(setq WatchBefore$ nil WatchData$ nil WatchDiff$ nil)
	(cond
		((not (and FileName (findfile FileName) ReadSpec)) "NOTFOUND")
		(T
			;; 1) stato iniziale, letto da disco (Excel viene chiuso da ReadExcelTable)
			(setq Before (ReadTabExcel FileName (nth 0 ReadSpec) (nth 1 ReadSpec) (nth 2 ReadSpec)))
			(if (null Before)
				"READERR"
				(progn
					(setq WatchBefore$ Before)
					;; 2) Excel in un'istanza separata (/x) e attesa della sua chiusura
					(setq cmd (strcat "\"" (GetExcelExe) "\" /x \"" FileName "\""))
					(setq sh  (vlax-create-object "WScript.Shell"))
					(if (null sh)
						"OPENERR"
						(progn
							(setq res (vl-catch-all-apply 'vlax-invoke-method
										(list sh 'Run cmd 1 :vlax-true)))   ; 1 = finestra normale, true = attendi
							(vlax-release-object sh)
							(if (vl-catch-all-error-p res)
								"OPENERR"
								(progn
									;; 3) stato finale
									(setq After (ReadTabExcel FileName (nth 0 ReadSpec) (nth 1 ReadSpec) (nth 2 ReadSpec)))
									(if (null After)
										"READERR"
										(progn
											(setq WatchData$ After)
											(setq WatchDiff$ (CompareTables Before After))
											(if WatchDiff$ "MODIFIED" "UNCHANGED")
										)
									)
								)
							)
						)
					)
				)
			)
		)
	)
)
;
;
;; ReadSpec: (Sheet LstColumns LstTypes StartRow)
;; Ritorna: "MODIFIED" "UNCHANGED" "DISCARDED" "CANCEL" "NOTFOUND" "OPENERR" "READERR"
;; Globali: WatchBefore$ (lettura iniziale), WatchData$ (lettura finale), WatchDiff$ (righe diverse)
(defun EditExcelCompare (FileName ReadSpec / 
                         BookStillOpen ReadOpenBook SetExcelUI SetExcelWindow CompareTables
                         Before After BookName BookOpen Sv Ans Result Res)

	(defun BookStillOpen (BookName / wbs wb found res)
		(if (and BookName MyXL$ (= (type MyXL$) 'VLA-OBJECT))
			(progn
				(setq res (vl-catch-all-apply
							'(lambda ()
								(setq wbs (vlax-get-property MyXL$ 'Workbooks))
								(vlax-for wb wbs
									(if (= (strcase (vlax-get-property wb 'FullName)) BookName)
										(setq found T)
									)
								)
								(vlax-release-object wbs)
							)
						)
				)
				(cond 
					(found T) 
					((vl-catch-all-error-p res) "ERR") 
					(T nil)
				)
			)
			"ERR"
		)
	)
	;
	(defun ReadOpenBook (Spec / res)
		(setq res (vl-catch-all-apply
					'(lambda ()
						(if (member (nth 0 Spec) (GetListSheet))
							(progn 
								(ActiveSheet (nth 0 Spec))
								(ReadColumns (nth 1 Spec) (nth 2 Spec) (nth 3 Spec))
							)
						)
					)
				)
		)
		(if (vl-catch-all-error-p res) nil res)
	)
	;
	;; Mode: "MIN" = interfaccia ridotta, "FULL" = ripristina i valori salvati
	(defun SetExcelUI (Mode / win)
		(if (and MyXL$ (= (type MyXL$) 'VLA-OBJECT))
			(cond
				((= Mode "MIN")
					;; salvo lo stato originale (una sola volta)
					(if (null UiSaved$)
						(setq UiSaved$ (list (vl-catch-all-apply 'vlax-get-property (list MyXL$ 'DisplayFormulaBar))
											 (vl-catch-all-apply 'vlax-get-property (list MyXL$ 'DisplayStatusBar))
										)
						)
					)
					(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'DisplayFormulaBar :vlax-false))
					(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'DisplayStatusBar  :vlax-false))
					;; ribbon nascosto
					(vl-catch-all-apply 'vlax-invoke-method (list MyXL$ 'ExecuteExcel4Macro "SHOW.TOOLBAR(\"Ribbon\",False)"))
				)
				((= Mode "FULL")
					(vl-catch-all-apply 'vlax-invoke-method
					(list MyXL$ 'ExecuteExcel4Macro "SHOW.TOOLBAR(\"Ribbon\",True)"))
					(if UiSaved$
						(progn
							(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'DisplayFormulaBar (car UiSaved$)))
							(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'DisplayStatusBar  (cadr UiSaved$)))
						)
					)
					(setq UiSaved$ nil)
				)
			)
		)
	)
	;
	;
	(defun SetExcelWindow (Show / win)
		(setq win (vl-catch-all-apply 'vlax-get-property (list MyXL$ 'ActiveWindow)))
		(if (not (vl-catch-all-error-p win))
			(progn
				(foreach p '(DisplayHeadings DisplayWorkbookTabs
							DisplayHorizontalScrollBar DisplayVerticalScrollBar)
					(vl-catch-all-apply 'vlax-put-property (list win p (if Show :vlax-true :vlax-false)))
				)
				(vlax-release-object win)
			)
		)
	)
	;; Confronto con tolleranza sui reali. Ritorna lista dei numeri di riga
	;; (1 = prima riga letta) diverse; se cambia il numero di righe, aggiunge le righe in più.
	(defun CompareTables (A B / i nA nB diff ra rb)
		(setq nA (length A) 
		      nB (length B) 
			  i 0
		)
		(while (< i (max nA nB))
			(setq ra (nth i A) 
				  rb (nth i B)
			)
			(if (or (null ra) (null rb)
					(/= (length ra) (length rb))
					(vl-some '(lambda (x y)
                          (not (if (and (numberp x) (numberp y))
                                 (equal x y 1e-6)
                                 (equal x y))))
                       ra rb
					)
				)
				(setq diff (cons (1+ i) diff))
			)
			(setq i (1+ i))
		)
		(reverse diff)
	)
	;
	;; Main
	;
	(setq WatchBefore$ nil WatchData$ nil WatchDiff$ nil)
	(cond
		((not (and FileName (findfile FileName) ReadSpec)) "NOTFOUND")
		(T
			(OpenExcel FileName)
			(if (or (null MyBook$) (/= (type MyBook$) 'VLA-OBJECT))
				(progn 
					(CloseExcel) 
					"OPENERR"
				)
				(progn
					(setq Before (ReadOpenBook ReadSpec))
					(if (null Before)
						(progn 
							(CloseExcel) 
							"READERR"
						)
						(progn
							(setq WatchBefore$ Before)
							(setq BookName (strcase (vlax-get-property MyBook$ 'FullName)))
							(vlax-put-property MyXL$ 'Visible :vlax-true)
							;(SetExcelUI "MIN")
							;(SetExcelWindow nil)
							(vlax-put-property MyXL$ 'DisplayAlerts :vlax-true)
							
							;; attesa: nessun ciclo, solo input dell'utente (ESC = annulla)
							
							(setq Res (vl-catch-all-apply 'getstring
											(list "\nModifica il file in Excel, poi premi Invio qui per confermare (ESC annulla): ")
									)
							)

							(cond
								((vl-catch-all-error-p Res)
									(setq Result "CANCEL")
								)
								(T
									(setq BookOpen (BookStillOpen BookName))
									(if (eq BookOpen T)
										;; Excel ancora aperto
										(progn
											(setq Sv (vl-catch-all-apply 'vlax-get-property (list MyBook$ 'Saved)))
											(if (and (not (vl-catch-all-error-p Sv)) (= Sv :vlax-false))
												(progn
													(initget "Si No")
													(setq Ans (getkword "\nCi sono modifiche non salvate. Salvare? [Si/No] <Si>: "))
													(if (= Ans "No")
														(setq Result "DISCARDED")
														(vl-catch-all-apply 'vlax-invoke-method (list MyBook$ "Save"))
													)
												)
											)
											(if (null Result) 
												(setq After (ReadOpenBook ReadSpec))
											)
											(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'DisplayAlerts :vlax-false))
											;(SetExcelWindow T)
											;(SetExcelUI "FULL")
											(CloseExcel)
										)
										;; file chiuso dall'utente: il disco contiene lo stato finale
										(progn
											;(SetExcelWindow T)
											;(SetExcelUI "FULL")
											(CloseExcel)
											(setq After (ReadTabExcel FileName (nth 0 ReadSpec) (nth 1 ReadSpec) (nth 2 ReadSpec)))
										)
									)
								)
							)

							(if (member Result '("CANCEL"))
								(CloseExcel)
							)

							(cond
								(Result Result)                       ; CANCEL / DISCARDED
								((null After) 
									"READERR"
								)
								(T
									(setq WatchData$ After)
									(setq WatchDiff$ (CompareTables Before After))
									(if WatchDiff$ 
										"MODIFIED" 
										"UNCHANGED"
									)
								)
							)
						)
					)
				)
			)
		)
	)
)
;
(setq File "C:\\Users\\adl20\\AppData\\Local\\Temp\\$VL~~00k.xlsx")
(setq Spec (list	"InfoShape" 
					'("A" "B" "C" "D" "E" "F" "G" "H" "I") 
					'("STR" "STR" "STR" "STR" "INT" "REAL" "REAL" "REAL" "STR") 1))

(setq Rc (EditExcelCompare File Spec))
(princ WatchData$)


;; Chiude un file aperto in Excel.
;; salva:      T = salva le modifiche, nil = chiude senza salvare
;; chiudi-app: T = chiude anche Excel se non restano altri file aperti
(defun chiudi-file-excel (percorso salva chiudi-app / fullpath xl wbs wb wb-name wb-target chiuso)
	(vl-load-com)
	(if (setq fullpath (findfile percorso))
		(progn
			(setq fullpath (strcase (vl-string-translate "/" "\\" fullpath)))
			(setq xl (vl-catch-all-apply 'vlax-get-object '("Excel.Application")))
			(if (not (vl-catch-all-error-p xl))
				(progn
					(setq wbs (vlax-get-property xl 'Workbooks))
					;; Individua il nome del file senza modificare la raccolta durante il ciclo
					(vlax-for wb wbs
						(if (= (strcase (vlax-get-property wb 'FullName)) fullpath)
							(setq wb-name (vlax-get-property wb 'Name))
						)
					)
					(if wb-name
						(progn
							(setq wb-target (vlax-get-property wbs 'Item wb-name))
							(vlax-invoke-method wb-target 'Close (if salva :vlax-true :vlax-false))
							(vlax-release-object wb-target)
							(setq chiuso T)
							(if (and chiudi-app (= (vlax-get-property wbs 'Count) 0))
								(vlax-invoke-method xl 'Quit)
							)
						)
					)
					(vlax-release-object wbs)
					(vlax-release-object xl)
				)
			)
			chiuso
		)
	)
)
