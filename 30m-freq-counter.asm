 processor p16f15345
#include "p16f15345.inc"

; Note: change things as needed depending on the fc reqs vs. the light bot.
; CONFIG1
; __config 0xDFFA
 __CONFIG _CONFIG1, _FEXTOSC_HS & _RSTOSC_EXT1X & _CLKOUTEN_OFF & _CSWEN_ON & _FCMEN_OFF
; CONFIG2
; __config 0x3FFF
 __CONFIG _CONFIG2, _MCLRE_ON & _PWRTE_OFF & _LPBOREN_OFF & _BOREN_OFF & _BORV_LO & _ZCD_OFF & _PPS1WAY_ON & _STVREN_OFF
; CONFIG3
; __config 0x3F9F
 __CONFIG _CONFIG3, _WDTCPS_WDTCPS_31 & _WDTE_OFF & _WDTCWS_WDTCWS_7 & _WDTCCS_SC
; CONFIG4
; __config 0x1FFF
 __CONFIG _CONFIG4, _BBSIZE_BB512 & _BBEN_OFF & _SAFEN_OFF & _WRTAPP_OFF & _WRTB_OFF & _WRTC_OFF & _WRTSAF_OFF & _LVP_OFF
; CONFIG5
; __config 0x3FFF
 __CONFIG _CONFIG5, _CP_OFF
 radix dec

I2C_SSP_PORT    EQU     PORTC
I2C_SSP_TRIS    EQU     TRISC
I2C_SSP_ANSEL   EQU     ANSELC 
I2C_SSP_SDA     EQU     4
I2C_SSP_SCL     EQU     3

; these can vary surprisingly much between processors. Huh.
I2C_PIR         EQU     PIR3
I2C_SSPIF       EQU     SSP1IF
I2C_SSPADD      EQU     SSP1ADD
I2C_SSPSTAT     EQU     SSP1STAT
I2C_SSPCON      EQU     SSP1CON1
I2C_SSPCON2     EQU     SSP1CON2
I2C_SSPBUF      EQU     SSP1BUF
SDA_PPS         EQU     RC4PPS
SDA_PPS_VAL     EQU     0x16
SCL_PPS         EQU     RC3PPS
SCL_PPS_VAL     EQU     0x15
I2C_CLKPPS      EQU     SSP1CLKPPS
I2C_CLKPPS_VAL  EQU     b'00010011'
I2C_DATPPS      EQU     SSP1DATPPS
I2C_DATPPS_VAL  EQU     b'00010100'

CLOCK 		EQU 	20000000

; Input voltage multiplier for convenient fixed-point multiplication.
; It's derived from (25v / 1024) * 10^6 = 
; 25 / 1024 = 0.0244140625
; 0.0244140625 * 10^6 = 24414.0625
; For our purposes, 24414 is more than good enough.
; Thus, multiplying the sensor readings by 24414 gives the input voltage to
; six decimal places to the left. The decimal point is, of course, not actually
; there, so when the number if formatted and rounded for display it will need
; to be added.
;
; Hypothetical example: sensor reading of 480
; 480 * 24414 = 11718720
; decimal point moves 6 places left: 11.718720
; And voila. That number would of course need to be truncated or rounded off
; for a display value along the lines of 11.7, 11.71, or 11.72.
; 
; The max possible value is 24975522 (very almost 25 volts), so the result needs
; to be stored in a 32 bit (4 bytes) number.

IV_STATIC_POINT_MULT    EQU     24414

; later the FWD and REF multipliers will need to be sussed out.

; define what pins do what (for non-i2c - i2c is defined above)

; ADC voltage reference. Define whether to use the VREF pin or Vdd. Using VREF
; conflicts with ICSP, so there needs to be a jumper to disconnect the
; connection to Vcc. During testing, use Vdd as the reference for convenience,
; but the real VREF is apparently better normally
#define USE_VREF 0 ; 0: use Vdd. 1: use VREF (A4?)

;;;;; the pins
; 17 involt - ra2
; 12 fwd - rb5
; 10 ref - rb7
; ----
; 14/15/16 enc -- rc2/rc1/rc0
; ----
; 5 ctr -- rc5 - on to enable counter, off to block incoming
; 8 ctr -- rc6 - pulse to inc counter to determine what's in the prescaler
; 9 ctr -- rc7 - freq counter input
;;;;;;;;

; input voltage, REF & FWD
INVOLT_PIN      EQU     RA2
FWD_PIN         EQU     RB5
REF_PIN         EQU     RB7
SP_TRIS       EQU     TRISB
SP_PORT       EQU     PORTB
SP_ANSEL      EQU     ANSELB
IV_TRIS       EQU     TRISA
IV_PORT       EQU     PORTA
IV_ANSEL      EQU     ANSELA

INVOLT_ADCON    EQU     b'00001001'
FWD_ADCON       EQU     b'00110101'
REF_ADCON       EQU     b'00111101'

; Counter pins, PPS settings if any
; COUNTER_BLOCK and COUNTER_PULSE must both be on to start counting the external
; frequency readings.
; These pins may shift around a little depending on which is actually wired to
; the appropriate pin on the QuadSt
; NOTE; These pins may have been in the wrong place. Double check later. 
COUNTER_IN      EQU     RC7    ; input from QuadST
COUNTER_BLOCK   EQU     RC5    ; off to block receiving measuring external input
COUNTER_PULSE   EQU     RC6    ; pulse off and on to advance counter until
                               ; prescaler advances.
COUNTER_TRIS    EQU     TRISC  ; hopefully the above are on the same port
COUNTER_PORT    EQU     PORTC  ; As above.
COUNTER_LAT 	EQU 	LATC   ; Fun with using LATx instead of PORTx for bit
                               ; twiddling
