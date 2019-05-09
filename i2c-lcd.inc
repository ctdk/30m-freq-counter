; First, make the lcd commands as include files. The next step will be making it
; a real library, but baby steps.

    include "lcd-constants.inc"

; vars needed to be defined in calling prog:
; NOTE: actually these might be able to be defined in here
; addr_tmp?
; send_byte
; send_mode
; highnib
; lownib
; init_tmp?
; expand_tmp?
; pulse_tmp?
; bklight?
; i2c_err
; tbltmp
; hexcnt
; row_pos
; col_pos

; handy macro(s)
write4bits macro
    call expand_write
    call pulse_enable
    endm

; i2c and lcd variables that aren't needed elsewhere.
; This really could be an actual lib.
i2c_lcd_vars udata
addr_tmp  res 1
i2c_tris res 1
i2c_temp res 1
send_mode res 1
highnib res 1
lownib res 1
init_tmp res 1
expand_tmp res 1
pulse_tmp res 1
bklight res 1

i2c_lcd     code ; let linker place
; lcd functions

; put the cursor at position col, row (starting from zero)
; variables: row_pos, col_pos
lcd_set_cursor
    banksel row_pos
    movf row_pos, w
    call lcd_row_offset
    banksel col_pos
    addwf col_pos, w
    IORLW LCD_SETDDRAMADDR
    banksel send_byte
    movwf send_byte
    call lcd_command
    return

; lcd_send - send a byte
; parameters -
;   send_byte: the byte to send
;   send_mode: the mode to use while transmitting. 0 for commands, 1 for data.

lcd_send
    banksel send_byte
    MOVF send_byte, w
    ANDLW 0xF0
    banksel highnib
    MOVWF highnib
    
    banksel send_byte
    SWAPF send_byte, w
    ANDLW 0xF0
    banksel lownib
    MOVWF lownib

    MOVF highnib, w
    banksel send_mode
    IORWF send_mode, w
    write4bits

    banksel lownib
    MOVF lownib, w
    banksel send_mode
    IORWF send_mode, w
    write4bits

    RETURN

expand_write
    banksel expand_tmp
    movwf expand_tmp
    call i2c_ssp_master_tx_start
    bcf STATUS, C
    movlw LCD_ADDR
    banksel addr_tmp
    movwf addr_tmp
    rlf addr_tmp, w
    call i2c_ssp_master_tx_addr

    banksel i2c_err
    movwf i2c_err
    btfsc i2c_err, 0
    goto i2c_write_err

    banksel expand_tmp
    movf expand_tmp, w
    iorwf bklight, w
    call i2c_ssp_master_tx_byte

    banksel i2c_err
    movwf i2c_err
    btfsc i2c_err, 0
    goto i2c_write_err

    call i2c_ssp_master_tx_stop
    banksel expand_tmp
    movf expand_tmp, w

    RETURN

pulse_enable
    banksel pulse_tmp
    movwf pulse_tmp
    iorlw En
    call expand_write
    movlw 1
    call delay_us

    banksel pulse_tmp
    movf pulse_tmp, w
    andlw ~En
    call expand_write
    movlw 50
    call delay_us

    banksel pulse_tmp
    movf pulse_tmp, w

    RETURN

; issue a command to the lcd
; variables: send_mode, send_byte
lcd_command
    clrf send_mode
    call lcd_send
    return

; write a byte to the lcd
; variables: send_mode, send_byte
; constant: Rs
lcd_write
    banksel send_mode
    movlw Rs
    movwf send_mode
    call lcd_send
    return

; clear the lcd screen
lcd_clear
    banksel send_byte
    movlw LCD_CLEARDISPLAY
    movwf send_byte
    call lcd_command
    movlw 2
    call delay_ms
    return

; put the cursor at position 0, 0
lcd_home
    banksel send_byte
    movlw LCD_RETURNHOME
    movwf send_byte
    call lcd_command
    movlw 2
    call delay_ms
    return

; initialize the display
lcd_init
    movlw 50
    call delay_ms
    movlw LCD_BACKLIGHT
    banksel bklight
    movwf bklight
    call expand_write

    movlw 250
    call delay_ms
    movlw 250
    call delay_ms
    movlw 250
    call delay_ms
    movlw 250
    call delay_ms

    banksel init_tmp
    movlw 0x03    
    movwf init_tmp
    swapf init_tmp, f

    banksel init_tmp
    movf init_tmp, w
    write4bits
    movlw 4
    call delay_ms
    movlw 250
    call delay_us
    movlw 250
    call delay_us

    banksel init_tmp
    movf init_tmp, w
    write4bits
    movlw 4
    call delay_ms
    movlw 250
    call delay_us
    movlw 250
    call delay_us

    banksel init_tmp
    movf init_tmp, w
    write4bits
    movlw 150
    call delay_us

    ; bleh, somehow failed to do the last write4bits to force it into 4bit mode
    movlw 0x20
    write4bits

    banksel send_byte
    movlw LCD_FUNCTIONSET | LCD_4BITMODE | LCD_2LINE | LCD_5x8DOTS
    movwf send_byte
    call lcd_command

    banksel send_byte
    movlw LCD_DISPLAYCONTROL | LCD_DISPLAYON | LCD_CURSOROFF | LCD_BLINKOFF
    movwf send_byte
    call lcd_command

    call lcd_clear

    banksel send_byte
    movlw LCD_ENTRYMODESET | LCD_ENTRYLEFT | LCD_ENTRYSHIFTDECREMENT
    movwf send_byte
    call lcd_command

    return
    
    ; init finished

    include "i2c.inc"
    include "timing-delay.inc"
