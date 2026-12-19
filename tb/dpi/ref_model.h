#ifndef REF_MODEL_H
#define REF_MODEL_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* mode: 0=gpio, 1=timer, 2=uart, 3=soc */
void     ref_reset(void);
void     ref_set_mode(int mode);
void     ref_set_gpio_in(uint32_t value);
void     ref_write(uint32_t addr, uint32_t data);
uint32_t ref_read(uint32_t addr);
int      ref_addr_ok(uint32_t addr);

#ifdef __cplusplus
}
#endif

#endif
