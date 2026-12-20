#include "ref_model.h"
#include <string.h>

static int      mode;
static uint32_t gpio_out, gpio_dir, gpio_irq_en, gpio_irq_stat, gpio_in, gpio_in_d;
static uint32_t timer_enable, timer_irq_en, timer_load, timer_count, timer_irq_stat;
static uint32_t uart_enable, uart_loopback, uart_tx_ready, uart_rx_valid;
static uint32_t uart_rxdata, uart_tx_shift, uart_tx_cnt, uart_tx_busy, uart_rx_pin;
static uint32_t ddr_mem[4][16][16];
static uint32_t ddr_busy;
static uint32_t pcie_cmd, pcie_bar0, pcie_tlp_ctrl, pcie_tlp_addr, pcie_tlp_data;
static uint32_t pcie_tlp_rdata, pcie_tlp_status, pcie_bar_mem[64];

static uint32_t merge_strb(uint32_t oldv, uint32_t neuv, uint32_t strb) {
    uint32_t out = oldv;
    if (strb & 0x1u) out = (out & ~0x000000FFu) | (neuv & 0x000000FFu);
    if (strb & 0x2u) out = (out & ~0x0000FF00u) | (neuv & 0x0000FF00u);
    if (strb & 0x4u) out = (out & ~0x00FF0000u) | (neuv & 0x00FF0000u);
    if (strb & 0x8u) out = (out & ~0xFF000000u) | (neuv & 0xFF000000u);
    return out;
}

void ref_reset(void) {
    gpio_out = gpio_dir = gpio_irq_en = gpio_irq_stat = 0;
    gpio_in = gpio_in_d = 0;
    timer_enable = timer_irq_en = timer_load = timer_count = timer_irq_stat = 0;
    uart_enable = uart_loopback = uart_rx_valid = uart_rxdata = 0;
    uart_tx_ready = 1;
    uart_tx_shift = uart_tx_cnt = uart_tx_busy = 0;
    uart_rx_pin = 1;
    ddr_busy = 0;
    memset(ddr_mem, 0, sizeof(ddr_mem));
    pcie_cmd = 0;
    pcie_bar0 = 0x90000000u;
    pcie_tlp_ctrl = pcie_tlp_addr = pcie_tlp_data = 0;
    pcie_tlp_rdata = pcie_tlp_status = 0;
    memset(pcie_bar_mem, 0, sizeof(pcie_bar_mem));
}

void ref_set_mode(int value) { mode = value; }
void ref_set_gpio_in(uint32_t value) { gpio_in = value & 0xFFu; }
void ref_set_uart_rx(uint32_t value) { uart_rx_pin = value & 1u; }

void ref_tick(uint32_t gpio_in_now, uint32_t uart_rx_now) {
    gpio_in = gpio_in_now & 0xFFu;
    uart_rx_pin = uart_rx_now & 1u;

    gpio_irq_stat |= (gpio_in ^ gpio_in_d);
    gpio_in_d = gpio_in;

    if (timer_enable) {
        if (timer_count == 0) {
            timer_irq_stat = 1;
            timer_enable = 0;
        } else {
            timer_count -= 1;
            if (timer_count == 0) {
                timer_irq_stat = 1;
                timer_enable = 0;
            }
        }
    }

    if (uart_tx_busy) {
        if (uart_tx_cnt == 7) {
            uart_tx_busy = 0;
            uart_tx_ready = 1;
            if (uart_loopback) {
                uart_rxdata = uart_tx_shift;
                uart_rx_valid = 1;
            }
        } else {
            uart_tx_cnt += 1;
        }
    } else if (!uart_loopback && uart_enable && uart_rx_pin == 0 && !uart_rx_valid) {
        uart_rxdata = 0xA5;
        uart_rx_valid = 1;
    }
}

static int soc_sel(uint32_t addr) {
    if (addr >= 0x80000000u && addr < 0x90000000u) return 6;
    if ((addr & 0xF0000000u) == 0x90000000u &&
        (addr & 0xFFFFFF00u) == (pcie_bar0 & 0xFFFFFF00u))
        return 7;
    if ((addr >> 16) != 0) return -1;
    if (((addr >> 12) & 0xFu) > 5u) return -1;
    return (int)((addr >> 12) & 0xFu);
}

int ref_write_ok(uint32_t addr) {
    uint32_t a = addr & 0xFFu;
    int sel;
    if (!ref_addr_ok(addr)) return 0;
    if (mode == 5 || (mode == 3 && (soc_sel(addr) == 4 || soc_sel(addr) == 5))) {
        sel = (mode == 5) ? (int)((addr >> 12) & 0xFu) : soc_sel(addr);
        if (sel == 4) return a == 0x04 || a == 0x08;
        if (sel == 5) return a == 0x00 || a == 0x04 || a == 0x08;
    }
    return 1;
}