COUNTER_ANSEL   EQU     ANSELC ; this is here to disable analog input on those
                               ; pins.

; Consts for the timer for frequency counting.
COUNTER_TMR             EQU     TMR0
COUNTER_TMR_CON0        EQU     T0CON0
COUNTER_TMR_CON0_VAL    EQU     b'00010000'
COUNTER_TMR_EN          EQU     T0EN
COUNTER_TMR_CON1        EQU     T0CON1
; verify that the counter timer should in fact use async
; Switching from 1:512 (1001) to 1:64 (0110) for <3:0> below.
COUNTER_TMR_CON1_VAL    EQU     b'00010110' ; TxCKIPPS true, async, 1:64 ps
COUNTER_TMR_IPPS        EQU     T0CKIPPS
COUNTER_TMR_IPPS_VAL    EQU     0x17
COUNTER_TMR_PIR         EQU     PIR0
COUNTER_TMR_PIE         EQU     PIE0
COUNTER_TMR_IF          EQU     TMR0IF
COUNTER_TMR_IE          EQU     TMR0IE
COUNTER_TMR_LOW         EQU     TMR0L
COUNTER_TMR_HIGH        EQU     TMR0H
COUNTER_INLVL 		EQU 	INLVLC
COUNTER_INLVL_PIN 	EQU 	INLVLC7

COUNTER_POW             EQU     0x02 ; hopefully we can get *at least* 1/4th
                                     ; second gate times for freq counting.
                                     ; This number is the 'x' for 2^x. So, 2
                                     ; gives 1/4th second gate, 1 gives 1/2,
                                     ; 4 gives 1/8th. This setting doesn't do
                                     ; anything for setting up the gate time,
                                     ; just for multiplying the counter value
                                     ; to give the frequency in MHz.

; clear prescaler const - start here, then sub 1 and pulse (or vice versa), and
; wait for the timer to increment. Subtract the number we're left with from this
; number and add it to the count obtained from the timer.
CLEAR_PRESCALE  EQU     0x3F

; maybe: Binary encoder pins
; ENC1          EQU     RC0
; ENC2          EQU     RC1
; ENC3          EQU     RC2

; consts for the timer that triggers the interrupt to take a freq measurement,
; along with whatever schedule there is for input voltage, fwd, & ref.
SCHED_TMR               EQU     TMR1
SCHED_TMR_PIR           EQU     PIR4
SCHED_TMR_PIE           EQU     PIE4
SCHED_TMR_IF            EQU     TMR1IF
SCHED_TMR_IE            EQU     TMR1IE
SCHED_TMR_CON           EQU     T1CON
SCHED_TMR_CON_VAL       EQU     b'00110010' ; 1:8 prescale, 16 bit mode
SCHED_TMR_ON            EQU     TMR1ON
; this may eventually someday getting a more general name
SCHED_TMR_CLK           EQU     T1CLK
SCHED_TMR_CLK_VAL       EQU     b'00000001' ; Fosc/4 clock source, so 5MHz
SCHED_TMR_LOW           EQU     TMR1L
SCHED_TMR_HIGH          EQU     TMR1H

; Start the gate at 1/4 second. If we end up feeling ambitious, set it at 1/2.
; For 1/4 second, 1,250,000 / (65536 * 8) = 2.384185791..etc.
; 2 2^16 * 8 loops is 1048576 (of course)
; The remainder of dividing 1.25 million by that number is 201,424.
; (65536 * 8 - 201424) / 8 = 40358. (Need to take the prescaler into account,
; after all.) For 1/4 gate, load that into TMRxL/TMRxH.

; the number of loops to run to get our desired gate time
SCHED_TMR_LOOPS         EQU     2 ; 2 full, + one partial that runs first. The
                                  ; counter begins decrementing *after* the
                                  ; partial first loop, so run the full loop
                                  ; this many times.

; The value to pre-load into the first timer cycle so we get a even 1/4, 1/2,
; or however much of a second
SCHED_TMR_INITIAL_VAL    EQU     0x9DA6

; If this needs a frequency offset added (and it will eventually), define it
; here. At least in the radio this counter's designed for right now we don't
; need to worry about dynamic offsets.
; 
; It's virtually certain to be the case, but just in case: this number needs to
; be a 3 byte value.
FREQ_OFFSET           EQU     4000000

; Power of hysteresis average. Working assumption right now is that it's
; averaging 4 values, so right shift twice.
FREQ_HYST_POW           EQU     2

; This sets how many periods the init_msg function should display after 
; "Initializing"
INIT_MSG_PERIODS        EQU     4
INIT_MSG_STRLEN         EQU     12
INIT_TIMEOUT            EQU     (4 * 4)     ; timeout after 4 seconds

; As the names imply, these are values for comparing numbers
COMP_MORE       EQU     b'00000001'
COMP_MORE_BIT   EQU     0
COMP_EQUAL      EQU     b'00000000'
COMP_LESS       EQU     b'10000000'
COMP_LESS_BIT   EQU     7

; if byte 0 in w is set, the 4 bytes in question were all zeros
CHK_ZERO        EQU     0

;;;;;;;;;;
;; macros to make life easier

; set up FSR0 low/high to 'mem_location'. Can this take an easy param to also
; cover FSR1?
prep_fsr0 macro mem_location
    bankisel mem_location
    movlw low(mem_location)
    movwf FSR0L
    movlw high(mem_location)
    movwf FSR0H

    endm

prep_fsr1 macro mem_location
    bankisel mem_location
    movlw low(mem_location)
    movwf FSR1L
    movlw high(mem_location)
    movwf FSR1H

    endm

