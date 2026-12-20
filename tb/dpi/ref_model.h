#ifndef REF_MODEL_H
#define REF_MODEL_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* mode: 0=gpio, 1=timer, 2=uart, 3=soc, 4=ddr, 5=pcie */
void     ref_reset(void);
void     ref_set_mode(int mode);
void     ref_set_gpio_in(uint32_t value);
void     ref_set_uart_rx(uint32_t value);
void     ref_tick(uint32_t gpio_in, uint32_t uart_rx);
void     ref_write(uint32_t addr, uint32_t data);
void     ref_write_strb(uint32_t addr, uint32_t data, uint32_t strb);
uint32_t ref_read(uint32_t addr);
int      ref_addr_ok(uint32_t addr);
int      ref_write_ok(uint32_t addr);
int      ref_irq_gpio(void);
int      ref_irq_timer(void);
int      ref_irq_uart(void);
void     ref_note_ddr_cmd(uint32_t cmd, uint32_t bank);
void     ref_note_pcie_tlp(uint32_t typ, uint32_t ur);
void     ref_uart_consume(void);

#ifdef __cplusplus
}
#endif

#endif
