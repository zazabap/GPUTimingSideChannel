CC ?= gcc
CFLAGS ?= -O2 -Wall -Wextra -std=c11

all: spectre_cache_timing_demo spectre_safe_pipeline_demo

spectre_cache_timing_demo: spectre_cache_timing_demo.c
	$(CC) $(CFLAGS) -o $@ $<

spectre_safe_pipeline_demo: spectre_safe_pipeline_demo.c
	$(CC) $(CFLAGS) -o $@ $<

clean:
	rm -f spectre_cache_timing_demo spectre_safe_pipeline_demo

.PHONY: all clean


