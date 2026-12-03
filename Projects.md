## Starter projects {#starter-projects}

Once the IDE starts, these three short projects take you from a working
installation to code running on an 8051. The code was compiled with
**SDCC 4.2.0** while this page was prepared, so you know it builds before
you type a line.

-   [Meet the hardware](#project-hardware)
-   [Project 1 — Set up the IDE to compile C](#project-1)
-   [Project 2 — The 8051 registers explained](#project-2)
-   [Project 3 — `LCD.c` explained line by line](#project-3)

### Meet the hardware {#project-hardware}

<figure class="photo">
  <img src="@@IMG_BOARD@@" width="1518" height="2048"
       alt="An 8051 development board: a green circuit board with a 40-pin ZIF socket holding a chip marked STC, a four-digit seven-segment display, a row of red, green and yellow LEDs, a 4 by 4 matrix keypad with four extra buttons, a relay, a buzzer and rows of yellow pin headers.">
  <figcaption><strong>The development board used in these examples.</strong>
  Click the picture to enlarge it.</figcaption>
</figure>

What you can see in the photo:

-   a **40-pin ZIF socket** holding an 8051-family chip marked "STC";
-   **two crystals**, marked 12.000 and 11.0592 — check your board's
    schematic to see which one clocks the microcontroller. 11.0592 MHz is
    the classic serial-friendly crystal, and it is the one the delay
    loops in `LCD.c` were tuned for;
-   a **four-digit seven-segment display**;
-   a **row of LEDs** (red, green and yellow);
-   a **4 × 4 matrix keypad** and four separate buttons labelled UP, L, R
    and DOWN;
-   a **relay** (SONGLE, 5 V coil), a **buzzer**, a USB-B socket, a
    DS18B20 footprint and an infrared emitter and receiver;
-   **pin headers** labelled P00–P07 and P20–P27, so port pins can be
    jumpered to the on-board parts or to your own LCD module.

Boards of this type vary. Always follow the labels printed on **your**
board and its schematic, especially for which port pin drives which LED.

### Project 1 — Set up the IDE to compile C {#project-1}

MCU 8051 IDE does not contain a C compiler. It calls **SDCC** (Small
Device C Compiler) and shows you the result. Follow these steps once.

**1. Confirm that SDCC is installed**

The installer's main menu option **3) Check/install SDCC and configure
PATH** does this for you. To check by hand:

``` bash
sdcc --version
```

The first line should list `mcs51` among the supported targets, for
example `SDCC : mcs51/z80/... 4.2.0 #13081 (Linux)`. If SDCC is missing,
or built without MCS-51 support, the IDE's **Compiler messages** tab says
so when you try to compile.

**2. Start the IDE**

``` bash
mcu8051ide
```

The installer creates the launcher in `~/.local/bin`. If the command is
not found, use the installer's **Launch MCU 8051 IDE** option, or run
`./mcu8051ide` from inside the IDE source folder.

**3. Look at the compiler settings**

Open **Configure → Configure Compiler**. The dialog is titled *Configure
compiler* and has a tab called **C language — SDCC**. The defaults are
fine for a first project. The same tab has a **Custom options for SDCC**
box for extra command-line options when you need them later.

**4. Create a project**

Choose **Project → New**. Give the project a **name** and a **directory**,
and choose the processor. The IDE offers **AT89S52** by default.

> The IDE does not list STC chips by name. The STC89C52 on the board is
> 8052-compatible, so AT89S52 is a close match for simulation. Features
> that are specific to STC chips are not simulated. (SDCC does ship an
> `stc89.h` header for those extra registers.)

**5. Add the code**

Choose **File → New**, paste the program below, and save it as `blink.c`
in the project directory.

``` c
#include <8051.h>

void delay_ms(unsigned int ms) {
    unsigned int i, j;
    for (i = 0; i < ms; i++)
        for (j = 0; j < 115; j++);
}

void main(void) {
    while (1) {
        P1_0 = 0;          /* LED on  (active-low wiring) */
        delay_ms(500);
        P1_0 = 1;          /* LED off */
        delay_ms(500);
    }
}
```

-   `#include <8051.h>` is SDCC's header for the standard 8051 registers.
    It defines `P1_0`, which is bit 0 of port 1 (pin P1.0).
-   Writing `0` or `1` to `P1_0` sets that pin low or high. Many boards
    wire LEDs so that **low turns them on**; if yours is the other way
    round, swap the two values.
-   The nested `for` loop is a crude half-second delay. [Project 3](#project-3)
    shows exactly how long such loops really take.
-   If your LED is on another pin, change `P1_0`. On this board the
    port headers are labelled P00–P07 and P20–P27, so for example
    `P0_0` or `P2_3` may be what you need.

**6. Tell the IDE which file to build**

Choose **Project → Edit project** and set **Project main file** to
`blink.c`. Leaving it empty means "compile the file that is currently
open".

**7. Compile**

Choose **Tools → Compile** (or **Tools → Compile this file**). Watch the
**Compiler messages** tab at the bottom. When it finishes without errors,
the IDE has produced an Intel HEX (`.hex`) file, which is the file a
programmer writes into the chip. SDCC 4.2.0 compiled this example to
**156 bytes** of code.

**8. Run it in the simulator**

Choose **Simulator → Start / Shutdown**, then use **Step**, **Animate**
or **Run** from the same menu. Open the **IO Ports** tab at the bottom
and watch P1.0 change. Set the simulator's **Clock** value to your
crystal's frequency in kHz (the screenshot at the top of this page shows
`12000`, meaning 12 MHz).

**9. Put it on the chip**

The IDE compiles and simulates; writing the `.hex` file to a real chip is
done with a programmer, and the method depends on your board. For STC
chips with a USB-serial link, an open-source tool such as `stcgal` is
commonly used. Follow your board's instructions.

**If something goes wrong**

| Symptom | What to check |
|---------|---------------|
| Compiler messages say SDCC is not installed, or does not support MCS-51 | Run `sdcc --version`; install SDCC with the installer's option 3 |
| `fatal error: 8051.h: No such file` | The SDCC headers are normally in `/usr/share/sdcc/include/mcs51/` (the demo file in the screenshot mentions that folder); reinstall SDCC |
| Compile works but nothing happens on the board | LED pin and jumpers, active-low versus active-high wiring, and whether the HEX file was really programmed |

### Project 2 — The 8051 registers explained {#project-2}

The right-hand and bottom panels of the IDE (see the screenshot at the
top) are a live view of the registers described here. Every one of them
is a **special function register (SFR)**: a byte with its own address in
the chip's register space, from `80h` to `FFh`, that controls or reports
on a piece of hardware.

In that screenshot you can see the state right after reset: **P1 and P3
read `FF`** (every pin high), the stack pointer **SP is `07`**, the
accumulator and B are `00`, and the **Clock** field says `12000` (kHz).

#### The registers you will meet first

| Name | Address | Bit-addressable | What it does |
|------|---------|:---------------:|--------------|
| `P0` | `80h` | yes | Port 0 pins |
| `SP` | `81h` | no | Stack pointer |
| `DPL`, `DPH` | `82h`, `83h` | no | Low and high byte of the 16-bit data pointer **DPTR** |
| `PCON` | `87h` | no | Power control: serial speed doubling, idle and power-down |
| `TCON` | `88h` | yes | Timer 0 and 1 run and overflow flags; external interrupt flags |
| `TMOD` | `89h` | no | Timer 0 and 1 mode selection |
| `TL0`, `TH0` | `8Ah`, `8Ch` | no | Timer 0 count (low, high) |
| `TL1`, `TH1` | `8Bh`, `8Dh` | no | Timer 1 count (low, high) |
| `P1` | `90h` | yes | Port 1 pins |
| `SCON` | `98h` | yes | Serial port control |
| `SBUF` | `99h` | no | Serial data (send and receive) |
| `P2` | `A0h` | yes | Port 2 pins |
| `IE` | `A8h` | yes | Interrupt enable |
| `P3` | `B0h` | yes | Port 3 pins |
| `IP` | `B8h` | yes | Interrupt priority |
| `PSW` | `D0h` | yes | Program status word (flags and register-bank select) |
| `ACC` (`A`) | `E0h` | yes | The accumulator: the main working register |
| `B` | `F0h` | yes | Second working register, used by multiply and divide |

**Bit-addressable** means the register's address is a multiple of 8, so
each of its eight bits has its own bit address and can be set or cleared
with one instruction. That is exactly how `LCD.c` controls single LCD
pins ([Project 3](#project-3)).

The simulator shows a few extra bits for some chips (for example in the
`IE`, `IP` and `PCON` rows of the screenshot). Those belong to the chip
you chose in the project, not to the basic 8051.

#### PSW — the status flags

| Bit | Name | Meaning |
|:---:|------|---------|
| 7 | `CY` | **Carry** from the last add or subtract |
| 6 | `AC` | Auxiliary carry (from bit 3), used for BCD arithmetic |
| 5 | `F0` | Free flag for your own use |
| 4 | `RS1` | Register bank select, high bit |
| 3 | `RS0` | Register bank select, low bit |
| 2 | `OV` | **Overflow** in signed arithmetic |
| 1 | — | Not used on the original 8051 |
| 0 | `P` | **Parity** of the accumulator (1 when it holds an odd number of 1 bits) |

#### Register banks: R0 to R7

`R0`–`R7` are eight fast working registers that live in ordinary RAM.
There are four banks, and `RS1:RS0` in PSW chooses which bank is active.
That lets an interrupt routine switch banks instead of saving registers.

| `RS1` `RS0` | Active bank | `R0`–`R7` live at |
|:-----------:|:-----------:|-------------------|
| 0 0 | 0 (the reset default) | `00h`–`07h` |
| 0 1 | 1 | `08h`–`0Fh` |
| 1 0 | 2 | `10h`–`17h` |
| 1 1 | 3 | `18h`–`1Fh` |

You can see this in the compiler's output for `LCD.c`: it begins with
lines such as `ar4 = 0x04`, which simply give names to the bank-0
register addresses, and instructions like `mov ar4,r6` copy between two of
those addresses. The first 16-bit argument of a function is passed in
`DPL`/`DPH`, which is why you will see `mov r6,dpl` and `mov r7,dph`.

#### Where everything lives: the internal RAM map

| Address | Contents |
|---------|----------|
| `00h`–`1Fh` | Four register banks (R0–R7 each) |
| `20h`–`2Fh` | **Bit-addressable RAM**: 128 individual flags, bit addresses `00h`–`7Fh` |
| `30h`–`7Fh` | General-purpose RAM; the stack also lives here |
| `80h`–`FFh` | The special function registers (direct addressing). On 8052-type chips, the **upper 128 bytes of RAM** share these addresses and are reached through `@R0`/`@R1` |

The stack grows upward from where `SP` points. At reset `SP` is `07h`, so
the first `PUSH` stores at `08h`. SDCC's memory summary for `LCD.c`
reports *Stack starts at 0x09 (sp set to 0x08) with 247 bytes available*,
so its start-up code moves the stack just above bank 0.

#### Ports

`P0`–`P3` are the pins. Writing a `1` lets the pin float high (the
output is weak), which is also how you **read** a pin: write `1`, then
read. Port 0 has no internal pull-ups, so it needs external ones when
used as an output. Ports 1, 2 and 3 have them. Several port 3 pins also
have special jobs (serial, interrupts, timer inputs).

#### Timers: TMOD and TCON

`TMOD` configures both timers: the high nibble is Timer 1, the low
nibble Timer 0.

| Bit | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|-----|---|---|---|---|---|---|---|---|
| Name | `GATE` | `C/T` | `M1` | `M0` | `GATE` | `C/T` | `M1` | `M0` |
| Belongs to | Timer 1 | Timer 1 | Timer 1 | Timer 1 | Timer 0 | Timer 0 | Timer 0 | Timer 0 |

`M1 M0` choose the mode: **0** = 13-bit, **1** = 16-bit, **2** = 8-bit
with automatic reload, **3** = Timer 0 split into two 8-bit timers.
`C/T` = 0 counts machine cycles (a timer); 1 counts pulses on a pin (a
counter).

`TCON` runs the timers and reports overflow: `TF1` (bit 7), `TR1`
(6), `TF0` (5), `TR0` (4), then the external-interrupt flags `IE1`, `IT1`,
`IE0`, `IT0`. Setting `TR0` starts Timer 0; `TF0` becomes 1 when it
overflows.

On a standard (12-clock) 8051 one machine cycle is 12 oscillator
periods, so at 11.0592 MHz it is **1.0851 µs**. For a 16-bit timer
(mode 1), to get 50 ms you need 46 080 counts, so load
`65536 − 46080 = 19456 = 0x4C00`: `TH0 = 0x4C`, `TL0 = 0x00`. With a
12 MHz crystal, 50 000 counts are needed and the value is `0x3CB0`.

#### Interrupts: IE, IP and the vectors

`IE` switches interrupts on: `EA` (bit 7) is the master switch, then `ES`
(serial), `ET1`, `EX1`, `ET0`, `EX0`. `IP` marks any of them as high
priority. When an interrupt fires, the CPU jumps to a fixed address:

| Source | Vector address | SDCC `__interrupt(n)` |
|--------|:--------------:|:---------------------:|
| External 0 | `0003h` | 0 |
| Timer 0 | `000Bh` | 1 |
| External 1 | `0013h` | 2 |
| Timer 1 | `001Bh` | 3 |
| Serial | `0023h` | 4 |

The address is `8 × n + 3`. Reset starts at `0000h`.

#### The serial port: SCON, SBUF and PCON

`SCON` selects the serial mode and holds the flags `TI` (byte sent) and
`RI` (byte received). `SBUF` is the data register: writing sends a byte,
reading returns the received byte. A common setup for **9600 baud at
11.0592 MHz** is Timer 1 in mode 2 with reload value `0xFD`:
`TMOD |= 0x20; TH1 = TL1 = 0xFD; SCON = 0x50; TR1 = 1;`.

#### Putting registers to work: a one-second tick from Timer 0

This program uses `TMOD`, `TH0`/`TL0`, `ET0`, `EA`, `TR0` and an interrupt
to toggle P1.0 once per second without a delay loop. It compiled with
SDCC 4.2.0 while this page was prepared.

``` c
#include <8051.h>

volatile unsigned char ticks;

void timer0_isr(void) __interrupt(1) {
    TH0 = 0x4C;  TL0 = 0x00;           /* reload: 50 ms at 11.0592 MHz */
    if (++ticks == 20) {               /* 20 x 50 ms = 1 second */
        ticks = 0;
        P1_0 = !P1_0;
    }
}

void main(void) {
    TMOD = (TMOD & 0xF0) | 0x01;       /* Timer 0, mode 1 (16-bit)     */
    TH0 = 0x4C;  TL0 = 0x00;
    ET0 = 1;                           /* enable the Timer 0 interrupt */
    EA  = 1;                           /* master interrupt enable      */
    TR0 = 1;                           /* start Timer 0                */
    while (1) { }
}
```

Try it in the simulator: after **Simulator → Start / Shutdown**, watch
`TH0`/`TL0` count, `TF0` set, and `ticks` change in the **C variables** tab.

### Project 3 — `LCD.c` explained line by line {#project-3}

`LCD.c` initialises a standard **HD44780** character LCD (16 columns by 2
rows) in **4-bit mode** and prints two lines of text. It compiled with
SDCC 4.2.0 with **no warnings**, using **513 bytes** of code.

#### Wiring

The code drives the LCD from port 2:

| LCD pin | Connect to | In the code |
|---------|------------|-------------|
| `RS` | P2.0 | `LCD_RS` |
| `E` (enable) | P2.1 | `LCD_EN` |
| `D4`, `D5`, `D6`, `D7` | P2.4, P2.5, P2.6, P2.7 | upper half of `P2` |
| `D0`–`D3` | not connected | 4-bit mode uses only D4–D7 |
| `R/W` | **GND** | the code never reads the LCD |
| `VSS` / `VDD` | GND / +5 V | |
| `V0` | contrast pot | |
| `A` / `K` | backlight (+ through a resistor / GND) | |

On the board in the photo, the P20–P27 header gives access to port 2. Your
LCD module's pin order can differ; check its datasheet.

#### The full source

<details markdown="1">
<summary>Show <code>LCD.c</code> (103 lines)</summary>

``` c
@@LCD_C@@
```

</details>

#### 1. Header and pin definitions

``` c
#include <8051.h>

__sbit __at (0xA0) LCD_RS; // P2.0
__sbit __at (0xA1) LCD_EN; // P2.1

#define LCD_PORT P2
```

-   `8051.h` declares the standard SFRs, including `P2`.
-   `__sbit __at (0xA0) LCD_RS;` names a single **bit address**. `P2` is
    at `A0h` and is bit-addressable, so its eight bits are `A0h`–`A7h`:
    `A0h` is P2.0 and `A1h` is P2.1. SDCC turns `LCD_EN = 1;` into one
    `setb` instruction and `LCD_EN = 0;` into one `clr` (you can see this in
    the generated assembly).
-   `LCD_PORT` is just another name for `P2`.

#### 2. `delay_us` — the short delay

``` c
void delay_us(unsigned int us) {
    while (us--) {
        __asm nop __endasm;
        __asm nop __endasm;
    }
}
```

`__asm nop __endasm;` inserts one `nop` (do nothing for one machine
cycle). Despite the name, this is **not** a precise microsecond delay.
Counting the machine cycles in the assembly SDCC 4.2.0 generated:

| Instruction in the loop | Cycles |
|-------------------------|:------:|
| `mov ar4,r6` and `mov ar5,r7` (copy the counter, 16-bit) | 2 + 2 |
| `dec r6` and `cjne r6,#0xff,...` | 1 + 2 |
| `mov a,r4`, `orl a,r5`, `jz` (test for zero) | 1 + 1 + 2 |
| two `nop` | 1 + 1 |
| `sjmp` back to the top | 2 |
| **Total per count** | **15** |

On a 12-clock chip at 11.0592 MHz one cycle is 1.085 µs, so each count
takes about **16 µs**. That means `delay_us(5)` is roughly 80 µs and
`delay_us(50)` roughly 0.8 ms.

That is slower than the name suggests, but for an LCD **longer is safe**:
the controller only needs minimum times. If you move this code to a faster
chip (a 1-clock STC15, for example) the delays shrink by about twelve times.

#### 3. `delay_ms` — the longer delay

``` c
void delay_ms(unsigned int ms) {
    unsigned int i, j;
    for (i = 0; i < ms; i++)
        for (j = 0; j < 115; j++);
}
```

The inner loop is 7 cycles per pass (`dec`, `cjne`, `mov`, `orl`, `jnz`)
and runs 115 times: 805 cycles, plus about 14 for the outer loop. That is
roughly **819 cycles ≈ 0.89 ms** at 11.0592 MHz (about 11% short of 1 ms)
and about 0.82 ms at 12 MHz. The compiler kept the empty loops (they are
visible in the assembly), but another compiler setting could remove them.

It is still good enough here, as the table in section 11 shows. For
accurate timing, use a hardware timer ([Project 2](#project-2)).

#### 4. `lcd_pulse_enable` — clocking data in

``` c
void lcd_pulse_enable(void) {
    LCD_EN = 1;
    delay_us(5);
    LCD_EN = 0;
    delay_us(50);
}
```

The HD44780 captures the data lines on the **falling edge of E**. The
code raises E, waits about 80 µs, lowers E (the edge that latches the
data) and waits about 0.8 ms for the controller to finish. The high time
is far longer than the sub-microsecond minimum in the datasheet.

#### 5. `lcd_send_nibble` — four bits at a time

``` c
void lcd_send_nibble(unsigned char nibble) {
    LCD_PORT = (LCD_PORT & 0x0F) | (nibble & 0xF0);
    lcd_pulse_enable();
}
```

The data goes out on P2.4–P2.7, the **upper** half of the port. The line
`(LCD_PORT & 0x0F)` keeps P2.0–P2.3 as they are (RS and E live there), and
`(nibble & 0xF0)` supplies the new upper half. The compiler produces:

``` text
mov  a,_P2      ; read port 2
anl  a,#0x0f    ; keep the low nibble (RS, E ...)
mov  r6,a
mov  a,#0xf0
anl  a,r7       ; take the upper nibble of the argument
orl  a,r6       ; combine
mov  _P2,a      ; write port 2
```

It reads the **pins** of P2 (`mov a,_P2`). That works here because the pins
simply follow what was written.

#### 6. `lcd_cmd` and `lcd_char` — commands and characters

``` c
void lcd_cmd(unsigned char cmd) {
    LCD_RS = 0;
    lcd_send_nibble(cmd & 0xF0);        // upper nibble
    lcd_send_nibble((cmd << 4) & 0xF0); // lower nibble
    if (cmd == 0x01 || cmd == 0x02) {
        delay_ms(2);
    }
}

void lcd_char(char dat) {
    LCD_RS = 1;
    lcd_send_nibble(dat & 0xF0);
    lcd_send_nibble((dat << 4) & 0xF0);
}
```

-   **RS = 0** means "this byte is a command"; **RS = 1** means "this byte
    is data to show" (a character code).
-   In 4-bit mode every byte is sent as two nibbles, **upper first**. The
    expression `(cmd << 4) & 0xF0` moves the lower nibble up into the
    upper half.
-   Worked example, the letter `H` = `0x48`: first nibble `0x40`
    (P2.7–P2.4 = `0100`), second nibble `(0x48 << 4) & 0xF0 = 0x80`
    (`1000`).
-   Clear (`0x01`) and Home (`0x02`) take about 1.5 ms inside the LCD, so
    they get an extra `delay_ms(2)`. Every other command is covered by the
    delay already inside `lcd_pulse_enable`.
-   There is no busy-flag check because `R/W` is tied to ground; the code
    waits fixed times instead.

#### 7. `lcd_print` and `lcd_set_cursor`

``` c
void lcd_print(const char *str) {
    while (*str) {
        lcd_char(*str++);
    }
}

void lcd_set_cursor(unsigned char row, unsigned char col) {
    unsigned char address = (row == 0) ? (0x80 + col) : (0xC0 + col);
    lcd_cmd(address);
}
```

`lcd_print` walks along the text until the zero byte that ends every C
string. `lcd_set_cursor` sends the **Set DDRAM address** command (bit 7
set). On a 16 × 2 display, row 0 starts at address `0x00` and row 1 at
`0x40`, so the commands are `0x80 + col` and `0xC0 + col`.

#### 8. `lcd_init` — waking the display up

``` c
void lcd_init(void) {
    delay_ms(20);           // wait >15 ms after power-on
    LCD_RS = 0;
    LCD_EN = 0;

    lcd_send_nibble(0x30);
    delay_ms(5);
    lcd_send_nibble(0x30);
    delay_us(150);
    lcd_send_nibble(0x30);
    delay_us(150);
    lcd_send_nibble(0x20);  // switch to the 4-bit interface

    lcd_cmd(0x28);
    lcd_cmd(0x0C);
    lcd_cmd(0x06);
    lcd_cmd(0x01);
}
```

At power-up the LCD does not know whether it is connected with 4 or 8
wires. The datasheet's reset sequence sends `0x3` three times (as
single nibbles, because D0–D3 are not connected), then `0x2` to select
4-bit mode. After that, full bytes can be sent.

| Step | Value | Meaning | Wait needed | Wait in the code (estimated) |
|------|-------|---------|-------------|------------------------------|
| power-on | | LCD starts up | > 15 ms | `delay_ms(20)` ≈ 17.8 ms |
| 1 | `0x3` | reset | > 4.1 ms | `delay_ms(5)` ≈ 4.4 ms |
| 2 | `0x3` | reset | > 100 µs | `delay_us(150)` ≈ 2.4 ms |
| 3 | `0x3` | reset | | `delay_us(150)` ≈ 2.4 ms |
| 4 | `0x2` | **4-bit interface** | | about 0.8 ms (from the enable pulse) |
| 5 | `0x28` | **Function set**: 4-bit, 2 lines, 5 × 8 font | | |
| 6 | `0x0C` | **Display control**: display on, cursor off, blink off | | |
| 7 | `0x06` | **Entry mode**: cursor moves right after each character | | |
| 8 | `0x01` | **Clear display** | > 1.52 ms | `delay_ms(2)` ≈ 1.8 ms |

The "estimated" waits come from the cycle counts in sections 2 and 3 at
11.0592 MHz. Each one meets or exceeds what the datasheet asks for. The
command values break down as follows:

-   `0x28` = `0010 1000`: bit 4 `DL` = 0 (4-bit), bit 3 `N` = 1 (two lines),
    bit 2 `F` = 0 (5 × 8 font).
-   `0x0C` = `0000 1100`: bit 2 `D` = 1 (display on), bit 1 `C` = 0 (no
    cursor), bit 0 `B` = 0 (no blink).
-   `0x06` = `0000 0110`: bit 1 `I/D` = 1 (increment), bit 0 `S` = 0 (no
    display shift).

#### 9. `main`

``` c
void main(void) {
    lcd_init();

    lcd_set_cursor(0, 0);
    lcd_print("Hello STC8051!");

    lcd_set_cursor(1, 0);
    lcd_print("SDCC 4-Bit Mode");

    while (1) {
        // main application loop
    }
}
```

Initialise, put the cursor at row 0 column 0, print, move to row 1
column 0, print. "Hello STC8051!" is 14 characters and "SDCC 4-Bit Mode" is
15, so both fit in 16 columns. An embedded program never returns from
`main`, so it ends in an endless loop.

#### Try it in the simulator

1.  Create a project with `LCD.c` as the main file and compile it, as in
    [Project 1](#project-1).
2.  Choose **Virtual HW → LCD display (HD44780) → 2 × 16**. The IDE's
    LCD simulates all eleven interface lines (`E`, `RS`, `R/W` and
    `D0`–`D7`) and offers an **8-bit / 4-bit data transfer** choice; pick
    **4-bit**.
3.  Connect the display's `E`, `RS` and `D4`–`D7` lines to port 2 pins
    P2.1, P2.0 and P2.4–P2.7, exactly as in the wiring table.
4.  Start the simulator and **Run**. If the display stays blank, open the
    **HD44780 log** from the LCD window: it lists every command and
    character the simulated controller received, which shows at once
    whether the wiring or the 4-bit setting differs from what `LCD.c`
    expects. Also check how the panel's `R/W` line is handled, because the
    program never reads the LCD.
5.  Set the simulator **Clock** to your crystal's frequency.

#### Things to try next

-   Print your own text, or a number counting up each second (use the
    Timer 0 example from Project 2 instead of `delay_ms`).
-   Move the wiring to another port: change `LCD_PORT`, and the two
    `__sbit` addresses (port 1 is at `90h`, port 3 at `B0h`).
-   Read the keypad or the four buttons on the board and show the key
    that was pressed.
-   Replace the fixed delays with a busy-flag check by connecting `R/W` to
    a pin.
-   Show the temperature from the DS18B20 footprint on the second line.