write_literal_lcd macro lit_char
    banksel send_byte
    movlw lit_char
    movwf send_byte
    call lcd_write

    endm

; write the char in W to the lcd. Any changes need for display are the caller's
; responsibility
write_w_lcd macro
    banksel send_byte
    movwf send_byte
    call lcd_write

    endm

;; end macros
;;;;;;;;;;;

    udata
adc_data res 8      ; (low, high) * 4 - hold analog readings to avg
involt_val res 2    ; (low, high)
involt_conv res 4   ; (bytes 0, 1, 2, 3)
fwd_val res 2       ; (low, high)
ref_val res 2       ; (low, high)

counter_snap_low res 1
counter_snap_high res 1
clear_prescale res 1
 
; scheduling timer vars
sched_timer_cnt res 1
moo res 1
;    udata_ovr
clear_prescale_tmp res 1
iv_tmp res 1 ; serves a counter and a temp var for some different iv disp tasks
freq_disp_tmp res 1 ; general purpose var for displaying the frequency
irq_tmp res 1 ; holder for testing a bit returned from the sched interrupt
avg_low_tmp res 1 ; hold adding up adc readings
avg_high_tmp res 1
tbltmp res 1

math_op_vars udata
; vars for 16x16 multiplication
a_low res 1
a_high res 1
b_low res 1
b_high res 1
res1 res 1
res2 res 1
res3 res 1
res4 res 1

; vars for binary to BCD conversion
Digit0 res 1
Digit1 res 1
Digit2 res 1
Digit3 res 1
Digit4 res 1
Digit5 res 1
Digit6 res 1
Digit7 res 1
Bin0 res 1
Bin1 res 1
Bin2 res 1
Bin3 res 1

lcd_vars udata
send_byte res 1
row_pos res 1
col_pos res 1
i2c_err res 1

RES_VECT  CODE    0x0000            ; processor reset vector
    GOTO    START                   ; go to beginning of program

; handle ye olde interruptes
int_vect    code    0x0004
    nop     ; should not be able to get in here at this time, but as ever those
            ; could be famous last words. At least this won't do anything.
    retfie

MAIN_PROG CODE                      ; let linker place main program
    
START
    clrw
    clrwdt
    banksel i2c_err
    clrf i2c_err

    ; clear out the hysteresis variable memory
    banksel hyst_cnt
    clrf hyst_cnt
    clrf hyst_tmp
    call clean_freq_hyst

    call i2c_ssp_init_port

    ;;;;;
    ;; Setup pins in starting configuration
    ;;;;;

    ; set up ADC
    banksel ADCON0
    bsf ADCON0, ADON
    ; right justified ADRESL/ADRESH, Fosc/64 TAD aquisition (110), Vref -> Vdd
    ; Potentially this could be part of the problem that cropped up between
    ; b84c31f676e9a7 and a734ce47b, although it doesn't seem to be very likely.
    ; In any case, this is what was there before, although fixing the Tad
    ; acquisition time is still important I'm pretty durn sure.
    ; bsf ADCON1, ADFM
    movlw b'11100000'
    movwf ADCON1

    ; configure IV, SP pins
    banksel SP_TRIS
    bsf SP_TRIS, FWD_PIN
    bsf SP_TRIS, REF_PIN

    banksel SP_ANSEL
    bsf SP_ANSEL, FWD_PIN
    bsf SP_ANSEL, REF_PIN

    banksel IV_TRIS
    bsf IV_TRIS, INVOLT_PIN

    banksel IV_ANSEL
    bsf IV_ANSEL, INVOLT_PIN

    ; configure counter pins
    banksel COUNTER_TRIS
    bcf COUNTER_TRIS, COUNTER_PULSE
    bcf COUNTER_TRIS, COUNTER_BLOCK
    bsf COUNTER_TRIS, COUNTER_IN

    ; set counter pins all low - or maybe not.
    banksel COUNTER_LAT
    bsf COUNTER_LAT, COUNTER_PULSE     ; This may also be better set at start
    bcf COUNTER_LAT, COUNTER_BLOCK
    bsf COUNTER_LAT, COUNTER_IN        ; this may need to be set?

    ; disable analog for the counter pins
    banksel COUNTER_ANSEL
    bcf COUNTER_ANSEL, COUNTER_PULSE
    bcf COUNTER_ANSEL, COUNTER_BLOCK
    bcf COUNTER_ANSEL, COUNTER_IN

    ; anything else yet?

    ; end starting pin configuration
    ;;;;;;;;;;;;;;

    ; get the lcd all set up
    call lcd_init

    ; print starting message if there's a noticable delay in getting going?

    ;;;;;;;;;;;;;;;;;;;
    ;; configure timers and interrupts
    ; get the timers ready to start
    call init_freq_counter
;;;;;;;;;;;;;;;;
;; end init area
main_loop
    call start_freq_counter
    ; calling delay_4th_sec will take 2 instructions
    ; So, between returning from start_freq_counter (+2), calling delay_4th_sec
    ; (+2), and calling freq_measure (+2 to call, +2 to block the counter),
    ; there are 8 more cycles to account for in delay_4th_sec
    call delay_4th_sec
    call freq_measure

    bra main_loop ; sit here forever, only acting when an interrupt rouses us.

