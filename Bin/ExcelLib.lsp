;
(defun IsExcelInstalled ()
	;; T se Excel risulta registrato (non lo avvia)
	(if (vl-registry-read "HKEY_CLASSES_ROOT\\Excel.Application\\CLSID") T nil)
)
;
(defun TestExcel (/ xl ver wasRunning res)
	;; Ritorna la versione come stringa (es. "16.0") se Excel funziona, altrimenti nil
	(setq wasRunning (vlax-get-object "Excel.Application"))
	(if wasRunning
		(progn (vlax-release-object wasRunning) (setq wasRunning T))
	)
	(setq xl (vl-catch-all-apply 'vlax-get-or-create-object (list "Excel.Application")))
	(if (or (vl-catch-all-error-p xl) (null xl))
		nil
		(progn
			(setq ver (vl-catch-all-apply 'vlax-get-property (list xl 'Version)))
			(if (and (not wasRunning) (not (vl-catch-all-error-p ver)))
				(vl-catch-all-apply 'vlax-invoke-method (list xl 'Quit)))
				(vlax-release-object xl)
				(gc)
				(if (vl-catch-all-error-p ver) nil ver)
		)
	)
)
;
(defun ExcelAvailable ()
	(if (null Excel$)
		(setq Excel$
			(cond
				((not (IsExcelInstalled)) "-1")
				((TestExcel))
				(T "-2")
			)
		)
	)
	(and (/= Excel$ "-1") (/= Excel$ "-2"))
)
;
(defun ExcelToFront1 ()
	(if (and MyXL$ (= (type MyXL$) 'VLA-OBJECT))
		(progn
			(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'Visible :vlax-true))
			;; se minimizzato, lo ripristina (-4143 = xlNormal, -4137 = xlMaximized)
			(if (= (vl-catch-all-apply 'vlax-get-property (list MyXL$ 'WindowState)) -4140)
				(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'WindowState -4143))
			)
			;; porta davanti la finestra del workbook
			(if (and MyBook$ (= (type MyBook$) 'VLA-OBJECT))
				(vl-catch-all-apply 'vlax-invoke-method (list MyBook$ 'Activate))
			)
			(vl-catch-all-apply 'vlax-invoke-method (list MyXL$ 'ActiveWindow))
			T
		)
	)
)
;
(defun ExcelToFront2 (/ sh)
	(setq sh (vlax-create-object "WScript.Shell"))
	(if sh
		(progn
			(vl-catch-all-apply 'vlax-invoke-method
						(list sh 'AppActivate (vlax-get-property MyXL$ 'Caption))
			)
			(vlax-release-object sh)
		)
	)
)
;
(defun SetExcelValue ()
	(setq ProcessExcelActive$ 	nil
		  MyXL$ 				nil 
		  MyBook$ 				nil 
		  MySheet$ 				nil 
		  MySheets$ 			nil 
		  MyCell$ 				nil
	)
)
;
(defun PrintExcelValue ()
	(princ "\nProcess Active ") (princ ProcessExcelActive$)
	(princ "\nApplication    ") (princ MyXL$)
	(princ "\nBook           ") (princ MyBook$)
	(princ "\nSheet Active   ") (princ MySheet$)
	(princ "\nSheet List     ") (princ MySheets$)
	(princ "\nValue Cell     ") (princ MyCell$)
)
;
(defun IsProcessExcelActive (/ obj)
	(setq obj (vlax-get-object "Excel.Application"))
	(if obj
		(progn 
			(vlax-release-object obj) 
			T
		)
		nil
	)
)
;
(defun IsFileOpenInExcel (FileName / lst)
	(setq lst (mapcar 'strcase (GetOpenWorkbooks)))
	(if (member (strcase FileName) lst) T nil)
)		
;
(defun OpenExcel (Exfile / res)
	(if (findfile Exfile)
		(progn
			(SetExcelValue)
			(setq ProcessExcelActive$ (IsProcessExcelActive))
			(setq MyXL$ (vlax-get-or-create-object "Excel.Application"))
			(if MyXL$
				(progn
					(setq VisibleProcess$ (vlax-get-property MyXL$ 'Visible))
					(setq AlertProcess$   (vlax-get-property MyXL$ 'DisplayAlerts))
					(vlax-put-property MyXL$ 'Visible       :vlax-false)
					(vlax-put-property MyXL$ 'DisplayAlerts :vlax-false)
					(setq res (vl-catch-all-apply 'vla-open	(list (vlax-get-property MyXL$ "WorkBooks") Exfile)))
					(if (vl-catch-all-error-p res)
						(progn
							(princ (strcat "\nErrore apertura: " (vl-catch-all-error-message res)))
							(setq MyBook$ nil)
							(CloseExcel)
							nil
						)
						(setq MyBook$ res)
					)
				)
			)
		)
	)
)
;
(defun GetBookName (Prop / res)
	;; Prop: "Name", "FullName" o "Path" (nil = "FullName")
	;; Ritorna una stringa, oppure nil se non c'è un workbook aperto.
	;(OpenExcel "C:\\Dati\\Ordini.xlsx")
	;(GetBookName "FullName")   ; -> "C:\\Dati\\Ordini.xlsx"
	;(GetBookName "Name")       ; -> "Ordini.xlsx"
	;(GetBookName "Path")       ; -> "C:\\Dati"	
	
	(if (null Prop) (setq Prop "FullName"))
	(if (and MyBook$ (= (type MyBook$) 'VLA-OBJECT))
		(progn
			(setq res (vl-catch-all-apply 'vlax-get-property (list MyBook$ Prop)))
			(if (vl-catch-all-error-p res) nil res)
		)
	)
)
;
(defun GetOpenWorkbooks (/ xl wbs lst wb)
	; Se Excel era già aperto dall'utente con altri file, puoi elencarli tutti dalla collezione Workbooks:
	(setq xl (vlax-get-object "Excel.Application"))
	(if xl
		(progn
			(setq wbs (vlax-get-property xl 'Workbooks))
			(vlax-for wb wbs
				(setq lst (cons (vlax-get-property wb 'FullName) lst))
			)
			(vlax-release-object wbs)
			(vlax-release-object xl)
			(reverse lst)
		)
	)
)
;
(defun CloseExcel ()
	(if MyBook$
		(vl-catch-all-apply 'vlax-invoke-method (list MyBook$ "Close" :vlax-false))
	)
	(if MyXL$
		(if (not ProcessExcelActive$)
			(vl-catch-all-apply 'vlax-invoke-method (list MyXL$ "Quit"))
			(progn
				(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'Visible VisibleProcess$))
				(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'DisplayAlerts AlertProcess$))
			)
		)
	)
	(if (and MySheet$  (= (type MySheet$)  'VLA-OBJECT)) (vlax-release-object MySheet$))
	(if (and MyBook$   (= (type MyBook$)   'VLA-OBJECT)) (vlax-release-object MyBook$))
	(if (and MyXL$     (= (type MyXL$)     'VLA-OBJECT)) (vlax-release-object MyXL$))
	(SetExcelValue)
	(gc)
)
;
(defun GetListSheet (/ itm)
	(setq MySheets$ nil)
	(vlax-for itm (vlax-get-property MyBook$ "Sheets")
		(setq MySheets$ (cons (vlax-get-property itm "Name") MySheets$))
	)
	(setq MySheets$ (reverse MySheets$))
)
;
(defun ActiveSheet (Sheet)
	(if Sheet
		(progn
			(setq MySheet$ (vl-catch-all-apply 'vlax-get-property (list (vlax-get-property MyBook$ "Sheets") "Item" Sheet)))
			(if (not (vl-catch-all-error-p MySheet$))
				(vlax-invoke-method MySheet$ "Activate")
				(setq MySheet$ nil)
			)
		)
		(setq MySheet$ nil)
	)
)
;
(defun UseSheet (Name)
	(if (member Name (GetListSheet))
		(ActiveSheet Name)
		(AddSheet Name)
	)
	MySheet$
)
;
(defun AddSheet (Name / Sheets Last res)
	(if MyBook$
		(progn
			(setq Sheets (vlax-get-property MyBook$ 'Sheets))
			(setq Last   (vlax-get-property Sheets 'Item (vlax-get-property Sheets 'Count)))
			;; Add(Before, After): inserisco dopo l'ultimo foglio
			(setq res (vl-catch-all-apply 'vlax-invoke-method (list Sheets 'Add :vlax-missing Last)))
			(if (vl-catch-all-error-p res)
				(progn 
					(princ (strcat "\nErrore AddSheet: " (vl-catch-all-error-message res))) 
					nil
				)
				(progn
					(setq MySheet$ res)            ; il nuovo foglio diventa quello attivo
					(if Name (RenameSheet Name))
					MySheet$
				)
			)
		)
	)
)
;
(defun RenameSheet (NewName)
	(if (and MySheet$ NewName)
		(not (vl-catch-all-error-p
			 (vl-catch-all-apply 'vlax-put-property
             (list MySheet$ 'Name NewName)))
		)
	)
)
;
(defun GetCell (Cell / MyRange val)
	(setq MyCell$ nil)
	(if (and Cell MySheet$)
		(progn
			(setq MyRange (vlax-get-property MySheet$ 'Range Cell))
			(setq val (vlax-variant-value (vlax-get-property MyRange 'Value2)))
			(vlax-release-object MyRange)
			(setq MyCell$ val)
		)
	)
	MyCell$
)
;
(defun SetColumn (Column Type / Fmt Rng)
	;; Column: intervallo Excel (es. "C:C", "D2:D100")
	;; Type  : "Str", "Real", "Int" (non distingue maiuscole)
	(if (and Column Type MySheet$)
		(progn
			(setq Fmt
				(cond
					((= (strcase Type) "STR")  "@")
					;((= (strcase Type) "REAL") "Standard")
					((= (strcase Type) "INT")  "0")
				)
			)
			(if Fmt
				(progn
					(setq Rng (vlax-get-property MySheet$ 'Range Column))
					(vlax-put-property Rng 'NumberFormat Fmt)
					(vlax-release-object Rng)
					T
				)
			)
		)
	)
)
;
(defun ReadCells (LstColl LstRow / Rtn LstTmp Row Coll)
	(if (and LstColl LstRow MySheet$)
		(foreach Row LstRow
			(setq LstTmp nil)
			(foreach Coll LstColl
				(setq LstTmp
					(cons (if (/= Coll "N.D.") (GetCell (strcat Coll Row)) nil)	LstTmp)
				)
			)
			(setq Rtn (cons (reverse LstTmp) Rtn))
		)
	)
	(reverse Rtn)
)
;
(defun GetLastRow (Coll / MaxRow Rng Last)
	;; Ultima riga con un valore nella colonna indicata (es. "B"). Ritorna 0 se vuota.
	(setq MaxRow (vlax-get-property (vlax-get-property MySheet$ 'Rows) 'Count))
	(setq Rng    (vlax-get-property MySheet$ 'Range (strcat Coll (itoa MaxRow))))
	(setq Last   (vlax-get-property (vlax-get-property Rng 'End -4162)   ; xlUp = -4162
                 'Row)
	)
	(vlax-release-object Rng)
	;; se la colonna è completamente vuota, End(xlUp) arriva a riga 1:
	;; controllo che A1 sia davvero piena
	(if (and (= Last 1)
			(null (vlax-variant-value (vlax-get-property (vlax-get-property MySheet$ 'Range (strcat Coll "1")) 'Value2)))
		)
		0
		Last
	)
)
;
(defun GetColumn (Coll StartRow EndRow Typ / Rng Val Rtn)
	;; Legge una colonna da StartRow fino a EndRow (se EndRow è nil usa l'ultima riga piena).
	;; Ritorna una lista di valori (nil per le celle vuote).
	(if (null EndRow) (setq EndRow (GetLastRow Coll)))
	(if (and MySheet$ (>= EndRow StartRow))
		(progn
			(setq Rng (vlax-get-property MySheet$ 'Range (strcat Coll (itoa StartRow) ":" Coll (itoa EndRow))))
			(setq Val (vlax-variant-value (vlax-get-property Rng 'Value2)))
			(vlax-release-object Rng)
			(setq Rtn
				(if (= (type Val) 'SAFEARRAY)
					(mapcar '(lambda (r) (ConvVal (CleanVal (car r)) Typ))
							(vlax-safearray->list Val))
					(list (ConvVal (CleanVal Val) Typ))
				)
			)
		)
	)
	Rtn
)
;
(defun CleanVal (v / res)
	(cond
		((= (type v) 'VARIANT)
			(if (member (vlax-variant-type v) '(0 1 10))   ; empty, null, error
				nil
				(progn
					(setq res (vl-catch-all-apply 'vlax-variant-value (list v)))
					(if (vl-catch-all-error-p res) nil (CleanVal res))
				)
			)
		)
		((member v '(:vlax-null :vlax-empty))
			nil
		)
		(T 
			v
		)
	)
)
;
(defun ConvVal (v Typ)
	(cond
		((or (null v) (null Typ))
			v
		)
		((= Typ "STR")
			(cond 
				((= (type v) 'STR)  v)
					((numberp v)       (rtos v 2 8)   ; 5.0 -> "5", 2.5 -> "2.5"
				)
				(T
					(vl-princ-to-string v)
				)
			)
		)
		((= Typ "INT")
			(cond ((= (type v) 'INT)  v)
				((= (type v) 'REAL) 
					(fix (+ v (if (minusp v) -0.5 0.5)))  ; arrotonda
				)
				((= (type v) 'STR)  
					(atoi v)
				)
				(T 
					nil
				)
			)
		)
		((= Typ "REAL")
			(cond 
				((= (type v) 'REAL) 
					v
				)
				((= (type v) 'INT)  
					(float v)
				)
				((= (type v) 'STR)  
					(atof (vl-string-translate "," "." v))  ; "1,5" -> 1.5
				)
				(T 
					nil
				)
			)
		)
		(T
			v
		)
	)
)
;
(defun MakeNilList (n / l) 
	(repeat n (setq l (cons nil l))) 
	l
)
;
(defun ReadColumns (LstColl LstType StartRow / Rtn Last Cols Typs Coll Col)
	(setq Rtn nil)
	(if (and LstColl MySheet$)
		(progn
			(setq Last 0)
			(foreach Coll LstColl
				(if (/= Coll "N.D.") (setq Last (max Last (GetLastRow Coll))))
			)
			(if (>= Last StartRow)
				(progn
					(setq Typs LstType)
					(foreach Coll LstColl
						(setq Col
							(if (/= Coll "N.D.")
								(GetColumn Coll StartRow Last (car Typs))
								(MakeNilList (1+ (- Last StartRow)))
							)
						)
						(setq Cols (append Cols (list Col)))
						(setq Typs (cdr Typs))
					)
					;; trasposizione: da lista di colonne a lista di righe
					(setq Rtn (apply 'mapcar (cons 'list Cols)))
				)
			)
		)
	)
	Rtn
)
;
(defun ReadTabExcel (FileXls Sheet LstColumns TypeValue / res Tabella)
	(if (and FileXls (findfile FileXls) Sheet)
		(progn
			(OpenExcel FileXls)
			(if MyBook$
				(progn
					(setq res
						(vl-catch-all-apply
							'(lambda ()
								(if (member Sheet (GetListSheet))
									(progn
										(ActiveSheet Sheet)
										(ReadColumns LstColumns TypeValue 1)
									)
									(progn (princ (strcat "\n" Sheet " non trovato.")) nil)
								)
							)
						)
					)
					(CloseExcel)
					(if (vl-catch-all-error-p res)
						(princ (strcat "\nErrore: " (vl-catch-all-error-message res)))
						(setq Tabella res)
					)
				)
			)
		)
		(princ "\n[ReadTabExcel]File non trovato.")
	)
	Tabella
)
;
(defun NewExcel (/ res)
	;; Crea un nuovo workbook (invisibile) con un foglio attivo.
	;; Ritorna MyBook$ oppure nil.
	(SetExcelValue)
	(setq ProcessExcelActive$ (IsProcessExcelActive))
	(setq MyXL$ (vlax-get-or-create-object "Excel.Application"))
	(if MyXL$
		(progn
			(setq VisibleProcess$ (vlax-get-property MyXL$ 'Visible))
			(setq AlertProcess$   (vlax-get-property MyXL$ 'DisplayAlerts))
			(vlax-put-property MyXL$ 'Visible       :vlax-false)
			(vlax-put-property MyXL$ 'DisplayAlerts :vlax-false)
			(setq res (vl-catch-all-apply
						'vlax-invoke-method
						(list (vlax-get-property MyXL$ "WorkBooks") "Add"))
			)
			(if (vl-catch-all-error-p res)
				(progn
					(princ (strcat "\nErrore creazione: " (vl-catch-all-error-message res)))
					(CloseExcel)
					nil
				)
				(progn
					(setq MyBook$  res)
					(setq MySheet$ (vlax-get-property MyBook$ "ActiveSheet"))
					MyBook$
				)
			)
		)
	)
)
;
(defun SetCell (Cell Val / Rng)
	; Scrivere una cella
	(if (and Cell MySheet$)
		(progn
			(setq Rng (vlax-get-property MySheet$ 'Range Cell))
			(vlax-put-property Rng 'Value2 (if Val Val ""))
			(vlax-release-object Rng)
			T
		)
	)
)
;
(defun SetTable (StartCell Tabella / nRow nCol arr i j r v Rng)
	;
	;  Scrive Tabella a partire dalla cella 
	;  StartCell   "A1"
	;  Tabella    '(("Order" "Phase" "Name" "Qty" "Tk" "Mat")
    ;               ("ORD01" "F1"    "P001" 10     8.0  "S355")
    ;               ("ORD01" "F1"    "P002" 4      12.0 "S275")
    ;               ("ORD02" "F2"    "P003" 25     6.0  nil))

	(if (and Tabella MySheet$)
		(progn
			(setq nRow (length Tabella)
				  nCol (apply 'max (mapcar 'length Tabella)))
			;; array 2D di variant: indici 0..n-1
			(setq arr (vlax-make-safearray vlax-vbVariant
					  (cons 0 (1- nRow)) (cons 0 (1- nCol))))
			(setq i 0)
			(foreach r Tabella
				(setq j 0)
				(foreach v r
					(vlax-safearray-put-element arr i j
						(cond
							((null v)           "")
							((numberp v)        (float v))
							((= (type v) 'STR)  v)
							(T                  (vl-princ-to-string v))
						)
					)
					(setq j (1+ j))
				)
				(setq i (1+ i))
			)
			;; intervallo di destinazione: dalla cella di partenza, nRow x nCol
			(setq Rng (vlax-get-property MySheet$ 'Range StartCell))
			(setq Rng (vlax-get-property Rng 'Resize nRow nCol))
			(vlax-put-property Rng 'Value2 arr)
			(vlax-release-object Rng)
			T
		)
	)
)
;
(defun SaveExcelAs (FileName / ext Fmt res)

	;	(SaveExcelAs "C:\\Dati\\Export.xlsx")
	;	(SaveExcelAs "C:\\Dati\\Export.csv")
	;	(SaveExcelAs "C:\\Dati\\Export.xls")

	(if (and MyBook$ FileName)
		(progn
			(setq ext (vl-filename-extension FileName))
			(setq Fmt
				(if ext
					(cond
						((= (strcase ext T) ".xlsx") 51)
						((= (strcase ext T) ".xlsm") 52)
						((= (strcase ext T) ".xls")  56)
						;((= (strcase ext T) ".csv")  62)   ; usa 6 con Excel precedente al 2016
						((= (strcase ext T) ".csv")  6)
						((= (strcase ext T) ".txt")  20)
					)
				)
			)
			(if Fmt
				(progn
					(if (findfile FileName) (vl-file-delete FileName))
					(setq res (vl-catch-all-apply 'vla-SaveAs (list MyBook$ FileName Fmt nil nil nil nil nil nil nil nil nil nil)))
					(if (vl-catch-all-error-p res)
						(progn
							(princ (strcat "\nErrore salvataggio: " (vl-catch-all-error-message res)))
							nil
						)
						T
					)
				)
				(progn
					(princ "\nEstensione non riconosciuta: usa .xlsx, .xlsm, .xls, .csv o .txt")
					nil
				)
			)
		)
	)
)
;
(defun SetAlign (Range Horiz Vert / Rng)
	;; Allinea un intervallo (es. "A1:F20", "A:A", "B2").
	;; Horiz / Vert: costanti Excel oppure nil per non modificare.
	(if (and Range MySheet$)
		(progn
			(setq Rng (vlax-get-property MySheet$ 'Range Range))
			(if Horiz (vlax-put-property Rng 'HorizontalAlignment Horiz))
			(if Vert  (vlax-put-property Rng 'VerticalAlignment   Vert))
			(vlax-release-object Rng)
			T
		)
	)
)

;
(defun AlignTable (StartCell Tabella Horiz Vert / Rng nRow nCol)
	;; Centra l'area occupata da Tabella scritta a partire da StartCell
	(if (and Tabella MySheet$)
		(progn
			(setq nRow (length Tabella)
				  nCol (apply 'max (mapcar 'length Tabella))
			)
			(setq Rng (vlax-get-property MySheet$ 'Range StartCell))
			(setq Rng (vlax-get-property Rng 'Resize nRow nCol))
			(if Horiz (vlax-put-property Rng 'HorizontalAlignment Horiz))
			(if Vert  (vlax-put-property Rng 'VerticalAlignment   Vert))
			(vlax-release-object Rng)
			T
		)
	)
)

;
(defun SetBold (Range / Rng)
	;; Grassetto su un intervallo (es. riga di intestazione)
	(setq Rng (vlax-get-property MySheet$ 'Range Range))
	(vlax-put-property (vlax-get-property Rng 'Font) 'Bold :vlax-true)
	(vlax-release-object Rng)
)
;
(defun SetCellColor (Range Color / Rng Int)
	;; Sfondo di un intervallo (es. "A1", "A1:F1", "C:C")
	(if (and Range Color MySheet$)
		(progn
			(setq Rng (vlax-get-property MySheet$ 'Range Range))
			(setq Int (vlax-get-property Rng 'Interior))
			(vlax-put-property Int 'Color Color)
			(vlax-release-object Int)
			(vlax-release-object Rng)
			T
		)
	)
)
;
(defun RGB2XlCell (r g b)

	;Colori comuni (R G B)
	;Colore	RGB
	;Rosso	255 0 0
	;Verde	0 176 80
	;Giallo	255 255 0
	;Azzurro chiaro	200 220 255
	;Grigio chiaro	217 217 217
	;Arancione	255 192 0
	
	(+ r (* g 256) (* b 65536))
)
;
(defun SetBorder (Range Edge Style Weight Color / Rng Brd)

	;	Bordo (Edge)		Valore
	;	xlEdgeLeft			7
	;	xlEdgeTop			8
	;	xlEdgeBottom		9
	;	xlEdgeRight			10
	;	xlInsideVertical	11
	;	xlInsideHorizontal	12
	
	;	Stile (LineStyle)	Valore
	;	continuo			1
	;	tratteggiato		-4115
	;	punteggiato			-4118
	;	nessuno				-4142
	
	;	Spessore (Weight)	Valore
	;	sottile (hairline)	1
	;	sottile				2
	;	medio				-4138
	;	spesso				4


	(if (and Range Edge MySheet$)
		(progn
			(setq Rng (vlax-get-property MySheet$ 'Range Range))
			(setq Brd (vlax-get-property (vlax-get-property Rng 'Borders) 'Item Edge))
			(vlax-put-property Brd 'LineStyle (if Style Style 1))
			(if Weight (vlax-put-property Brd 'Weight Weight))
			(if Color  (vlax-put-property Brd 'Color  Color))
			(vlax-release-object Brd)
			(vlax-release-object Rng)
			T
		)
	)
)
;
(defun SetGrid (Range Weight Color / e)
	;; Griglia completa: contorno esterno + linee interne
	(foreach e '(7 8 9 10 11 12)
		(SetBorder Range e 1 (if Weight Weight 2) Color)
	)
)
;
(defun AutoFitColumns (Range / Rng)
	;; Larghezza colonne adattata al contenuto
	(setq Rng (vlax-get-property MySheet$ 'Range Range))
	(vlax-invoke-method (vlax-get-property Rng 'Columns) 'AutoFit)
	(vlax-release-object Rng)
)
;
;
; =================  FUNZIONI PUBBLICHE  =======================
;
(defun UpDateQuantityImportDxf (FileXls Sheet LstColumns TypeValue / CheckUniqValue BuildTab
																	 Tab NewTab SselBom LstBom itm obj
																	 NameShape Record Order Phase Qta Tk Mat)
	;																												Order   Phase  Name  Qta   Tk     Mat
	; es (UpDateQuantityImportDxf "C:\\Users\\adl20\\Desktop\\EasyCutNesting Beta\\Test\\MergeInfo.xlsx" "Foglio1" '("A"     "B"   "C"   "D"   "E"    "F") 
	;																												'("STR" "STR" "STR" "INT" "REAL" "STR"))
	; LstColumns	TypeValue
	; A Order		Str
	; B Phase		Str
	; C Name		Str
	; D Qty			Int
	; E Tk			Real
	; F Mat			Str
	(defun CheckUniqValue (Tabella / Rtn LstCheck Val)
		(setq Rtn T)
		(while (and Rtn Tabella)
			(setq Val (caddr (car Tabella)))
			(if (member Val LstCheck)
				(setq Rtn nil)
				(setq LstCheck (cons Val LstCheck))
			)
			(setq Tabella (cdr Tabella))
		)
		Rtn
	)
	;
	(defun BuildTab (Tab / itm Rtn)
		;; riordina: (Order Phase Name Qty Tk Mat) -> (Name Order Phase Qty Tk Mat)
		(foreach itm Tab
			(setq Rtn (cons (list (nth 2 itm) (nth 0 itm) (nth 1 itm)
								  (nth 3 itm) (nth 4 itm) (nth 5 itm))
							Rtn))
		)
		(reverse Rtn)
	)
	;
	; Main ++++
	;
	(setq Tab (ReadTabExcel FileXls Sheet LstColumns TypeValue))
	(if (and Tab (CheckUniqValue Tab))
		(progn
			(setq NewTab (BuildTab Tab))
			(setq SselBom (ssget "_X" (list (cons 67 0) (list -3 (list $RgpShapeTarget)))))
			(if SselBom
				;   tag IDSHAPE
				;   tag ORDERSHAPE
				;   tag PHASESHAPE
				;   tag MKSHAPE
				;   tag TKSHAPE
				;   tag LENGTHSHAPE
				;   tag HEIGHTSHAPE
				;   tag MATSHAPE
				;   tag LASTMODIFYSHAPE
				;   tag PERIMETERSHAPE
				;   tag WEIGTHSHAPE
				;   tag TYPESHAPE
				;   tag JOUSHAPE
				;   tag COMPSHAPE
				;   tag TIMECUTSHAPE
				;   tag QTASHAPE
				(progn
					(setq LstBom (LM:ss->ent SselBom))
					(foreach itm LstBom
						(setq obj       (vlax-ename->vla-object itm))
						(setq NameShape (LM:vl-getattributevalue obj "MKSHAPE"))
						(setq Record    (assoc NameShape NewTab))
						(if Record
							(progn
								(setq Order (nth 1 Record)
									  Phase (nth 2 Record)
									  Qta   (nth 3 Record)
									  Tk    (nth 4 Record)
									  Mat   (nth 5 Record)
								)
								(LM:vl-setattributevalue obj "ORDERSHAPE" (if Order Order ""))
								(LM:vl-setattributevalue obj "PHASESHAPE" (if Phase Phase ""))
								(LM:vl-setattributevalue obj "QTASHAPE"   (if Qta  (LM:Rtos Qta 2 0) ""))
								(LM:vl-setattributevalue obj "TKSHAPE"    (if Tk   (LM:Rtos Tk 2 1) ""))
								(LM:vl-setattributevalue obj "MATSHAPE"   (if Mat  Mat ""))
							)
							(princ (strcat "\nNon trovato in Excel: " (vl-princ-to-string NameShape)))
						)
					)
				)
				(princ "\nNessun blocco trovato.")
			)
		)
		(princ "\nTabella vuota o nomi duplicati: aggiornamento annullato.")
	)
	(princ)
)
;
;
(defun ShowTable (Tabella Titoli / ValToStr
								   fn f id Rows Widths Pos Tabs w r c s)

	(defun ValToStr (v)
		;; Converte qualsiasi valore in stringa (nil -> "")
		(cond
			((null v)
				""
			)
			((= (type v) 'REAL)
				(rtos v 2 4)
			)
			((= (type v) 'INT)   
				(itoa v)
			)
			((= (type v) 'STR)
				v
			)
			(T
				(vl-princ-to-string v)
			)
		)
	)
	;
	;
	; Main
	;
	;; Tabella: lista di righe. Titoli: lista di intestazioni (oppure nil)
	(setq Rows (mapcar '(lambda (r) (mapcar 'ValToStr r)) Tabella))
	(if Titoli 
		(setq Rows (cons Titoli Rows))
	)
	;; larghezza massima di ogni colonna
	(setq Widths (mapcar '(lambda (x) 0) (car Rows)))
	(foreach r Rows
		(setq Widths (mapcar '(lambda (w s) (max w (strlen s))) Widths r))
	)

	;; posizione dei tab
	(setq Pos 0 Tabs "")
	(foreach w Widths
		(setq Pos  (+ Pos w 2))
		(setq Tabs (strcat Tabs (itoa Pos) " "))
	)

	;; DCL temporaneo
	(setq fn (vl-filename-mktemp "tabxls" nil ".dcl"))
	(setq f  (open fn "w"))
	(write-line "tabxls : dialog { label = \"Dati letti da Excel\";" f)
	(write-line
		;(strcat ": list_box { key = \"lst\"; fixed_width_font = true; height = 20; width = "
        ;    (itoa (min 140 (+ Pos 4)))
        ;    "; tabs = \"" Tabs "\"; }"
		;)
		(strcat ": list_box { key = \"lst\"; height = 20; width = "
            (itoa (min 140 (+ Pos 4)))
            "; tabs = \"" Tabs "\"; }"
		)
		f
	)
	(write-line "ok_only; }" f)
	(close f)

	(setq id (load_dialog fn))
	(if (new_dialog "tabxls" id)
		(progn
			(start_list "lst")
			(foreach r Rows
				(setq s "")
				(foreach c r 
					(setq s (strcat s c "\t"))
				)
				(add_list s)
			)
			(end_list)
			(start_dialog)
		)
	)
	(unload_dialog id)
	(vl-file-delete fn)
	(princ)
)	
;
;
(defun DrawTable (Tabella Titoli Titolo TxtH / ValToStr
											   pt doc spc tbl Rows nCol nRow
											   Widths r c i j s)



	;; Inserisce una tabella AutoCAD con i dati letti da Excel.
	;; Tabella: lista di righe | Titoli: lista di intestazioni (o nil)
	;; Titolo: testo della riga titolo | TxtH: altezza testo (es. 2.5)
	;; Ritorna l'oggetto tabella (VLA) oppure nil se annullato.
	(defun ValToStr (v)
		;; Converte qualsiasi valore in stringa (nil -> "")
		(cond
			((null v)
				""
			)
			((= (type v) 'REAL)
				(rtos v 2 4)
			)
			((= (type v) 'INT)   
				(itoa v)
			)
			((= (type v) 'STR)
				v
			)
			(T
				(vl-princ-to-string v)
			)
		)
	)
	;
	;
	; Main
	;
	(if (and Tabella (setq pt (getpoint "\nPunto di inserimento tabella: ")))
		(progn
			(if (null TxtH) (setq TxtH 2.5))
			(setq Rows (mapcar '(lambda (r) (mapcar 'ValToStr r)) Tabella))
			(setq nCol (length (car Rows)))
			;; intestazioni: se mancano, genero "Col 1", "Col 2", ...
			(if (null Titoli)
				(progn
					(setq i 0)
					(repeat nCol
						(setq i (1+ i))
						(setq Titoli (append Titoli (list (strcat "Col " (itoa i)))))
					)
				)
			)
			;; riga 0 = titolo, riga 1 = intestazioni, poi i dati
			(setq nRow (+ 2 (length Rows)))

			;; larghezza massima di ogni colonna (in caratteri)
			(setq Widths (mapcar 'strlen Titoli))
			(foreach r Rows
				(setq Widths (mapcar '(lambda (w s) (max w (strlen s))) Widths r))
			)

			(setq doc (vla-get-ActiveDocument (vlax-get-acad-object)))
			(setq spc (if (= 1 (getvar "TILEMODE"))
							(vla-get-ModelSpace doc)
							(vla-get-PaperSpace doc)))
			(setq tbl (vla-AddTable spc (vlax-3d-point pt) nRow nCol (* TxtH 2.0) 20.0))

			;; evita il ridisegno a ogni scrittura (molto più veloce)
			(vla-put-RegenerateTableSuppressed tbl :vlax-true)

			;; altezza testo per tipo di riga: 1 = dati, 2 = titolo, 4 = intestazione
			(vla-SetTextHeight tbl 1 TxtH)
			(vla-SetTextHeight tbl 2 (* TxtH 1.4))
			(vla-SetTextHeight tbl 4 TxtH)

			;; larghezza colonne
			(setq j 0)
			(foreach w Widths
				(vla-SetColumnWidth tbl j (+ (* w TxtH 0.85) (* TxtH 2.0)))
				(setq j (1+ j))
			)

			;; titolo
			(vla-SetText tbl 0 0 (if Titolo Titolo "Dati Excel"))

			;; intestazioni
			(setq j 0)
			(foreach c Titoli
				(vla-SetText tbl 1 j c)
				(setq j (1+ j))
			)

			;; dati
			(setq i 2)
			(foreach r Rows
				(setq j 0)
				(foreach c r
					(vla-SetText tbl i j c)
					(setq j (1+ j))
				)
				(setq i (1+ i))
			)

			(vla-put-RegenerateTableSuppressed tbl :vlax-false)
			(vla-Update tbl)
			tbl
		)
	)
)
;
;
(defun PollingExcelFile01 (FileName Secs Dbg / BookStillOpen
											   FileT0 Now TimeStart Result Res Sv Changed Ans
											   BookName Open Gone SawDirty Done WatchData)

	;; Apre FileName in Excel (visibile) e attende che l'utente lo salvi.
	;; Secs: tempo massimo di attesa in secondi (nil = 600)
	;; Ritorna:
	;;   "SAVED"    = file salvato (data su disco cambiata, nessuna modifica pendente)
	;;   "CLOSED"   = l'utente ha chiuso il file senza salvare
	;;   "TIMEOUT"  = tempo scaduto
	;;   "CANCEL"   = interrotto con ESC
	;;   "NOTFOUND" = file inesistente
	;;   "OPENERR"  = apertura non riuscita

	;; ritorno: CLOSED  Done=T  Gone=2  file chiuso senza modifiche
	;; ritorno: SAVED   Done=T  Gone=2  file chiuso con modifiche
	;; ritorno: SAVED   Done=T  Gone=0  file salvato con modifiche
	;
	; questa funzione ritorna l'attivtà eseguita nel file excel
	;
	(defun BookStillOpen (BookName / wbs wb found res)
		;; T      = workbook ancora aperto
		;; nil    = Excel risponde ma il workbook non c'è più
		;; :err   = Excel non risponde / oggetto non valido
		(if (and BookName MyXL$ (= (type MyXL$) 'VLA-OBJECT))
			(progn
				(setq res (vl-catch-all-apply '(lambda ()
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
					(found 
						T
					)                          ; trovato: vale anche se c'è stato un errore dopo
					((vl-catch-all-error-p res) 
						"ERR"
					)
					(T nil)
				)
			)
			"ERR"
		)
	)
	;
	;
	; Main ++++++++++++++
	;
	(if (null Secs) (setq Secs 600))
	
	(cond
		((not (and FileName (findfile FileName)))
			(if Dbg (princ "\nFile non trovato."))
			"NOTFOUND"
		)
		(T
			;; la data va letta PRIMA di aprire: con il file aperto vale nil
			(setq FileT0 (vl-file-systime FileName))
			(OpenExcel FileName)
			(if (or (null MyBook$) (/= (type MyBook$) 'VLA-OBJECT))
				(progn 
					(CloseExcel) 
					"OPENERR"
				)
				(progn
					(vlax-put-property MyXL$ 'Visible       :vlax-true)
					(vlax-put-property MyXL$ 'DisplayAlerts :vlax-true)
					(setq BookName  (strcase (vlax-get-property MyBook$ 'FullName)))
					(setq TimeStart (getvar "DATE"))
					(setq Gone 0 Done nil SawDirty nil)
					(if Dbg (princ "\nSalva in Excel (Ctrl+S). Per annullare torna in AutoCAD e premi ESC."))

					(while (not Done)
					
						(setq Res (vl-catch-all-apply '(lambda () (command "_.delay" 500) T)))
						(if (vl-catch-all-error-p Res)
							(setq Result "CANCEL" Done T)
							(progn
								(setq Open (BookStillOpen BookName))
								;; giri consecutivi in cui il file non risulta aperto
								(setq Gone (if (null Open) (1+ Gone) 0))
								(if Open
									(progn
										(setq Sv (vl-catch-all-apply 'vlax-get-property (list MyBook$ 'Saved)))
										(if (= Sv :vlax-false) (setq SawDirty T))
									)
								)
								(if Dbg
									(princ (strcat "\n[dbg] Open=" (vl-princ-to-string Open)
											" Gone=" (itoa Gone)
											" SawDirty=" (vl-princ-to-string SawDirty))
									)
								)
								(cond
									;; chiuso (2 giri consecutivi): ora la data è leggibile
									((>= Gone 2)
										(setq Now (vl-file-systime FileName))
										(setq Changed (and FileT0 Now (not (equal FileT0 Now))))
										(setq Result (if Changed "SAVED" "CLOSED") Done T)
									)
									;; salvato a file ancora aperto: era sporco, ora è pulito
									((and SawDirty Open (= Sv :vlax-true))
										(setq Result "SAVED" Done T)
									)
									;; timeout
									((> (* 86400.0 (- (getvar "DATE") TimeStart)) Secs)
										(setq Result "TIMEOUT" Done T)
									)
								)
							)
						)
					)
					(if Dbg (princ (strcat "\n[dbg] uscito dal ciclo: " (vl-princ-to-string Result))))
					
					;; uscita con modifiche pendenti: chiedo
					
					(if (and 	(member Result '("TIMEOUT" "CANCEL"))
								(BookStillOpen BookName)
								(= (vl-catch-all-apply 'vlax-get-property (list MyBook$ 'Saved))
								:vlax-false)
						)
						(progn
							(initget "Si No")
							(setq Ans (getkword "\nCi sono modifiche non salvate. Salvare? [Si/No] <No>: "))
							(if (= Ans "Si")
								(progn
									(vl-catch-all-apply 'vlax-invoke-method (list MyBook$ "Save"))
									(setq Result "SAVED")
								)
							)
						)
					)
					(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'DisplayAlerts :vlax-false))
					
					
					(CloseExcel)
					
					(if Dbg (princ (strcat 	"\n[dbg] ritorno: " (vl-princ-to-string Result)
											"  Done=" (vl-princ-to-string Done)
											"  Gone=" (vl-princ-to-string Gone)))
					)
					Result
				)
			)
		)
	)
)
;
;
(defun PollingExcelFile02 (FileName Secs Dbg ReadSpec /  BookStillOpen ReadOpenBook
                                                         FileT0 Now TimeStart Result Res Sv Changed Ans tmp
                                                         BookName BookOpen Gone ErrCnt SawDirty SavedOnce Done)

	;; Ritorna: "SAVED" "CLOSED" "TIMEOUT" "CANCEL" "NOTFOUND" "OPENERR"
	;; WatchData$ = ultima lettura del file SALVATO (valida se SavedOnce / "SAVED")
	;
	; questa funzione restituise i valori letti nel file excel dopo le modifiche, da associare con il file "ReadPollingExcel"
	;

	(defun BookStillOpen (BookName / wbs wb found res)
		;; T = aperto | nil = assente | "ERR" = Excel non risponde
		(if (and BookName MyXL$ (= (type MyXL$) 'VLA-OBJECT))
			(progn
				(setq res (vl-catch-all-apply '(lambda ()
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
				(cond (found T)
					((vl-catch-all-error-p res) "ERR")
					(T nil)
				)
			)
			"ERR"
		)
	)
	;
	(defun ReadOpenBook (Spec / Sheet Cols Typs Start res)
		(setq Sheet (nth 0 Spec) Cols  (nth 1 Spec)
			  Typs  (nth 2 Spec) Start (nth 3 Spec)
		)
		(setq res (vl-catch-all-apply '(lambda ()
											(if (member Sheet (GetListSheet))
												(progn 
													(ActiveSheet Sheet)
													(ReadColumns Cols Typs Start)
												)
											)
										)
					)
		)
		(if (vl-catch-all-error-p res) nil res)
	)
	;
	; Main
	;
	(if (null Secs) (setq Secs 600))
	(setq WatchData$ nil)
	(cond
		((not (and FileName (findfile FileName)))
			(if Dbg (princ "\n<File non trovato.>"))
			"NOTFOUND"
		)
		(T
			;; data letta PRIMA di aprire: con il file aperto vale nil
			(setq FileT0 (vl-file-systime FileName))
			(OpenExcel FileName)
			(if (or (null MyBook$) (/= (type MyBook$) 'VLA-OBJECT))
				(progn 
					(CloseExcel) 
					"OPENERR"
				)
				(progn
					(vlax-put-property MyXL$ 'Visible       :vlax-true)
					;(ExcelToFront1)
					;(ExcelToFront2)
					(vlax-put-property MyXL$ 'DisplayAlerts :vlax-true)
					(setq BookName  (strcase (vlax-get-property MyBook$ 'FullName)))
					(setq TimeStart (getvar "DATE"))
					(setq Gone 0 ErrCnt 0 Done nil SawDirty nil SavedOnce nil)
					(princ "\nSalva in Excel (Ctrl+S) e chiudi il file. ESC in AutoCAD per annullare.")
					(while (not Done)
					
						;(setq Res (vl-catch-all-apply '(lambda () (command "_.delay" 500) T)))
						;(setq Res (vl-catch-all-apply '(lambda () (dos_pause 1) T)))
						
						(if (vl-catch-all-error-p Res)
							(setq Result "CANCEL" Done T)
							(progn
								(setq Sv nil)
								(setq BookOpen (BookStillOpen BookName))
								(cond
									((eq BookOpen T) 
										(setq Gone 0 ErrCnt 0)
									)
									((null BookOpen) 
										(setq Gone (1+ Gone) ErrCnt 0)
									)
									(T   
										(setq ErrCnt (1+ ErrCnt))
									)
								)
								; "ERR"
								(if (eq BookOpen T)
									(progn
										(setq Sv (vl-catch-all-apply 'vlax-get-property (list MyBook$ 'Saved)))
										(cond
											((vl-catch-all-error-p Sv) nil)          ; Excel occupato: salto
											((= Sv :vlax-false) (setq SawDirty T))   ; modifiche pendenti: NON leggo
											;; era sporco, ora salvato: unica lettura valida
											((and SawDirty (= Sv :vlax-true))
												(if ReadSpec
													(progn 
														(setq tmp (ReadOpenBook ReadSpec))
														(if tmp (setq WatchData$ tmp))
													)
												)
												(setq SavedOnce T SawDirty nil)
											)
										)
									)
								)

								(if Dbg
									(princ (strcat "\n[dbg] Open=" (vl-princ-to-string BookOpen)
															" Gone=" (itoa Gone) " Err=" (itoa ErrCnt)
															" SawDirty=" (vl-princ-to-string SawDirty)
															" SavedOnce=" (vl-princ-to-string SavedOnce)))
								)

								(cond
									;; chiuso (2 giri) o Excel sparito (6 giri): ora la data è leggibile
									((or (>= Gone 2) (>= ErrCnt 6))
										(setq Now     (vl-file-systime FileName))
										(setq Changed (and FileT0 Now (not (equal FileT0 Now))))
										 ;; modifiche viste dopo l'ultima lettura e file ormai chiuso:
										 ;; l'ultimo salvataggio non è stato letto, WatchData$ è obsoleto
										 (if SawDirty (setq WatchData$ nil))
										 (setq Result (if (or Changed SavedOnce) "SAVED" "CLOSED") Done T)
									)
									;; timeout
									((> (* 86400.0 (- (getvar "DATE") TimeStart)) Secs)
										(setq Result "TIMEOUT" Done T)
									)
								)
							)
						)
					)
					(if Dbg (princ (strcat "\n[dbg] uscito dal ciclo: " (vl-princ-to-string Result))))
					;; uscita con modifiche pendenti: chiedo
					(if (and 	(member Result '("TIMEOUT" "CANCEL"))
								(eq (BookStillOpen BookName) T)
								(setq Sv (vl-catch-all-apply 'vlax-get-property (list MyBook$ 'Saved)))
								(not (vl-catch-all-error-p Sv))
								(= Sv :vlax-false)
						)
						(progn
							(initget "Si No")
							(setq Ans (getkword "\nCi sono modifiche non salvate. Salvare? [Si/No] <No>: "))
							(if (= Ans "Si")
								(progn
									(vl-catch-all-apply 'vlax-invoke-method (list MyBook$ "Save"))
									(setq Result "SAVED")
									;; rilettura: il dato precedente è vecchio
									(if ReadSpec
										(progn 
											(setq tmp (ReadOpenBook ReadSpec))
											(if tmp (setq WatchData$ tmp))
										)
									)
								)
							)
						)
					)
					(vl-catch-all-apply 'vlax-put-property (list MyXL$ 'DisplayAlerts :vlax-false))
					(CloseExcel)
					(if Dbg (princ (strcat "\n[dbg] ritorno: " (vl-princ-to-string Result))))
					Result
				)
			)
		)
	)
)
;
;
;(READPOLLINGEXCEL (list "C:\\Users\\adl20\\AppData\\Local\\Temp\\$VL~~00e.xlsx" 
;						"InfoShape" 
;						'("A" "B" "C" "D" "E" "F" "G" "H" "I") 
;						'("STR" "STR" "STR" "STR" "INT" "REAL" "REAL" "REAL" "STR") 2))
(defun ReadPollingExcel (LstPutRead Dbg / Rc)

	;(princ "ciao ")
	;(princ (car LstPutRead)) (princ "\n")
	;(princ (cdr LstPutRead)) (princ "\n")
	(setq WatchData$ nil)
	
	(setq Rc (PollingExcelFile02 (car LstPutRead) 600 Dbg (cdr LstPutRead)))
	(cond
		((= Rc "SAVED")
			(if WatchData$
				(setq Tab WatchData$) 													; già letto a file aperto
			    (setq Tab (ReadTabExcel (car LstPutRead)   (cadr LstPutRead) 			; salva+chiudi rapido: riapri
										(caddr LstPutRead) (cadddr LstPutRead)
											
						)
				)
			)
		)
		((= Rc "CLOSED") (princ "\nChiuso senza salvare."))
		((= Rc "TIMEOUT") (princ "\nTempo scaduto."))
		((= Rc "CANCEL")  (princ "\nAnnullato."))
	)
	Tab
)
;
; =================  TEST ===============
;
(defun TestShow (/ Tab)

	(if (setq Tab (ReadTabExcel "C:\\Users\\adl20\\Desktop\\EasyCutNesting Beta\\Test\\MergeInfo.xlsx" 
								"Foglio1" 
								'("A" "B" "C" "D" "E" "F") 
								'("STR" "STR" "STR" "INT" "REAL" "STR")))
		(ShowTable Tab '("Order" "Phase" "Name" "Qty" "Tk" "Mat"))
	)
)
;
;
(defun TestDrawTable (/ Tab)
	(if (setq Tab (ReadTabExcel "C:\\Users\\adl20\\Desktop\\EasyCutNesting Beta\\Test\\MergeInfo.xlsx" 
						        "Foglio1" 
								'("A" "B" "C" "D" "E" "F") 
								'("STR" "STR" "STR" "INT" "REAL" "STR"))
		)
		(DrawTable Tab '("Order" "Phase" "Name" "Qty" "Tk" "Mat") "Ordini importati" 2.5)
	)
)
;
;
(defun TestExport (/ Tab ok)
	
	(setq Tab '(("Commessa" "Fase" "Nome" "Quantita" "Lunghezza" "Larghezza" "Spessore" "Materiale")
				("ORD01"     "F1"  "P001"     5        1250.5       25.4         1.0       "S355")
				("ORD01"     "F1"  "100"      4        125.5       125.4         2.0       "S255")
				("ORD01"     "F1"  "P002"     3        150.5       325.0         1.2       "AISI316")
				("ORD01"     "F1"  "125"      2        500.0       456           3.5       "FE510")
			)
	)
	(if (NewExcel)
		(progn
			(vl-catch-all-apply
					'(lambda ()
							(RenameSheet "Test")
							(SetTable "A1" Tab)
							(AlignTable "A1" Tab -4108 -4108)
							(SetBold "A1:H1")
							(AutoFitColumns "A:H")
							(ActiveSheet "Test")
							(setq ok (SaveExcelAs (strcat (getvar "MYDOCUMENTSPREFIX") "\\TestExport.csv")))
					)
			)
			(CloseExcel)
			(if ok (princ "\nFile creato.") (princ "\nFile non creato."))
		)
	)
	(princ)
)
;
;
(defun TestReadFile (/ ExcelFile res)
  (setq ExcelFile "C:\\Users\\adl20\\Desktop\\EasyCutNesting Beta\\Test\\MergeInfo.xlsx")
  (if (findfile ExcelFile)
    (progn
      (OpenExcel ExcelFile)
      (if MyBook$
        (progn
          (setq res
            (vl-catch-all-apply
              '(lambda ()
					(if (member "Foglio1" (GetListSheet))
					(progn
                     (ActiveSheet "Foglio1")
					 (setq Tabella (ReadColumns '("A" "B" "C") '("STR" "STR" "STR") 1))
                    )
                    (princ "\nFoglio1 non trovato.")
                 )
               )
            )
          )
          (if (vl-catch-all-error-p res)
            (princ (strcat "\nErrore: " (vl-catch-all-error-message res)))
          )
          (CloseExcel)
        )
      )
    )
    (princ "\nFile non trovato.")
  )
  (princ)
)
;
;
(defun TestPollingExcel ()
	(setq LstPutRead (list "C:\\Users\\adl20\\Desktop\\EasyCutNesting Beta\\Test\\TestImport.xlsx"
						   "Foglio1" '("A" "B" "C" "D" "E" "F")
						   '("STR" "STR" "STR" "INT" "REAL" "STR") 
							1
					 )
	)
	(ReadPollingExcel LstPutRead T)
	
)
;
(defun C:TestDosPause (/ v t0 res dt)
  (if (null dos_pause)
    (princ "\nDOSLib non caricata: dos_pause non disponibile.")
    (foreach v '(0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1 1.5 2)
      (setq t0  (getvar "MILLISECS"))
      (setq res (vl-catch-all-apply 'dos_pause (list v)))
      (setq dt  (- (getvar "MILLISECS") t0))
      (princ (strcat "\ndos_pause " (vl-princ-to-string v)
                     " -> " (itoa dt) " ms"
                     (if (vl-catch-all-error-p res)
                       (strcat "  ERRORE: " (vl-catch-all-error-message res))
                       "")))
    )
  )
  (princ)
)
;