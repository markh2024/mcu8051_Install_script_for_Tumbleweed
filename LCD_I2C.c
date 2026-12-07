/*
 * LCD_I2C.c - HD44780 character LCD (16x2, 20x2 ...) on an I2C "backpack"
 *             (PCF8574 / PCF8574A), for MCS-51 / 8052 chips with SDCC.
 *
 * Why this exists: the 8051 has no hardware I2C, so the two I2C lines are
 * driven by software ("bit-banging") from two ordinary port pins.
 *
 * Wiring (default pins - change them in the HARDWARE SECTION):
 *     backpack GND -> GND        backpack VCC -> +5 V
 *     backpack SCL -> P2.0       backpack SDA -> P2.1
 *   The I2C lines need pull-up resistors (4.7k to +5 V). Most backpacks
 *   already have them; if the display never answers, add them.
 *
 * Address: 0x27 is typical for PCF8574 backpacks and 0x3F for PCF8574A.
 *   Set LCD_I2C_ADDR to 0 to let the program search for it.
 *
 * Calibrated for a 12-clock chip at 11.0592 MHz (STC89C52 and similar).
 * For a 1-clock chip (STC12/STC15 ...) see "I2C_DELAY" and "MS_LOOPS" below.
 */

#include <8051.h>

/* ===================== HARDWARE SECTION: BEGIN (edit for your wiring) ===================== */
__sbit __at (0xA0) I2C_SCL;   /* P2.0  (P2 is at 0xA0, so P2.n is 0xA0 + n) */
__sbit __at (0xA1) I2C_SDA;   /* P2.1 */
__sbit __at (0x90) ERR_LED;   /* P1.0  goes LOW when no display answers (LED on if active-low) */

#define SCL(v)      (I2C_SCL = (v))
#define SDA(v)      (I2C_SDA = (v))
#define SDA_IN      (I2C_SDA)
#define ERR_LED_ON()   (ERR_LED = 0)
#define ERR_LED_OFF()  (ERR_LED = 1)
#define NOP()       __asm nop __endasm

#ifndef LCD_I2C_ADDR
#define LCD_I2C_ADDR 0x27     /* 7-bit address, or 0 to search 0x20-0x27 and 0x38-0x3F */
#endif
#ifndef MS_LOOPS
#define MS_LOOPS 115          /* delay_ms() inner loop: about 0.89 ms per ms at 11.0592 MHz, 12-clock */
#endif
/* ===================== HARDWARE SECTION: END ===================== */

/* PCF8574 output pin -> LCD signal. This is the layout used by the common
 * "LCM1602 IIC" backpack: P0=RS P1=RW P2=E P3=backlight P4..P7=D4..D7.
 * If your backpack differs (text is garbled), change these four lines. */
#define BP_RS 0x01
#define BP_RW 0x02            /* never set: we only write to the display */
#define BP_EN 0x04
#define BP_BL 0x08

static unsigned char lcd_addr;          /* 7-bit I2C address in use */
static unsigned char lcd_bl = BP_BL;    /* backlight bit, kept in every byte we send */

/* ------------------------------------------------------------------ */
/* Delays                                                              */
/* ------------------------------------------------------------------ */
void delay_ms(unsigned int ms) {
    unsigned int i, j;
    for (i = 0; i < ms; i++)
        for (j = 0; j < MS_LOOPS; j++);
}

/* Half of an I2C clock period. Standard-mode I2C needs SCL low >= 4.7 us and
 * high >= 4.0 us. The call, the return and the four NOPs take about 8 machine
 * cycles = 8.7 us at 11.0592 MHz (12-clock), which meets that.
 * 1-clock chips run 12 times faster: add many more NOP() lines (about 40). */
static void i2c_delay(void) {
    NOP(); NOP(); NOP(); NOP();
}

/* ------------------------------------------------------------------ */
/* Software I2C master (write only, one master, no clock stretching)    */
/* ------------------------------------------------------------------ */
void i2c_start(void) {
    SDA(1); SCL(1); i2c_delay();
    SDA(0);         i2c_delay();      /* SDA falls while SCL is high = START */
    SCL(0);
}

void i2c_stop(void) {
    SDA(0); SCL(1); i2c_delay();
    SDA(1);         i2c_delay();      /* SDA rises while SCL is high = STOP  */
}

/* Send one byte, most significant bit first. Returns 1 if the slave
 * acknowledged (pulled SDA low during the 9th clock), 0 if not. */
unsigned char i2c_write(unsigned char b) {
    unsigned char i, ack;
    for (i = 0; i < 8; i++) {
        SDA((b & 0x80) ? 1 : 0);
        b <<= 1;
        i2c_delay();
        SCL(1); i2c_delay();
        SCL(0);
    }
    SDA(1);                           /* release SDA so the slave can answer */
    i2c_delay();
    SCL(1); i2c_delay();
    ack = SDA_IN ? 0 : 1;
    SCL(0);
    return ack;
}

/* Does anything answer at this 7-bit address? */
unsigned char i2c_probe(unsigned char addr7) {
    unsigned char ack;
    i2c_start();
    ack = i2c_write((unsigned char)(addr7 << 1));   /* bit 0 = 0: write */
    i2c_stop();
    return ack;
}

/* Search the two address ranges used by PCF8574 (0x20-0x27) and PCF8574A
 * (0x38-0x3F). Returns the first address that answers, or 0 if none. */
