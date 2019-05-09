; Moved this into its own inc file so it can be placed at the end of the
; program next to the hex digit one rather than hanging out in the middle
; somewhere.

; lcd row offsets
lcd_row_offset
    banksel tbltmp
    addlw LOW(__row_tbl)
    movwf tbltmp
    movlw HIGH(__row_tbl)
    btfsc 	STATUS,C
    addlw 1
    movwf PCLATH
    movf tbltmp, w
    movwf PCL
__row_tbl
    dt 0x00, 0x40, 0x14, 0x54
