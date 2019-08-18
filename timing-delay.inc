; Someday this code may take other clock speeds besides 20MHz into account, but
; today is not that day.

; only include this if it hasn't been included already, much how it works with
; C headers.
#ifndef TIMING_DELAY_INC
#define TIMING_DELAY_INC

; at 20MHz one instruction takes 0.2us
; Notes:
; 5 instructions is 1 us
; 5000 instructions is 1ms
; 50us is 250 instructions
; 1/8th of a second is 125ms (125000us)
; 1/4th is, of course, 250ms
; 1/8th is 2500 * 50us, and 625000 instructions
; 1/4th, 5000 * 50us, and 1250000 instructions.
; 1/16th, should it be needed: 62.5ms, 312500 instructions

; For 1/8th of a second, 9 * 256 = 2304, leaving 196 50us chunks to deal with
; For 1/4th of a second, 19 * 256 = 4864, leaving 136 50us chunks left over to
; deal with.

; 2 cycles are used returning after the counter is cleared, and a further 2
; setting the bit to stop the counter.

COUNT_50USEC            EQU 81
COUNT_4TH_LOOPS         EQU 19
REMAINDER_4TH_SEC       EQU 76
LAST_4TH_REMAINDER      EQU 42
COUNT_MS_LOOP           EQU 19
COUNT_MS_LOOP_REMAINDER EQU 47
COUNT_MS_LAST_REMAINDER EQU 59

; In the event that this is running on a chip that *can* run at 20 MHz but only
; has one RAM bank, undefine this #define. (It seems unlikely at the moment,
; but it may be possible. This is being really really safe.) This frequency
; counter code shouldn't work with older non-enhanced PIC16 chips, and the older
; bcf/bsf STATUS statements that banksel would generate on those chips should
; still only take an instruction anyway, but if they don't and this counter code does somehow work on those chips, your results may vary.

#define TMDELAY_MULTIPLE_BANKS

delaying_action udata
delay_cnt res 1
long_cnt_inner res 1
long_cnt_outer res 1
delay_ms_cnt res 1 	; ooops - reusing delay_cnt in delay_ms was totally
			; breaking it.

timing_delay code

delay_50us          ; call - 2 instructions (probably take to into account from
                    ; the caller's perspective?)
    movlw COUNT_50USEC  ; + 1
    movwf delay_cnt     ; + 1
dl_loop
    decfsz delay_cnt, f ; + 1, except the last one (which is 2)
    bra dl_loop         ; + 2 (ack, but not the last!)
                        ; That one there that's 2 when it's the last one, but
                        ; then there's no bra to give another 2, takes 242
                        ; instuctions
    nop
    nop             ; 2 nops to bring it up to 248
    return          ; + 2 - and done
                    ; Total instructions used: 250

delay_4th_sec       ; + 2 from calling
    ; eek! we need to add a banksel to be safe, which takes an instruction.
                                ; +1 from one of these
#ifdef TMDELAY_MULTIPLE_BANKS
    banksel delay_cnt   ; delay_cnt's on the same bank as the other variables
#else
    nop                 ; gotta use up that instruction somehow
#endif
    movlw COUNT_4TH_LOOPS       ; +1
    movwf long_cnt_outer        ; +1
    clrf long_cnt_inner         ; +1 here

    ; loop-de-loop!
dl_4th_inner
    call delay_50us             ; over 256 decrements, this will use 64000
    decfsz long_cnt_inner, f    ; instructions calling delay_50us, in addition
    bra dl_4th_inner            ; to 3 instructions per loop (2 on the last one)
                                ; with another 767, giving 64,767 total for one
                                ; complete run.
    ; don't need to clrf long_cnt_outer
    decfsz long_cnt_outer, f    ; 3 per outer loop (2 on the last, again).
    bra dl_4th_inner            ; Another, erm, 56 instructions.

    ; 19 of those loops plus the additional 56: 1,230,629 instructions, leaving
    ; 19,371 remaining. 76 x 250 + 3 (2 for the last) instructions gives 19227
    movlw REMAINDER_4TH_SEC     ; +1
    movwf long_cnt_inner        ; +1, use this again

remainder_4th_loop              ; 76 loops * (250 + 3) instructions (2 last), 
    call delay_50us             ; gives 19227, leaving 144 remaining. (Woo)
    decfsz long_cnt_inner, f    ; The beginning and end take 5, and there's 2
    bra remainder_4th_loop      ; more setting this loop up, so 137 remain

    movlw LAST_4TH_REMAINDER    ; +1
    movwf long_cnt_inner        ; +1 (135)

    ; Remember, 8 instructions are also eaten starting & blocking the counter
    ; and calling the relevant functions for counter timing.
    ; This needs to eat up 125 cycles
last_4th_remainder              ; 42 iterations uses 125 this loop 
    decfsz long_cnt_inner, f    ; +1 (+2, last)
    bra last_4th_remainder      ; +2 (0 last)

    return          ; + 2 to return
                    ; 10 instructions outside of these loops
                    ; Total instructions used: 

    ; Add more general us and ms delay functions for the lcd. Unlike the
    ; functions above, which *must* be extremely precise for frequency
    ; measurement, with these there's a little more room for an instruction to
    ; be left out or an extra one added. Since the previous functions have to be
    ; so precise, they're going to stay separate from these.

    ; delay_us - Sit in a busy loop for X microseconds, where X is a number that
    ; has been put in W.

    ; All of this brutally assumes we're using a 20MHz clock, of course.
    ; Minimum delay: 2us.
    ; Hopefully this doesn't end up being off by a us, but on the other hand
    ; this is just here for LCD screen operation delays - it doesn't need to
    ; an exact science. I think it's OK, though, aside from the minimum 2 usec
    ; delay. *shrug*

delay_us                ; - 2 instructions from calling
    ; technically we could get a minimum delay of 1.2 us, but by adding 4 more
    ; instructions here we'll get more accurate numbers.
    ; see if we can get away with not moving w to delay_cnt

    decfsz WREG, f      ; - 1 if w wasn't 1, 2 if it was.
    bra start_us_loop   ; + 2 if w wasn't 0
    return              ; and +2, if w was 1. This gets us to the 2 usec min.
start_us_loop
    nop                 ; - 1 instruction, accounting for the first usec.
delay_us_loop
    decfsz WREG, f      ; - 1 instruction in loop, 2 once it ends.
    bra us_delaying     ; - 2 instructions, but not the last one
    nop                 ; - 1 instruction
    return              ; - 2 instructions to return
us_delaying
    bra delay_us_loop   ; - 2 instructions: gives 5 instructions per loop

    ; same thing as above, but this time with milliseconds
    ; number of milliseconds to delay in W
    ; per the notes at the beginning, 5000 instructions are needed for a 1 ms
    ; delay.
delay_ms                ; 2 instructions from calling
    banksel delay_ms_cnt   ; + 1
    movwf delay_ms_cnt  ; + 1 ins

    decfsz delay_ms_cnt ; 2 instructions, unless we are only doing a 1 ms delay,
                        ; in which case it's 1 instruction. Hrm.
    bra ms_delay_setup  ; 2 instructions

    ; only if it's a 1ms delay.
    nop                 ; 1 ins
    bra last_ms_loop    ; 2 ins

    ; In either case, we end up with 9 instructions at the beginning.

    ; This one needs to use 5000 instructions.
ms_delay_setup
    ; all iterations of this loop use 5 instructions for setting up the inner
    ; loop and flow control of the outer loop.
    movlw COUNT_MS_LOOP     ; + 1
    movwf long_cnt_inner    ; + 1

    ; Looping 19 times uses 4750 instructions in calls to delay_50us and 56
    ; for loop control.
ms_delay_loop               ; the inner loop
    call delay_50us             ; 250 ins
    decfsz long_cnt_inner, f    ; 1 (2 the last)
    bra ms_delay_loop           ; 2, but 0 the last.

    ; Those 4806 instructions plus the 5 for setup/outer loop control leave 189
    ; to burn off.

    movlw COUNT_MS_LAST_REMAINDER   ; +1
    movwf long_cnt_inner            ; +1

    ; now 187
    ; 47 * 4 = 188, -1 for the last and we've used 187 instructions.
ms_delay_remainder
    nop
    decfsz long_cnt_inner, f
    bra ms_delay_remainder

    decfsz delay_ms_cnt, f  ; +1, 2 the last
    bra ms_delay_setup      ; +2, but none the last

    nop                     ; +1 after the last loop before last_ms_loop

    ; This loop must take into account the 9 instructions at the start, the 2
    ; needed to return, and the 2 setting up the main last ms loop (13 in 
    ; total), so 4987

    movlw COUNT_MS_LOOP     ; + 1
    movwf long_cnt_inner    ; + 1
last_ms_loop
    call delay_50us             ; 19 x 250 = 4750 instructions
    decfsz long_cnt_inner, f    ; +1, +2 on the last
    bra last_ms_loop            ; +2, but obviously doesn't happen on the last
                                ; Another 56 instructions for that.

    ; 237 to eat up.
    movlw COUNT_MS_LAST_REMAINDER   ; + 1
    movwf long_cnt_inner            ; + 1
    
    ; now 235
    ; This time, each round of this loop takes 4 instructions, except for the
    ; last one. This way, 59 * 4 gets us 236. Subtract 1 for the last part of
    ; the loop that only uses 3 insructions, and there's an even 235.
last_ms_remainder
    nop
    decfsz long_cnt_inner, f        ; +1, 2 on the last
    bra last_ms_remainder           ; +2, but 0 on the last

    return              ; 2 instructions

#endif  ; end TIMING_DELAY_INC #ifndef