unsigned char i2c_find_lcd(void) {
    unsigned char a;
    for (a = 0x20; a <= 0x27; a++)
        if (i2c_probe(a)) return a;
    for (a = 0x38; a <= 0x3F; a++)
        if (i2c_probe(a)) return a;
    return 0;
}

/* ------------------------------------------------------------------ */
/* LCD through the PCF8574                                              */
/* ------------------------------------------------------------------ */
/* One nibble = three bytes: data with E low (set-up), E high, E low again.
 * The LCD takes the nibble on the falling edge of E. 'nib' uses bits 7..4. */
static void pcf_nibble(unsigned char nib, unsigned char rs) {
    unsigned char d = (nib & 0xF0) | lcd_bl | rs;
    i2c_write(d);
    i2c_write(d | BP_EN);
    i2c_write(d);
}

/* A single nibble on its own (used only in the reset sequence). */
static void lcd_send_nibble(unsigned char nib, unsigned char rs) {
    i2c_start();
    i2c_write((unsigned char)(lcd_addr << 1));
    pcf_nibble(nib, rs);
    i2c_stop();
}

/* A full byte as two nibbles, high first, in one I2C transaction. */
static void lcd_send_byte(unsigned char val, unsigned char rs) {
    i2c_start();
    i2c_write((unsigned char)(lcd_addr << 1));
    pcf_nibble(val & 0xF0, rs);
    pcf_nibble((unsigned char)(val << 4) & 0xF0, rs);
    i2c_stop();
}

void lcd_cmd(unsigned char cmd) {
    lcd_send_byte(cmd, 0);
    if (cmd == 0x01 || cmd == 0x02)
        delay_ms(2);                  /* Clear and Home need > 1.52 ms */
}

void lcd_char(char c) {
    lcd_send_byte((unsigned char)c, BP_RS);
}

void lcd_clear(void) { lcd_cmd(0x01); }

void lcd_print(const char *s) {
    while (*s)
        lcd_char(*s++);
}

/* Line start addresses in the LCD's memory. Two-line displays use rows 0
 * and 1 (0x00 and 0x40) whatever their width; rows 2 and 3 are for 4-line ones. */
static const unsigned char __code row_addr[4] = { 0x00, 0x40, 0x14, 0x54 };

void lcd_set_cursor(unsigned char row, unsigned char col) {
    lcd_cmd(0x80 | (unsigned char)(row_addr[row & 3] + col));
}

/* Switch the backlight on (1) or off (0). */
void lcd_backlight(unsigned char on) {
    lcd_bl = on ? BP_BL : 0;
    i2c_start();
    i2c_write((unsigned char)(lcd_addr << 1));
    i2c_write(lcd_bl);
    i2c_stop();
}

/* Wake the display up in 4-bit mode. Returns the 7-bit I2C address that was
 * used, or 0 if no display answered (and then the error LED is switched on). */
unsigned char lcd_i2c_init(void) {
    unsigned char a;

    ERR_LED_OFF();
    delay_ms(60);                     /* the LCD needs > 40 ms after power-on */

    a = LCD_I2C_ADDR;
    if (a == 0) a = i2c_find_lcd();
    if (a == 0 || !i2c_probe(a)) {
        ERR_LED_ON();
        return 0;
    }
    lcd_addr = a;

    /* HD44780 reset sequence for a 4-bit interface */
    lcd_send_nibble(0x30, 0);  delay_ms(5);    /* > 4.1 ms */
    lcd_send_nibble(0x30, 0);  delay_ms(1);    /* > 100 us */
    lcd_send_nibble(0x30, 0);  delay_ms(1);
    lcd_send_nibble(0x20, 0);                  /* switch to the 4-bit interface */

    lcd_cmd(0x28);                /* 4-bit, 2 lines, 5x8 font */
    lcd_cmd(0x0C);                /* display on, cursor off, blink off */
    lcd_cmd(0x06);                /* cursor moves right after each character */
    lcd_cmd(0x01);                /* clear the display */
    return a;
}

/* ------------------------------------------------------------------ */
/* Small helpers for printing numbers                                   */
/* ------------------------------------------------------------------ */
void lcd_print_hex(unsigned char v) {
    static const char digits[] = "0123456789ABCDEF";
    lcd_char(digits[v >> 4]);
    lcd_char(digits[v & 0x0F]);
}

void lcd_print_u8(unsigned char v) {      /* always three digits: 000 to 255 */
    lcd_char('0' + v / 100);
    lcd_char('0' + (v / 10) % 10);
    lcd_char('0' + v % 10);
}

/* Second line of the demo:  "I2C 0x27 cnt:042"  (exactly 16 characters) */
void show_status(unsigned char addr, unsigned char count) {
    lcd_set_cursor(1, 0);
    lcd_print("I2C 0x");
    lcd_print_hex(addr);
    lcd_print(" cnt:");
    lcd_print_u8(count);
}

/* ------------------------------------------------------------------ */
/* Demo                                                                 */
/* ------------------------------------------------------------------ */
void main(void) {
    unsigned char addr, n = 0;

    addr = lcd_i2c_init();
    if (addr == 0) {
        while (1) { }                 /* no display found: the error LED stays on */
    }

    lcd_set_cursor(0, 0);
    lcd_print("Hello STC80C52RC!");

    while (1) {
        show_status(addr, n++);       /* a counter proves the bus keeps working */
        delay_ms(1000);
    }
}
