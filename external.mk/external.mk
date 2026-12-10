# exo OS - External Buildroot Tree Makefile
# This file is included by Buildroot when using BR2_EXTERNAL

# Include all external package makefiles
include $(sort $(wildcard $(BR2_EXTERNAL_EXO_OS_PATH)/package/*/*.mk))

# Custom targets for exo OS
.PHONY: exo-os-clean

exo-os-clean:
	rm -rf $(BUILD_DIR)/exo-os-*