; take input voltage, fwd, and ref measurements
ivsp_measurements
    ;;;;;;;;;;;;;;;;;;;;;;;
    ;; begin large changed area
    ;;
    ;; Anothe area that changed pretty drastically in the same range as above.
    ;; Again, this shouldn't be the source of the problem, and the measurements
    ;; looked correct in the debugger after they were averaged.
    ;;
    ;; WAS:
    ;; prep_fsr0 involt_val ; use the fsr0 setup macro at least, even though it
    ;;                      ; wasn't before
    ;; movlw INVOLT_ADCON
    ;; call take_measurement
    ; ATM only input voltage is ready.
    prep_fsr0 adc_data

    ; take 4 readings & avg
    banksel iv_tmp
    movlw 4
    movwf iv_tmp

iv_measure_loop
    movlw INVOLT_ADCON
    call take_measurement
    banksel iv_tmp
    decfsz iv_tmp, f
    goto iv_measure_loop

    ; NOTE: this should be nicely generalizable.

    ; avg those readings, put in involt_val
    prep_fsr0 adc_data

    ; first reading
    bcf STATUS, C
    banksel avg_low_tmp
    moviw FSR0++
    movwf avg_low_tmp
    moviw FSR0++
    movwf avg_high_tmp

    ; and the rest
    banksel iv_tmp
    movlw 3
    movwf iv_tmp

avg_loop
    moviw FSR0++
    banksel avg_low_tmp
    addwf avg_low_tmp, f
    moviw FSR0++
    addwfc avg_high_tmp, f
    banksel iv_tmp
    decfsz iv_tmp, f
    goto avg_loop

    ; and divide by 4
    banksel avg_low_tmp
    ; don't think we need to clear C here
    lsrf avg_high_tmp, f
    rrf avg_low_tmp, f
    lsrf avg_high_tmp, f
    rrf avg_low_tmp, f

    ; and put the avg in involt_val
    prep_fsr0 involt_val
    movf avg_low_tmp, w
    movwi FSR0++
    movf avg_high_tmp, w
    movwi FSR0++

    ;; end large changed area
    ;;;;;;;;;;;;;;;;;;;;;;;;;

    ; input voltage is involt_val / VREF (should be 5v), x 25v (since the
    ; circuit could theoretically handle up to 25v input (but shouldn't ever
    ; come anywhere remotely near that (famous last words))).

    return

take_measurement
    banksel ADCON0
    movwf ADCON0

    ; generous acquisition delay
    movlw 1
    call delay_ms

    ; Activate the conversion
    banksel ADCON0
    bsf ADCON0, GOnDONE
    btfsc ADCON0, GOnDONE
    bra $-1

    ; removed bcf ADCON0, ADON here

    ; FSR0 needs to be pointing to the right area in RAM.
    clrf INDF0
    incf FSR0, f
    clrf INDF0
    decf FSR0, f

    banksel ADRESL ; hmm
    movf ADRESL, w
    movwi FSR0++
    movf ADRESH, w
    andlw 0x03
    movwi FSR0++

    return

; display input voltage, pow, and swr (the latter two being calculated from
; fwd and ref)

display_ivsp_data
    ; only IV is ready currently, and even that is just raw hex from the sensor
    ; currently.

    ; put these on the bottom row
    ; calculating the row offset might be a problem too
    banksel row_pos
    movlw 1
    movwf row_pos
    movlw 0
    movwf col_pos
    call lcd_set_cursor

    ; set up ye olde pointer
    prep_fsr0 involt_val

    ; try out the conversion from the ADC reading to voltage.
    ; prepare to multiply
    banksel b_low
    movlw low(IV_STATIC_POINT_MULT)
    movwf b_low
    movlw high(IV_STATIC_POINT_MULT)
    movwf b_high

    moviw 0[FSR0]
    movwf a_low
    moviw 1[FSR0]
    movwf a_high

    call mult16x16

    write_literal_lcd 'I'
    write_literal_lcd 'V'
    write_literal_lcd ':'

    ; I *think* res4 is the MSB. I may be wrong - test either in a simulator
    ; or on the physical board.

    prep_fsr0 res1

    ; I'm also curious about the bin2bcd result. Let's try it out!
    banksel iv_tmp
    ; move all 4 bytes

    bcf STATUS, C

    ; byte 4
    moviw 3[FSR0]
    movwf iv_tmp
    rrf iv_tmp, w
    ; this doesn't get saved to a byte, because Bin4 will hold the shifted
    ; contents of 2[FSR]

    ; byte 3
    moviw 2[FSR0]
    movwf iv_tmp
    rrf iv_tmp, w
    banksel Bin3
    movwf Bin3

    ; byte 2
    banksel iv_tmp
    moviw 1[FSR0]
    movwf iv_tmp
    rrf iv_tmp, w
    banksel Bin2
    movwf Bin2

    ; byte 1
    banksel iv_tmp
    moviw 0[FSR0]
    movwf iv_tmp
    rrf iv_tmp, w
    banksel Bin1
    movwf Bin1

    ; move that last bit into Bin1
    banksel iv_tmp
    clrf iv_tmp
    rrf iv_tmp, w
    banksel Bin0
    movwf Bin0

    call Bin2Dec

    ; print the bcd numbers!

    prep_fsr0 Digit7

    moviw FSR0-- 	; 1st digit
    addlw 48
    write_w_lcd

    moviw FSR0--        ; 2nd digit
    addlw 48
    write_w_lcd

    write_literal_lcd '.'

    moviw FSR0-- 	; 3st digit
    addlw 48
    write_w_lcd

    moviw FSR0--        ; 4nd digit - just truncate. Maybe someday round?
    addlw 48
    write_w_lcd

    return

freq_vars udata
frequency res 4     ; (low, mid1, mid2, high) - frequency after all calculations
freq_raw res 4      ; (low, mid1, mid2, high) - raw measurement from counter

; TODO: (dur) The hysteresis functions eventually ought to be more general, so
; things like voltage, FWD/REV, etc. can get some sweet hysteresis action.

freq_hyst res 4     ; This is really 16 bytes: 4 bytes x 4, measuring the last
freq_hyst2 res 4    ; 4 freq readings, and everywhere in the code that uses this
freq_hyst3 res 4    ; does pointer arithmetic from freq_hyst. It's *much* easier
freq_hyst4 res 4    ; to have watches on the intermediate values this way,
                    ; however.

hyst_cnt res 1      ; counter for the hysteresis average
hyst_tmp res 1      ; temp val to hold intermediate values for hysteresis
                    ; calculations

zero_tmp res 1      ; todo: this is just one area where reusing temp vars via
                    ; the magic of udata_ovr would be useful.

; Let's try an experiment here: This time, we will only use a 1:64 prescaler,
; taking frequency measurements every 1/8th of a second. In addition to that,
; however, :
		    
freq_funcs code

mhz_str db 0, " ", 0, "M", 0, "H", 0, "z" ; mostly curious

;;;;;;;;;;;;;;;;;;;
;; frequency counting functions

; the timer that schedules taking readings from the freq counter, input voltage,
; fwd, and ref.

init_freq_counter
    banksel COUNTER_TMR_PIR
    bcf COUNTER_TMR_PIR, COUNTER_TMR_IF
    bcf COUNTER_TMR_PIE, COUNTER_TMR_IE

    ; Erm, somehow filling in TxCON0 got totally left out. Huh.
    banksel COUNTER_TMR_CON0
    movlw COUNTER_TMR_CON0_VAL
    movwf COUNTER_TMR_CON0

    banksel COUNTER_TMR_CON1
    movlw COUNTER_TMR_CON1_VAL
    movwf COUNTER_TMR_CON1

    banksel COUNTER_TMR_IPPS
    movlw COUNTER_TMR_IPPS_VAL
    movwf COUNTER_TMR_IPPS

    ; set input pin to ST level
    banksel COUNTER_INLVL
    bsf COUNTER_INLVL, COUNTER_INLVL_PIN

    banksel COUNTER_TMR_CON0
    bsf COUNTER_TMR_CON0, COUNTER_TMR_EN

    return

; maybe needn't be a function as such
start_freq_counter
    ; open up the counter
    banksel COUNTER_LAT
    bsf COUNTER_LAT, COUNTER_PULSE
    bsf COUNTER_LAT, COUNTER_BLOCK
    ; don't turn the timer off

    ; try clearing the timer *after* flipping the 74hc132 gate pins on - the
    ; other way may add at least one extra pulse.
    banksel COUNTER_TMR_LOW
    clrf COUNTER_TMR_HIGH
    clrf COUNTER_TMR_LOW

    return                  ; timing note: +2 cycles after the timer starts 

freq_measure                ; timing note: +2 instructions calling this
    ; pause the counter
    banksel COUNTER_LAT
    bcf COUNTER_LAT, COUNTER_BLOCK  ; timing note: +2 cycles to block counting

    ; take a snapshot of the timer value
    banksel COUNTER_TMR_LOW
    movf COUNTER_TMR_LOW, w
    banksel counter_snap_low
    movwf counter_snap_low
    banksel COUNTER_TMR_HIGH
    movf COUNTER_TMR_HIGH, w
    banksel counter_snap_high
    movwf counter_snap_high

    banksel clear_prescale
    movlw CLEAR_PRESCALE
    movwf clear_prescale

; This needs to be rearranged looks like? Errors here compound.
pulse_counter
    ; check for the counter incrementing first. If it did it's done, so jump to
    ; add_prescale_to_cnt
    banksel counter_snap_low
    movf counter_snap_low, w
    banksel COUNTER_TMR_LOW
    xorwf COUNTER_TMR_LOW, w ; is this too clever, and subwf would be better?
    btfss STATUS, Z
    bra add_prescale_to_cnt

    banksel COUNTER_LAT
    ; this may be better the other way
    bcf COUNTER_LAT, COUNTER_PULSE

    ; adding some nops in case (8, exactly)
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop

    bsf COUNTER_LAT, COUNTER_PULSE

    ; count down from CLEAR_PRESCALE
get_prescale_val
    banksel clear_prescale
    decfsz clear_prescale, f
    bra pulse_counter

add_prescale_to_cnt
    ; get the value to add back to the prescaler
    ; to be on the safe side: AND clear_prescale with CLEAR_PRESCALE to make
    ; sure no hinky values sneak in.

    banksel clear_prescale
    movlw CLEAR_PRESCALE
    andwf clear_prescale, f

    ; totally clear out freq_raw, then put COUNTER_TMR_LOW in the 2nd byte, and
    ; COUNTER_TMR_HIGH in the 3rd. This will shift the counter's value over 8
    ; bytes. Follow that up with two round of rrf w/ the borrow, and it will
    ; be moved 6 bits over (for the 1:64 (up to 0x3F) prescaler).
    prep_fsr0 freq_raw
    clrf INDF0      ; byte 0
    incf FSR0, f
    clrf INDF0      ; byte 1
    incf FSR0, f
    clrf INDF0      ; byte 2
    incf FSR0, f
    clrf INDF0      ; byte 3
    incf FSR0, f

    ; set FSR0 to byte 1, move counter info in
    prep_fsr0 freq_raw + 1
    movf counter_snap_low, w    ; byte 1
    movwf INDF0
    incf FSR0, f
    movf counter_snap_high, w   ; byte 2
    movwf INDF0

    ; 2 x >> bitshift giving 6 bits
    ; save FSR0's position for round 2
    bcf STATUS, C ; make durn sure there's no extra carry bit lurking
    rrf INDF0, f ; byte 2
    decf FSR0, f
    rrf INDF0, f ; byte 1
    decf FSR0, f
    rrf INDF0, f ; byte 0
    
    ; Round two. Instead of doing it with saving w, take the hit and use the
    ; macro.
    prep_fsr0 freq_raw + 2
    bcf STATUS, C
    rrf INDF0, f ; byte 2
    decf FSR0, f
    rrf INDF0, f ; byte 1
    decf FSR0, f
    rrf INDF0, f ; byte 0

    ; After all this it should have gone from:
    ; tmrxh    tmrxl
    ; xxxxxxxx xxxxxxxx 00000000
    ;   to
    ;   tmrxh    tmrxl
    ; 00xxxxxx xxxxxxxx xx000000

    banksel clear_prescale
    movf clear_prescale, w 
    iorwf INDF0, f ; already on byte 0

    ; First, check if there's anything in freq_raw. If that ended up being
    ; empty, skip past all of this to freq_processing. Hmm, cleaning out
    ; freq_hyst is also a good idea.
freq_check_raw
    prep_fsr0 freq_raw
    call check_zero_4
    btfss WREG, CHK_ZERO
    goto freq_hysteresis

    ; Crud, it's empty. Do that cleanout & skip down
    call clean_freq_hyst
    goto freq_processing

freq_hysteresis
    prep_fsr0 freq_raw
    prep_fsr1 freq_hyst
    ; For the initial implementation, take the easy way out and move each value
    ; up to the next posistion in the array. Later, this should use a proper
    ; ring buffer, but I want to get this working the simpler way before
    ; attempting to set up a ring buffer while dealing with the peculiarities
    ; of Enhanded Mid-Range PIC16F assembly.

    ; First compare the current freq_raw with the last measured value.
    call compare_4_byte

    ; So, depending on what compare_4_byte returned, we may need to modify
    ; freq_raw.
    ; greater than: sub 1
    ; less than: add 1
    ; equal: erm, leave it alone.
    
    ; test for greater than
    btfsc WREG, COMP_MORE_BIT
    bra hyst_raw_gt

    ; test for less than
    btfsc WREG, COMP_LESS_BIT
    bra hyst_raw_lt

    ; And if we reached this point those measurements were equal, so skip past
    ; the freq_raw modifying code and continue on
    bra hyst_raw_done

hyst_raw_gt
    prep_fsr0 freq_raw
    call hyst_sub_1
    bra hyst_raw_done

hyst_raw_lt
    prep_fsr0 freq_raw
    call hyst_add_1
    ; fall through

hyst_raw_done

    ; Now, move the old values up one (discarding the oldest) and copy freq_raw
    ; to the first position.

    prep_fsr0 freq_hyst + 12    ; the uppermost byte of the 3rd val position
    prep_fsr1 freq_hyst + 16    ; the uppermost byte of the 4th val position

    banksel hyst_cnt ; use hyst_cnt here for convenience
    movlw 12            ; ohhhhh, this was 16. That might explain the overruns
                        ; and other weeeeeirrrd problems before.
    movwf hyst_cnt

hyst_mov
    moviw --FSR0    ; move backwards through these
    movwi --FSR1
    decfsz hyst_cnt, f
    bra hyst_mov

    ; put the current freq_raw in the first values position
    prep_fsr0 freq_raw
    prep_fsr1 freq_hyst
    movlw 4
    movwf hyst_cnt

