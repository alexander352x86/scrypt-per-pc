#Requires AutoHotkey v2.0
#SingleInstance Force
; Tasto di blocco (Win+L): invece di bloccare, spegne solo lo schermo.
; Il PC resta acceso e collegato, i programmi aperti continuano a funzionare.
; Basta muovere il mouse o premere un tasto per riaccendere lo schermo.

#l:: {
    Sleep 400
    SendMessage 0x0112, 0xF170, 2,, "Program Manager"
}

; Se invece vuoi la SOSPENSIONE, togli il ; dalla riga sotto
; e metti il ; davanti alla riga SendMessage qui sopra.
; DllCall("PowrProf\SetSuspendState", "Int", 0, "Int", 0, "Int", 0)
