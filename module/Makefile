obj-m += snd-acp-config.o
snd-acp-config-objs := sound/soc/amd/acp-config.o

obj-m += snd-acp-legacy-mach.o
snd-acp-legacy-mach-objs := sound/soc/amd/acp/acp-legacy-mach.o \
                             sound/soc/amd/acp/acp3x-es83xx/acp3x-es83xx.o

KDIR ?= /lib/modules/$(shell uname -r)/build

all:
	$(MAKE) -C $(KDIR) M=$(CURDIR) modules

clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean
