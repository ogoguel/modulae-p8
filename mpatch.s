; =============================================================================
; APPLE IIGS MEMORY PATCH LOADER
; =============================================================================
; AUTHOR  : OG
; VERSION : V1 - 2025/11/08 (DYNAMIC ALLOC)
; HISTORY : V0 - 2025/10/18 (FIXED ALLOC)
; =============================================================================

        ORG     $9000
        TYP     SYS
        DSK     MPATCH

; -----------------------------------------------------------------------------
; CONSTANTS
; -----------------------------------------------------------------------------
TOOLBOX     EQU     $E10000
GSOS        EQU     $E100A8

; -----------------------------------------------------------------------------
; BOOT SEQUENCE INITIALIZATION
; -----------------------------------------------------------------------------
        LDA     #<BOOT_2000
        STA     $2013
        LDA     #>BOOT_2000
        STA     $2014

        CLC
        XCE
        REP     #$30

        ; INIT MEMORY MANAGER
        PHA
        LDX     #$0202
        JSL     TOOLBOX
        PLA
        STA     MASTERID
        ORA     #$0100
        STA     USERID

        ; ALLOCATE 960KB DYNAMICALLY
        PHA
        PHA
        LDA     #$0012              ; 18 BANKS (EXTRA FOR ALIGNMENT)
        PHA
        LDA     #0
        PHA
        LDA     USERID
        PHA
        PEA     $C000
        PEA     $0000
        PEA     $0000
        LDX     #$0902              ; NEW HANDLE
        JSL     TOOLBOX

HDL         EQU     $00

        PLA
        STA     HDL
        PLA
        STA     HDL+2
        BCS     ALLOC_ERROR

        LDY     #2
        LDA     [HDL],Y
        TAX
        LDA     [HDL]
        STA     SAFE_PTR
        STX     SAFE_PTR+2

        INX
        STX     SAFE_BNK            ; NEXT BANK = START 0

        SEC
        XCE
        JMP     $2000

; -----------------------------------------------------------------------------
; DATA
; -----------------------------------------------------------------------------
USERID      DS      2
MASTERID    DS      2
SAFE_PTR    DS      4
SAFE_BNK    DS      2

MSG         STR     "COULD NOT ALLOCATE 960KB"
            DB      0

; -----------------------------------------------------------------------------
; ALLOCATION ERROR HANDLER
; -----------------------------------------------------------------------------
ALLOC_ERROR
        SEC
        XCE
        SEP     #$30
        LDY     #0
@LOOP   LDA     MSG+1,Y
        BEQ     @DONE
        JSR     $FDED
        INY
        BRA     @LOOP
@DONE   RTS

; =============================================================================
; BOOT STAGE 2
; =============================================================================
BOOT_2000
        PHA
        PHP
        SEP     #$30
        LDA     #<BOOT_801
        STA     $1053
        LDA     #>BOOT_801
        STA     $1054
        PLP
        PLA
        JMP     $1000

; -----------------------------------------------------------------------------
BOOT_801
        PHA
        PHP
        SEP     #$30
        LDA     #$4C
        STA     $08F6
        LDA     #<BOOT_9400
        STA     $08F7
        LDA     #>BOOT_9400
        STA     $08F8

        LDA #$2C  ; 
        STA $080A ; INC 3F4
        STA $087F ; STZ C034
        STA $0882 ; STZ C022
        STA $0885 ; STZ C023

        PLP
        PLA
        JMP     $0801

; =============================================================================
; BOOT STAGE 3 (MAIN PATCH)
; =============================================================================
BOOT_9400
        PHA
        PHP
        SEP     #$30

        LDA #$2C
        STAL $97C2
        STAL $979A ; STZ $C022

        ; SKIP MEMORY DETECTION
        LDA     #$4C
        STAL    $9435
        LDA     #$56
        STAL    $9436
        LDA     #$94
        STAL    $9437

        ; PATCH UNCOMPRESS TABLE
        LDX     #0
@LOOP_BK
        LDAL    $A0FE+2,X
        CMP     #0
        BEQ     @SKIP1
        CMP     #1
        BEQ     @SKIP1
        CLC
        ADCL    SAFE_BNK
        STAL    $A0FE+2,X
@SKIP1  LDAL    $A0FE+6,X
        BEQ     @SKIP2
        CMP     #1
        BEQ     @SKIP2
        CLC
        ADCL    SAFE_BNK
        STAL    $A0FE+6,X
@SKIP2  TXA
        CLC
        ADC     #8
        TAX
        CMP     #8*7
        BNE     @LOOP_BK

        ; DISABLE ORIGINAL MVN
        LDA     #$2C
        STAL    $98DF

        ; INSTALL CUSTOM MVN
        LDA     #$4C
        STAL    $98D5
        LDA     #<REPLACE_MVN
        STAL    $98D6
        LDA     #>REPLACE_MVN
        STAL    $98D7

        ; INSTALL HOOK TO RESTORE MEMORY
        LDA     #$4C
        STAL    $9AE9
        LDAL    #<FAKE_9AE9
        STAL    $9AEA
        LDAL    #>FAKE_9AE9
        STAL    $9AEB

        PLP
        PLA
        JMP     $9400

