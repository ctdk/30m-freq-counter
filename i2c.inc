; constants, macros, and functions for i2c communication

; CLOCK needs be defined in the calling program like so:
; CLOCK 	EQU 	4000000

; Define these in your calling program as appropriate for your processor
; I2C_SSP_PORT        EQU     PORTC
; I2C_SSP_TRIS        EQU     TRISC
; I2C_SSP_ANSEL       EQU     ANSELC ; only if the processor requires it

; I2C_SSP_SDA         EQU     4
; I2C_SSP_SCL         EQU     3

; I2C_PIR         EQU     PIR3
; I2C_SSPIF       EQU     SSP1IF
; I2C_SSPADD      EQU     SSP1ADD
; I2C_SSPSTAT     EQU     SSP1STAT
; I2C_SSPCON      EQU     SSP1CON1
; I2C_SSPCON2     EQU     SSP1CON2
; I2C_SSPBUF      EQU     SSP1BUF
; SDA_PPS         EQU     RC4PPS
; SDA_PPS_VAL     EQU     0x16
; SCL_PPS         EQU     RC3PPS
; SCL_PPS_VAL     EQU     0x15
; I2C_CLKPPS      EQU     SSP1CLKPPS
; I2C_CLKPPS_VAL  EQU     b'00010011'
; I2C_DATPPS      EQU     SSP1DATPPS
; I2C_DATPPS_VAL  EQU     b'00010100'

; confusing, but this will set the i2c clock speed since this chip's working
; as a master, rather than setting the slave address. (?!?!?)
I2C_SSP_I2C_ADDRESS EQU (((CLOCK / 4) / 100000) - 1)

; i2c macro

i2c_ssp_wait_clear_sspif
    banksel I2C_PIR
    btfss I2C_PIR, I2C_SSPIF
    goto $-1
    bcf I2C_PIR, I2C_SSPIF

    return

; i2c functions

; functions

i2c_ssp_init_port
    BANKSEL I2C_SSP_TRIS
    bsf     I2C_SSP_TRIS,I2C_SSP_SDA; Set SDA tri-state
    bsf     I2C_SSP_TRIS,I2C_SSP_SCL; Set SCL tri-state

    BANKSEL I2C_SSP_PORT
    bcf     I2C_SSP_PORT,I2C_SSP_SDA; Set SDA low
    bcf     I2C_SSP_PORT,I2C_SSP_SCL; Set SCL low

    ; Since at the very least the p16f876 doesn't have any ANSELx registers,
    ; while at the very least the p16f15345, p16f18876, and p16f18877 do (it's
    ; probably an Enhanced Midrange thing), wrap this in an ifdef.
    ifdef I2C_SSP_ANSEL

    BANKSEL I2C_SSP_ANSEL
    bcf     I2C_SSP_ANSEL, I2C_SSP_SDA ; set SDA as digital
    bcf     I2C_SSP_ANSEL, I2C_SSP_SCL ; set SCL as digital

    endif

    banksel I2C_SSPADD
    movlw I2C_SSP_I2C_ADDRESS
    movwf I2C_SSPADD
    banksel I2C_SSPSTAT
    bcf I2C_SSPSTAT, 6
    bcf I2C_SSPSTAT, 7

    banksel I2C_PIR
    bcf I2C_PIR, I2C_SSPIF

    banksel I2C_SSPCON
    movlw b'00101000'
    movwf I2C_SSPCON

    banksel SDA_PPS
    movlw SDA_PPS_VAL
    movwf SDA_PPS
    movlw SCL_PPS_VAL
    movwf SCL_PPS

    banksel I2C_CLKPPS
    movlw I2C_CLKPPS_VAL
    movwf I2C_CLKPPS
    movlw I2C_DATPPS_VAL
    movwf I2C_DATPPS

    return

i2c_ssp_master_tx_start
    call i2c_wait_until_idle
    BANKSEL I2C_SSPCON2
    bsf I2C_SSPCON2, SEN

    return

i2c_wait_until_idle
    banksel I2C_SSPSTAT
    btfsc I2C_SSPSTAT, R_W
    goto $-1
    banksel I2C_SSPCON2
    movf I2C_SSPCON2, w
    andlw 0x1f
    btfss STATUS, Z
    goto $-3
    return

i2c_ssp_master_tx_addr
    banksel I2C_SSPCON2
    btfsc I2C_SSPCON2, SEN
    goto $-1
    ; try clearing ssp1if before moving on..
    ; call i2c_ssp_wait_clear_sspif
    
    banksel I2C_SSPBUF
    movwf I2C_SSPBUF

    banksel I2C_PIR
    btfss I2C_PIR, I2C_SSPIF
    goto $-1
    bcf I2C_PIR, I2C_SSPIF
    banksel I2C_SSPSTAT
    btfsc I2C_SSPSTAT, R_W
    goto $-1
    banksel I2C_PIR
    btfss I2C_PIR, I2C_SSPIF
    goto $-1
    banksel I2C_SSPCON2
    btfss I2C_SSPCON2, ACKSTAT
    goto i2c_ssp_master_tx_addr_got_ack

i2c_ssp_master_tx_addr_got_nack
    banksel I2C_PIR
    bcf I2C_PIR, I2C_SSPIF
    banksel I2C_SSPCON2
    bsf I2C_SSPCON2, PEN
    call i2c_ssp_wait_clear_sspif
    retlw 3

    ; wait for I2C_SSPIF to get set before going back. Hopefully that doesn't
    ; lead to some sort of endless loop again. :-/
i2c_ssp_master_tx_addr_got_ack
    banksel I2C_PIR
    btfss I2C_PIR, I2C_SSPIF
    goto $-1

    retlw 2

i2c_ssp_master_tx_byte
    banksel I2C_SSPBUF
    movwf I2C_SSPBUF
    banksel I2C_PIR
    bcf I2C_PIR, I2C_SSPIF
    banksel I2C_SSPSTAT
    btfsc I2C_SSPSTAT, R_W
    goto $-1
    banksel I2C_SSPCON2
    btfss I2C_SSPCON2, ACKSTAT
    goto i2c_ssp_master_tx_got_ack

i2c_ssp_master_tx_got_nack
    banksel I2C_PIR
    bcf I2C_PIR, I2C_SSPIF
    banksel I2C_SSPCON      ; hm?
    bsf I2C_SSPCON2, PEN
    call i2c_ssp_wait_clear_sspif

    retlw 1

i2c_ssp_master_tx_got_ack
    call i2c_ssp_wait_clear_sspif
    
    retlw 0

i2c_ssp_master_tx_stop
    BANKSEL I2C_SSPCON2
    bsf I2C_SSPCON2, PEN
    call i2c_ssp_wait_clear_sspif
    
    return

; TODO: make this actually useful instead of sitting idle forever.
i2c_write_err
    ; hmm, what to do here. Maybe for now loop indefinitely to help investigate
    goto $
    return