int ref_addr_ok(uint32_t addr) {
    uint32_t a = addr & 0xFFu;
    int sel;
    if (mode == 4) {
        if ((addr & 0xFFFFF000u) == 0x00003000u)
            return a == 0x00 || a == 0x04;
        return (addr & 0xF0000000u) == 0x80000000u;
    }
    if (mode == 5) {
        if ((addr & 0xFFFFF000u) == 0x00004000u)
            return a == 0x00 || a == 0x04 || a == 0x08;
        if ((addr & 0xFFFFF000u) == 0x00005000u)
            return a <= 0x10 && (a & 3u) == 0;
        return pcie_cmd & 0x2u && ((addr & 0xFFFFFF00u) == (pcie_bar0 & 0xFFFFFF00u));
    }
    if (mode != 3) {
        sel = mode;
    } else {
        sel = soc_sel(addr);
        if (sel < 0) return 0;
        if (sel == 6) return 1;
        if (sel == 7) return (pcie_cmd & 0x2u) != 0;
        if (sel == 3) return a == 0x00 || a == 0x04;
        if (sel == 4) return a == 0x00 || a == 0x04 || a == 0x08;
        if (sel == 5) return a <= 0x10 && (a & 3u) == 0;
        if (sel > 5) return 0;
    }
    if (sel == 0) return a == 0x00 || a == 0x04 || a == 0x08 || a == 0x0C || a == 0x10;
    if (sel == 1 || sel == 2) return a == 0x00 || a == 0x04 || a == 0x08 || a == 0x0C;
    return 0;
}

static void ddr_access(uint32_t addr, uint32_t data, uint32_t strb, int is_write) {
    uint32_t bank = (addr >> 12) & 0x3u;
    uint32_t row  = (addr >> 8) & 0xFu;
    uint32_t col  = (addr >> 2) & 0xFu;
    if (is_write)
        ddr_mem[bank][row][col] = merge_strb(ddr_mem[bank][row][col], data, strb);
}

static void pcie_issue_tlp(void) {
    uint32_t typ = pcie_tlp_ctrl & 0xFu;
    pcie_tlp_status = 1;
    pcie_tlp_rdata = 0;
    if (typ == 0) {
        if ((pcie_tlp_addr & 0xFFu) == 0x00) pcie_tlp_rdata = 0x56781234u;
        else if ((pcie_tlp_addr & 0xFFu) == 0x04) pcie_tlp_rdata = pcie_cmd;
        else if ((pcie_tlp_addr & 0xFFu) == 0x08) pcie_tlp_rdata = pcie_bar0;
        else pcie_tlp_status = 3;
    } else if (typ == 1) {
        if ((pcie_tlp_addr & 0xFFu) == 0x04) pcie_cmd = pcie_tlp_data & 0x2u;
        else if ((pcie_tlp_addr & 0xFFu) == 0x08) pcie_bar0 = pcie_tlp_data & 0xFFFFFF00u;
        else pcie_tlp_status = 3;
    } else if (typ == 2) {
        if (!(pcie_cmd & 0x2u) || (pcie_tlp_addr & 0xFFFFFF00u)) pcie_tlp_status = 3;
        else pcie_tlp_rdata = pcie_bar_mem[(pcie_tlp_addr >> 2) & 63u];
    } else if (typ == 3) {
        if (!(pcie_cmd & 0x2u) || (pcie_tlp_addr & 0xFFFFFF00u)) pcie_tlp_status = 3;
        else pcie_bar_mem[(pcie_tlp_addr >> 2) & 63u] = pcie_tlp_data;
    } else {
        pcie_tlp_status = 3;
    }
}

void ref_write_strb(uint32_t addr, uint32_t data, uint32_t strb) {
    uint32_t a = addr & 0xFFu;
    int sel;
    if (!ref_addr_ok(addr)) return;
    if (mode == 4 || (mode == 3 && soc_sel(addr) == 6)) {
        ddr_access(addr, data, strb, 1);
        return;
    }
    if (mode == 5 || (mode == 3 && (soc_sel(addr) == 4 || soc_sel(addr) == 5 || soc_sel(addr) == 7))) {
        sel = (mode == 5) ? (int)((addr >> 12) & 0xFu) : soc_sel(addr);
        if (mode == 5 && (addr & 0xF0000000u) == 0x90000000u) sel = 7;
        if (sel == 4) {
            if (a == 0x04) pcie_cmd = data & 0x2u;
            else if (a == 0x08) pcie_bar0 = data & 0xFFFFFF00u;
        } else if (sel == 5) {
            if (a == 0x04) pcie_tlp_addr = data;
            else if (a == 0x08) pcie_tlp_data = data;
            else if (a == 0x00) {
                pcie_tlp_ctrl = data;
                if (data & 0x100u) pcie_issue_tlp();
            }
        } else if (sel == 7) {
            pcie_bar_mem[(addr >> 2) & 63u] = merge_strb(pcie_bar_mem[(addr >> 2) & 63u], data, strb);
        }
        return;
    }
    sel = (mode != 3) ? mode : soc_sel(addr);
    if (sel == 0) {
        if (a == 0x00) gpio_out = data & 0xFFu;
        else if (a == 0x08) gpio_dir = data & 0xFFu;
        else if (a == 0x0C) gpio_irq_en = data & 0xFFu;
        else if (a == 0x10) gpio_irq_stat &= ~(data & 0xFFu);
    } else if (sel == 1) {
        if (a == 0x00) {
            timer_enable = data & 1u;
            timer_irq_en = (data >> 1) & 1u;
        } else if (a == 0x04) {
            timer_load = data;
            timer_count = data;
        } else if (a == 0x0C && (data & 1u)) {
            timer_irq_stat = 0;
        }
    } else if (sel == 2) {
        if (a == 0x0C) {
            uart_enable = data & 1u;
            uart_loopback = (data >> 1) & 1u;
        } else if (a == 0x00 && uart_enable && uart_tx_ready) {
            uart_tx_shift = data & 0xFFu;
            uart_tx_busy = 1;
            uart_tx_ready = 0;
            uart_tx_cnt = 0;
        }
    } else if (sel == 3) {
        ddr_busy = 0;
    }
}

void ref_write(uint32_t addr, uint32_t data) {
    ref_write_strb(addr, data, 0xFu);
}

uint32_t ref_read(uint32_t addr) {
    uint32_t a = addr & 0xFFu;
    int sel;
    if (!ref_addr_ok(addr)) return 0;
    if (mode == 4 && (addr & 0xFFFFF000u) == 0x00003000u) {
        if (a == 0x00) return (6u << 8) | (3u << 4) | 3u;
        return 1u;
    }
    if ((mode == 4 && (addr & 0xF0000000u) == 0x80000000u) ||
        (mode == 3 && soc_sel(addr) == 6)) {
        uint32_t bank = (addr >> 12) & 0x3u;
        uint32_t row  = (addr >> 8) & 0xFu;
        uint32_t col  = (addr >> 2) & 0xFu;
        return ddr_mem[bank][row][col];
    }
    if (mode == 5 || (mode == 3 && (soc_sel(addr) == 4 || soc_sel(addr) == 5 || soc_sel(addr) == 7))) {
        sel = (mode == 5) ? (int)((addr >> 12) & 0xFu) : soc_sel(addr);
        if (mode == 5 && (addr & 0xF0000000u) == 0x90000000u) sel = 7;
        if (sel == 4) {
            if (a == 0x00) return 0x56781234u;
            if (a == 0x04) return pcie_cmd;
            return pcie_bar0;
        }
        if (sel == 5) {
            if (a == 0x00) return pcie_tlp_ctrl;
            if (a == 0x04) return pcie_tlp_addr;
            if (a == 0x08) return pcie_tlp_data;
            if (a == 0x0C) return pcie_tlp_rdata;
            return pcie_tlp_status;
        }
        return pcie_bar_mem[(addr >> 2) & 63u];
    }
    sel = (mode != 3) ? mode : soc_sel(addr);
    if (sel == 3) {
        if (a == 0x00) return (6u << 8) | (3u << 4) | 3u;
        return 1u;
    }
    if (sel == 0) {
        if (a == 0x00) return gpio_out;
        if (a == 0x04) return gpio_in;
        if (a == 0x08) return gpio_dir;
        if (a == 0x0C) return gpio_irq_en;
        return gpio_irq_stat;
    }
    if (sel == 1) {
        if (a == 0x00) return (timer_irq_en << 1) | timer_enable;
        if (a == 0x04) return timer_load;
        if (a == 0x08) return timer_count;
        return timer_irq_stat;
    }
    if (sel == 2) {
        if (a == 0x04) {
            return uart_rxdata;
        }
        if (a == 0x08) return (uart_rx_valid << 1) | uart_tx_ready;
        if (a == 0x0C) return (uart_loopback << 1) | uart_enable;
        return 0;
    }
    return 0;
}

int ref_irq_gpio(void) { return (gpio_irq_stat & gpio_irq_en) != 0; }
int ref_irq_timer(void) { return (timer_irq_stat && timer_irq_en) ? 1 : 0; }
int ref_irq_uart(void) { return (uart_rx_valid && uart_enable) ? 1 : 0; }
void ref_note_ddr_cmd(uint32_t cmd, uint32_t bank) { (void)cmd; (void)bank; }
void ref_note_pcie_tlp(uint32_t typ, uint32_t ur) { (void)typ; (void)ur; }
void ref_uart_consume(void) { uart_rx_valid = 0; }
