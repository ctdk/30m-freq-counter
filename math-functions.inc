;; stick some math functions in here

; TODO: make this a library?

; List variables that need to either be defined in the main program or made
; available to it via export

; until this happens to be made into a library, add these vars to the main prog
; res1
; res2
; res3
; res4
; a_low
; a_high
; b_low
; b_high

math_vars udata
BitCtr

; maybe:
; temp vars - need to find a bank that can be devoted to this kind of thing
; math_temp udata_ovr

math_func code

; A 16x16 bit multiplication function. The values to multiply go into
; a_(low|high) and b_(low|high). The result is in a 32 bit number stored in
; res1-res4.
;
; NOTE: low and high may need to be swapped in here, test to see
;
; Adapted from a function described at
; http://www.piclist.com/techref/microchip/math/mul/16x16umalin.htm by
; malin@onspec.co.uk

mult16x16
    clrf    res4
    clrf    res3
    clrf    res2
    movlw    0x80
    movwf    res1      

nextbit
    rrf      a_high,f
    rrf      a_low,f

    btfss    STATUS, C
    goto    nobit_l
    movf    b_low,w
    addwf    res2,f

    movf    b_high, w
    btfsc    STATUS, C
    incfsz    b_high, w    
    addwf    res3, f    
    btfsc    STATUS, C
    incf    res4, f
    bcf      STATUS, C
    
nobit_l    
    btfss    a_low, 7
    goto    nobit_h
    movf    b_low,w
    addwf    res3,f
    movf    b_high, w
    btfsc    STATUS, C
    incfsz    b_high, w
    addwf    res4, f    

nobit_h
    rrf      res4,f
    rrf      res3,f
    rrf      res2,f
    rrf      res1,f

    btfss   STATUS, C
    goto    nextbit

    return

; this is only kind of math related, but it seems like as good of a place as
; any.

; Adapted from "Steve Teal's 24-bit 8-digit binary-to-decimal algorithm", found
; on https://www.microchip.com/forums/FindPost/322720.
;
; Vars to define in the calling prog (or export):
; Digit0-7 (should be aliases to a block that's there for convenient FSR/INDF
;           access)
; Bin0-3 (Bin3-0?): left justified 25 bit number in 4 bytes
;                 : this number needs to be formatted like this
;   --- xxxxxxxx xxxxxxxx xxxxxxxx x0000000
;
; Unlike the original, this is (somewhat weirdly) a 25 bit binary to BCD
; conversion function (thus needing 4 bytes rather than 3). This could be
; adapted

Bin2Dec
     clrf    Digit0
     clrf    Digit1
     clrf    Digit2
     clrf    Digit3
     clrf    Digit4
     clrf    Digit5
     clrf    Digit6                      
     clrf    Digit7                      
     movlw   25
     movwf   BitCtr
     movlw   -10
BitLp
     rlf     Bin0,F
     rlf     Bin1,F
     rlf     Bin2,F
     rlf     Bin3, f
     rlf     Digit0,F
     addwf   Digit0,F
     rlf     Digit1,F
     btfss   Digit1,0
     subwf   Digit0,F
     addwf   Digit1,F
     rlf     Digit2,F
     btfss   Digit2,0
     subwf   Digit1,F
     addwf   Digit2,F
     rlf     Digit3,F
     btfss   Digit3,0
     subwf   Digit2,F
     addwf   Digit3,F
     rlf     Digit4,F
     btfss   Digit4,0
     subwf   Digit3,F
     addwf   Digit4,F
     rlf     Digit5,F
     btfss   Digit5,0
     subwf   Digit4,F
     addwf   Digit5,F
     rlf     Digit6,F
     btfss   Digit6,0
     subwf   Digit5,F
     addwf   Digit6,F
     rlf     Digit7,F
     btfss   Digit7,0
     subwf   Digit6,F
     addwf   Digit7,F
     skpc
     subwf   Digit7,F
     decfsz  BitCtr,F
     goto    BitLp
     return

;;;;; end math code
