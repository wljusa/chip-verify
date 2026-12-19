#include "ref_model.h"

static int      mode;
static uint32_t gpio_out;
static uint32_t gpio_dir;
static uint32_t gpio_irq_en;
static uint32_t gpio_in;
static uint32_t timer_ctrl;
static uint32_t timer_load;
static uint32_t uart_ctrl;
static uint32_t uart_rx;

void ref_reset(void) {
    gpio_out = 0;
    gpio_dir = 0;
    gpio_irq_en = 0;
    gpio_in = 0;
    timer_ctrl = 0;
    timer_load = 0;
    uart_ctrl = 0;
    uart_rx = 0;
}

void ref_set_mode(int value) {
    mode = value;
}

void ref_set_gpio_in(uint32_t value) {
    gpio_in = value & 0xFFu;
}

static int periph_sel(uint32_t addr) {
    if (mode != 3) {
        return mode;
    }
    return (int)((addr >> 12) & 0xFu);
}

int ref_addr_ok(uint32_t addr) {
    uint32_t a = addr & 0xFFu;
    int sel = periph_sel(addr);
    if (mode == 3 && sel > 2) {
        return 0;
    }
    if (sel == 0) {
        return a == 0x00 || a == 0x04 || a == 0x08 || a == 0x0C || a == 0x10;
    }
    return a == 0x00 || a == 0x04 || a == 0x08 || a == 0x0C;
}

void ref_write(uint32_t addr, uint32_t data) {
    uint32_t a = addr & 0xFFu;
    int sel = periph_sel(addr);
    if (!ref_addr_ok(addr)) {
        return;
    }
    if (sel == 0) {
        if (a == 0x00) gpio_out = data & 0xFFu;
        else if (a == 0x08) gpio_dir = data & 0xFFu;
        else if (a == 0x0C) gpio_irq_en = data & 0xFFu;
    } else if (sel == 1) {
        if (a == 0x00) timer_ctrl = data & 0x3u;
        else if (a == 0x04) timer_load = data;
    } else if (sel == 2) {
        if (a == 0x0C) uart_ctrl = data & 0x3u;
        else if (a == 0x00) uart_rx = data & 0xFFu;
    }
}

uint32_t ref_read(uint32_t addr) {
    uint32_t a = addr & 0xFFu;
    int sel = periph_sel(addr);
    if (!ref_addr_ok(addr)) {
        return 0;
    }
    if (sel == 0) {
        if (a == 0x00) return gpio_out;
        if (a == 0x04) return gpio_in;
        if (a == 0x08) return gpio_dir;
        if (a == 0x0C) return gpio_irq_en;
        return 0;
    }
    if (sel == 1) {
        if (a == 0x00) return timer_ctrl;
        if (a == 0x04) return timer_load;
        return 0;
    }
    if (a == 0x04) return uart_rx;
    if (a == 0x0C) return uart_ctrl;
    return 0;
}