hyst_new
    moviw FSR0++
    movwi FSR1++
    decfsz hyst_cnt, f
    bra hyst_new

    ; before we go all crazy and average these values out, check if the last
    ; value is all zeros. If so, skip past all the averaging bits. Once it's
    ; all full, get the average (otherwise you'll get some weird values).
    prep_fsr0 freq_hyst + 12
    call check_zero_4
    btfsc WREG, CHK_ZERO    ; Byte is clear, it's not zero.
    goto freq_processing    ; But if it was, leave this all behind.

    ; Add them all up.
    prep_fsr0 freq_raw
    prep_fsr1 freq_hyst + 4

    banksel hyst_cnt ; always good to be safe
    movlw 3          ; perfidi! Of course we shouldn't add 4 groups of 4 bytes
    movwf hyst_cnt   ; to freq_raw. Ooops.

hyst_avg
    ; partial unroll
    bcf STATUS, C

    ; happily at least we can continue moving up FSR1 without having to reset
    ; anything.
    moviw FSR1++        ; byte 0
    movwf hyst_tmp
    moviw 0[FSR0]
    addwf hyst_tmp, w
    movwi 0[FSR0]

    moviw FSR1++        ; byte 1
    movwf hyst_tmp
    moviw 1[FSR0]
    addwfc hyst_tmp, w
    movwi 1[FSR0]

    moviw FSR1++        ; byte 2
    movwf hyst_tmp
    moviw 2[FSR0]
    addwfc hyst_tmp, w
    movwi 2[FSR0]

    moviw FSR1++        ; byte 3
    movwf hyst_tmp
    moviw 3[FSR0]
    addwfc hyst_tmp, w
    movwi 3[FSR0]

    decfsz hyst_cnt, f
    bra hyst_avg

    ; Right shift by FREQ_HYST_POW
    movlw FREQ_HYST_POW
    movwf hyst_cnt

hyst_shift
    prep_fsr0 freq_raw + 3
    bcf STATUS, C
    rrf INDF0, f    ; byte 3
    decf FSR0, f
    rrf INDF0, f    ; byte 2
    decf FSR0, f
    rrf INDF0, f    ; byte 1
    decf FSR0, f
    rrf INDF0, f    ; byte 0
    decfsz hyst_cnt, f
    bra hyst_shift

    ; lo and behold, it's already in freq_raw. Huzzah!

freq_processing
    ; Now this just needs to be multipled by the gate time to give us the freq
    ; in MHz!

    ; first copy the raw frequency data into the main frequency
    prep_fsr0 freq_raw
    prep_fsr1 frequency

    ; We aren't actually using all 4 bytes, but let's leave it the way it is
    ; anyway for the time being. If nothing else, it'll make reusing this code
    ; easier for a counter than would be expected to be able to measure
    ; greater ranges than in the general vicinity of 10.100-10.150 MHz.

    movlw 4
    ; be safe for now
    banksel clear_prescale_tmp
    movwf clear_prescale_tmp ; reduce, reuse, recyle

    ; first copy the raw frequency data into the main frequency
    prep_fsr0 freq_raw
    prep_fsr1 frequency

freq_copy
    moviw FSR0++
    movwi FSR1++
    decfsz clear_prescale_tmp, f
    goto freq_copy

    movlw COUNTER_POW
    movwf clear_prescale_tmp ; eh, use this again.

freq_mult
    prep_fsr1 frequency
    bcf STATUS, C
    rlf INDF1, f ; byte 0
    incf FSR1, f
    rlf INDF1, f ; byte 1
    incf FSR1, f
    rlf INDF1, f ; byte 2
    incf FSR1, f
    rlf INDF1, f ; byte 3
    decfsz clear_prescale_tmp, f
    goto freq_mult

    ; *NOW* add the offset

#ifdef FREQ_OFFSET
    ; Add the offset, if any. Fortunately for our situation, this particular
    ; frequency counter's going to be in a radio where the frequency offset will
    ; be constant. Thus, we won't need to take into account being able to change
    ; it while it's operating, saving that value to the EEPROM, etc.
    ;
    ; It may be useful to turn it off for calibration purposes, but on the
    ; other hand that might be overkill.
freq_add_offset
    prep_fsr0 frequency

    ; only add the freq offset if frequency isn't 0x00000000.
    ; If ANDing any of the bytes in frequency doesn't set the Z flag, jump
    ; straight to freq_do_add_offset. This is starting at the most significant
    ; byte, because that first or second byte's the most likely to not be zero.
freq_offset_chk
    moviw 3[FSR0]
    andlw 0xFF
    btfss STATUS, Z
    bra freq_do_add_offset

    moviw 2[FSR0]
    andlw 0xFF
    btfss STATUS, Z
    bra freq_do_add_offset

    moviw 1[FSR0]
    andlw 0xFF
    btfss STATUS, Z
    bra freq_do_add_offset

    moviw 0[FSR0]
    andlw 0xFF
    btfss STATUS, Z
    bra freq_do_add_offset

    ; none of those bytes weren't zero, so leapfrog all the way past the offset
    ; code.

    goto display_frequency

freq_do_add_offset
    bcf STATUS, C
    movlw low(FREQ_OFFSET)
    addwf INDF0, f          ; byte 1
    incf FSR0, f

    if FREQ_OFFSET > 0xFF
    movlw low(FREQ_OFFSET >> 8)
    addwfc INDF0, f         ; byte 2
    incf FSR0, f
    endif

    if FREQ_OFFSET > 0xFFFF
    movlw low(FREQ_OFFSET >> 16)
    addwfc INDF0, f         ; byte 3
    endif

#endif

display_frequency
    ; top row of LCD
    banksel row_pos
    movlw 0
    movwf row_pos
    movlw 0
    movwf col_pos
    call lcd_set_cursor

    ; once it's in BCD
    ; 10.100.00 MHz - 13 chars, fits on one line - leave off the LSDigit.

    ; copy frequency to Bin0-3, shifting as needed

    prep_fsr0 frequency

    bcf STATUS, C

    banksel freq_disp_tmp
    ; byte 4
    moviw 3[FSR0]
    movwf freq_disp_tmp
    rrf freq_disp_tmp, w
    ; this doesn't get saved to a byte, because Bin3 will hold the shifted
    ; contents of 2[FSR]

    ; byte 3
    banksel freq_disp_tmp
    moviw 2[FSR0]
    movwf freq_disp_tmp
    rrf freq_disp_tmp, w
    banksel Bin3
    movwf Bin3

    ; byte 2
    banksel freq_disp_tmp
    moviw 1[FSR0]
    movwf freq_disp_tmp
    rrf freq_disp_tmp, w
    banksel Bin2
    movwf Bin2

    ; byte 1
    banksel freq_disp_tmp
    moviw 0[FSR0]
    movwf freq_disp_tmp
    rrf freq_disp_tmp, w
    banksel Bin1
    movwf Bin1

    ; move that last bit into Bin0
    banksel freq_disp_tmp
    clrf freq_disp_tmp
    rrf freq_disp_tmp, w
    banksel Bin0
    movwf Bin0

    call Bin2Dec

    ; Could save a bit of memory with packing Bin2Dec's output, not copying,
    ; and doing the ASCII trsanslation per character. We aren't really squeezed
    ; for RAM though.

    prep_fsr0 Digit7

    ; spit it out to the LCD. Woo!
    ; just unroll this though rather than doing tricky loop stuff. We have
    ; quite a bit of program space available.
    moviw FSR0--    ; digit 7
    addlw 48
    write_w_lcd

    moviw FSR0--    ; digit 6
    addlw 48
    write_w_lcd

    ; first '.' divider
    write_literal_lcd '.'

    moviw FSR0--    ; digit 5
    addlw 48
    write_w_lcd

    moviw FSR0--    ; digit 4
    addlw 48
    write_w_lcd

    moviw FSR0--    ; digit 3
    addlw 48
    write_w_lcd

    ; second '.' divider
    write_literal_lcd '.'

    moviw FSR0--    ; digit 2
    addlw 48
    write_w_lcd 

    moviw FSR0--    ; digit 1
    addlw 48
    write_w_lcd

    ; don't print digit 0

    ; might be a nice spot to try reading a short string from program memory.
    ; for the future
    prep_fsr1 mhz_str
    movlw 4
    movwf freq_disp_tmp
print_mhz
    moviw FSR1++
    write_w_lcd
    decfsz freq_disp_tmp, f
    bra print_mhz

    ; now print " MHz"
    ;write_literal_lcd ' '
    ;write_literal_lcd 'M'
    ;write_literal_lcd 'H'
    ;write_literal_lcd 'z'

    ; take IV, FWD, REF readings here as they become available.
    ; currently just input voltage
    call ivsp_measurements

    call display_ivsp_data

    ; return with 0x80 in w to signal that the timer loop completed and the
    ; measurements have been taken, processed and displayed.
    retlw 0x80

;; end frequency counting functions
;;;;;;;;;;;;;;;;;;;

; compare two 4 byte values in FSR0 and FSR1. Result is in w
compare_4_byte
    banksel zero_tmp
    clrf zero_tmp
    clrw

    ; byte 0
    moviw FSR1++
    subwf INDF0, w
    btfsc STATUS, Z
    bsf zero_tmp, 0
    incf FSR0, f

    ; byte 1
    moviw FSR1++
    subwfb INDF0, w
    btfsc STATUS, Z
    bsf zero_tmp, 1
    incf FSR0, f

    ; byte 2
    moviw FSR1++
    subwfb INDF0, w
    btfsc STATUS, Z
    bsf zero_tmp, 2
    incf FSR0, f

    ; byte 3
    moviw FSR1++
    subwfb INDF0, w
    btfsc STATUS, Z
    bsf zero_tmp, 3     ; go ahead & set zero_tmp bit 3 for this last byte
    incf FSR0, f

    movlw 0x0F          ; if the two numbers are exactly equal, zero_tmp will
                        ; be b'00001111'.
    xorwf zero_tmp, w
    btfsc STATUS, Z     ; if XORing zero_tmp & 0x0F is zero, then all bytes were
    retlw COMP_EQUAL    ; identical. Return COMP_EQUAL (0x00) in w.

    ; If C is set, it's less than.
    btfsc STATUS, C
    retlw COMP_LESS

    ; but if C is clear, it's more
    retlw COMP_MORE

; two helpful and not-at-all-general functions too add or subtract 1 from the
; raw frequency measurement for calculating the hysteresis. For both of these
; functions, put freq_raw into FSR0.
hyst_add_1
    movlw 1
    addwf INDF0, f  ; byte 0
    incf FSR0, f
    
    movlw 0x00  ; any carry still needs to propogate up, but we don't want to
                ; actually add anything more. This will stand in for pretend
                ; bytes 1-3 to match bytes 1-3 of freq_raw. 

    addwfc INDF0, f  ; byte 1
    incf FSR0, f

    addwfc INDF0, f  ; byte 2
    incf FSR0, f

    addwfc INDF0, f  ; byte 3

    ; all done!

    return

hyst_sub_1
    ; Here is the equivalent of hyst_add_1, but for subtraction
    movlw 1
    subwf INDF0, f  ; byte 0
    incf FSR0, f
    
    movlw 0x00 

    subwfb INDF0, f  ; byte 1
    incf FSR0, f

    subwfb INDF0, f  ; byte 2
    incf FSR0, f

    subwfb INDF0, f  ; byte 3

    ; all done!
    return

; check a range of 4 bytes, bottom to top, in FSR0 to see if they are all zero.
; Return 1 if they're all zero, and 0 if they aren't. 

check_zero_4
    ; go ahead and make use of hyst_cnt here.
    banksel hyst_cnt
    movlw 4
    movwf hyst_cnt
z4loop
    moviw FSR0++
    ANDLW 0xFF
    btfss STATUS, Z
    bra z4notzero       ; if Z is not set, whatever was in FSR0 wasn't zero, so
                        ; bug out when we got it and return 0
    decfsz hyst_cnt, f
    bra z4loop

    ; if we got here, all of the bytes were zero.
z4iszero
    retlw 1
z4notzero
    retlw 0

clean_freq_hyst
    ; seems like there ought to be a better way to do this, but here we are.
    ; 'clrf INDF0' might be best, but in this case I'm going to try just a loop
    ; of 'movwi FSR0++' where w is 0.
    prep_fsr0 freq_hyst
    banksel hyst_cnt
    movlw 16
    movwf hyst_cnt
    movlw 0x00
clr_hyst
    movwi FSR0++
    decfsz hyst_cnt, f
    bra clr_hyst

    ; eh, be thorough
    clrf hyst_cnt
    return              ; One missing 'return' caused a lot of grief. D'oh!

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;; end of main code area

    include "math-functions.inc"
    include "timing-delay.inc"
    include "i2c-lcd.inc"

;;;;; lookup tables, if any

    include "lcd-row-offset.inc"

; mostly for displaying values during development. There may be an easier way
; to do this with the newfangled instructions out there.
hexdigit 
    addlw LOW(__hextbl)
    banksel tbltmp
    movwf tbltmp
    movlw HIGH(__hextbl)
    btfsc 	STATUS,C
    addlw 1
    movwf PCLATH
    movf tbltmp, w
    movwf PCL
__hextbl
    dt 0x30, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x41, 0x42, 0x43, 0x44, 0x45, 0x46

    end