; =============================================================================
; RESTORE MEMORY
; =============================================================================
FAKE_9AE9
        CLC
        XCE
        REP     #$30
        JSR     FAKE_A136
        JMP     $9AED

; -----------------------------------------------------------------------------
FAKE_A136
        MX      %00
        PHA
        PHX
        PHY

        LDX     #0
@LOOP_RESTORE_TABLE
        LDAL    $A0FE+2,X
        CMP     SAFE_BNK
        BCC     @SKIP_RE1
        SEC
        SBC     SAFE_BNK
        STAL    $A0FE+2,X
@SKIP_RE1
        LDAL    $A0FE+6,X
        CMP     SAFE_BNK
        BEQ     @SKIP_RE2
        SEC
        SBCL    SAFE_BNK
        STAL    $A0FE+6,X
@SKIP_RE2
        TXA
        CLC
        ADC     #8
        TAX
        CMP     #8*7
        BNE     @LOOP_RESTORE_TABLE

        LDY     #2
        TYA
        CLC
        ADCL    SAFE_BNK
        TAX

@LOOP_RESTORE
        PHB
        PHX
        PHY
        SEP     #$20
        TXA
        STAL    PATCH_RESTORE+2
        TYA
        STAL    PATCH_RESTORE+1
        JSR     DEBUG
        REP     #$20

        LDA     #$FFFF
        LDX     #0
        LDY     #0
PATCH_RESTORE
        MVN     $FF,$FF

        PLY
        PLX
        PLB

        INX
        INY
MAX_BNK CPX     #0
        BNE     @LOOP_RESTORE

        PLY
        PLX
        PLA
        JMP     $A136

; =============================================================================
; INTERCEPT MVN TO MOVE DATA INTO SAFE MEMORY
; =============================================================================
REPLACE_MVN
        MX      %00
        LDAL    $98E0
        TAX
        AND     #$00FF
        CMP     #0
        BEQ     @DO_NOT_TOUCH
        CMP     #1
        BEQ     @DO_NOT_TOUCH
        TXA
        CLC
        ADCL    SAFE_BNK
        BRA     @OK_BNK2
@DO_NOT_TOUCH
        TXA
@OK_BNK2
        STAL    PATCH_MVN+1
        INC
        CMP     MAX_BNK+1
        BCC     @NOT_MAX
        STAL    MAX_BNK+1
@NOT_MAX
        LDAL    $98D9
        TAX
        LDAL    $98DC
        TAY
        LDA     #$01FF
        PHB
        JSR     DEBUG
PATCH_MVN
        MVN     0,0
        JMP     $98E2

; =============================================================================
; DEBUG DISPLAY ROUTINE
; =============================================================================
DEBUG
        PHA
        PHX
        PHY
        PHP  
        TXA
        SEP     #$20
        PHA                     ; SAVE X_LOW
        REP     #$20
        XBA
        SEP     #$20
        PHA                     ; SAVE X_HIGH
        REP     #$20
        TYA
        SEP     #$20
        PHA                     ; SAVE Y_LOW     
        REP     #$20                       
        XBA
        SEP     #$20
        PHA                     ; SAVE Y_HIGH
        SEP     #$30
        
        LDAL    PATCH_MVN+1
        LDX     #40
        JSR     DISPLAY
        PLA                   ; Y HIGH
        JSR     DISPLAY
        PLA
        JSR     DISPLAY       ; Y LOW

        TXA
        CLC
        ADC     #4
        TAX

        LDAL    PATCH_MVN+2
        JSR     DISPLAY

        PLA                     ; X_HIGH
        JSR     DISPLAY
        PLA                     ; X_LOW
        JSR     DISPLAY
        

        TXA
        CLC
        ADC     #4
        TAX

        LDAL    MAX_BNK+1
        JSR     DISPLAY
        LDAL    SAFE_BNK
        JSR     DISPLAY

        TXA
        CLC
        ADC     #4
        TAX

        LDAL    $AF
        LDX     #14
        JSR     DISPLAY
        LDAL    PATCH_RESTORE+1
        LDX     #16
        JSR     DISPLAY
        LDAL    PATCH_RESTORE+2
        JSR     DISPLAY

        PLP
        PLY
        PLX
        PLA
        RTS

; -----------------------------------------------------------------------------

        mx %11
DISPLAY
        PHY
        PHA
        PHA
        AND     #$0F
        PHX
        TAX
        LDAL    CONV,X
        PLX
        STAL    $401,X
        PLA
        LSR
        LSR
        LSR
        LSR
        AND     #$0F
        PHX
        TAX
        LDAL    CONV,X
        PLX
        STAL    $400,X
        PLA
        PLY
        INX
        INX
        RTS

; -----------------------------------------------------------------------------
CONV
        DB      $B0,$B1,$B2,$B3,$B4,$B5,$B6,$B7
        DB      $B8,$B9,$C1,$C2,$C3,$C4,$C5,$C6
