################################################################################
#   Sega Dreamcast Project
#
#   Project name : SDUpdcast
#
#   A KallistiOS Makefile: run it from a KallistiOS shell (environ.sh sourced),
#     make [CONFIG=Debug|Release] [all|run|clean|distclean]
#   or, with DreamSDK, from anywhere:
#     dreamsdk-runner make [CONFIG=Debug|Release] [all|run|clean|distclean]
#   The Visual Studio Code tasks of this project do the latter.
################################################################################

PROJECT_NAME := SDUpdcast

# Build configuration: Debug or Release
CONFIG ?= Debug

BIN_DIR := bin/$(CONFIG)
OBJ_DIR := obj/$(CONFIG)
TARGET  := $(BIN_DIR)/$(PROJECT_NAME).elf

# The program as other programs load it (see README.md)
TARGET_BIN := $(BIN_DIR)/$(PROJECT_NAME).bin

# Source files: all C/C++ files in src/ (recursively)
rwildcard = $(foreach d,$(wildcard $(1:=/*)),$(call rwildcard,$d,$2) $(filter $(subst *,%,$2),$d))
SOURCE_PATTERNS := *.c *.cpp
SOURCES := $(call rwildcard,src,$(SOURCE_PATTERNS))
OBJECTS := $(addprefix $(OBJ_DIR)/,$(addsuffix .o,$(basename $(SOURCES))))
EXTRA_OBJECTS :=

# KallistiOS Ports include directories and libraries
INCLUDES :=
LIBS := -lfatfs -lpng -lz -lppp -lkosutils -lbz2

# Compiler flags
CFLAGS := -Wall
ifeq ($(CONFIG),Debug)
  CFLAGS += -O0 -g -Wa,-g -Wl,-g -DDEBUG
else ifeq ($(CONFIG),Release)
  CFLAGS += -O2 -DRELEASE -DNDEBUG -DDBGLOG_DISABLED
else
  $(error Unknown CONFIG "$(CONFIG)", please use Debug or Release)
endif
CFLAGS += $(INCLUDES)
CXXFLAGS := $(CFLAGS)
DEPFLAGS = -MMD -MP -MF $(@:.o=.d)

# Embedded resources (romdisk): files in the "romdisk" directory are
# available in the program through the /rd mount point.
ROMDISK_DIR   := romdisk
ROMDISK_IMAGE := $(OBJ_DIR)/romdisk.img
ROMDISK_OBJ   := $(OBJ_DIR)/romdisk.o
EXTRA_OBJECTS += $(ROMDISK_OBJ)

# The font (wfont.bin), embedded as the symbol "wfont"
WFONT_OBJ := $(OBJ_DIR)/wfont.o
EXTRA_OBJECTS += $(WFONT_OBJ)

.PHONY: all clean distclean run

all: $(TARGET_BIN)

$(TARGET): $(OBJECTS) $(EXTRA_OBJECTS)
	@mkdir -p $(@D)
	kos-c++ $(CFLAGS) -o $@ $(OBJECTS) $(EXTRA_OBJECTS) $(LIBS)

$(TARGET_BIN): $(TARGET)
	kos-objcopy -O binary $< $@

$(OBJ_DIR)/%.o: %.c
	@mkdir -p $(@D)
	kos-cc $(CFLAGS) $(DEPFLAGS) -c $< -o $@

$(OBJ_DIR)/%.o: %.cpp
	@mkdir -p $(@D)
	kos-c++ $(CXXFLAGS) $(DEPFLAGS) -c $< -o $@

# The romdisk, made as KallistiOS's own Makefile.rules makes it (its
# libromdiskbase mounts it at start-up)
$(ROMDISK_IMAGE): $(ROMDISK_DIR) $(call rwildcard,$(ROMDISK_DIR),*)
	@mkdir -p $(@D)
	$(KOS_GENROMFS) -f $@ -d $(ROMDISK_DIR) -v -x .gitignore -x .DS_Store -x Thumbs.db

$(ROMDISK_OBJ): $(ROMDISK_IMAGE)
	$(KOS_BASE)/utils/bin2c/bin2c $< $(@:.o=_tmp.c) romdisk
	kos-cc -o $(@:.o=_tmp.o) -c $(@:.o=_tmp.c)
	$(KOS_CC) -o $@ -r $(@:.o=_tmp.o) $(KOS_LIB_PATHS) -Wl,--whole-archive -lromdiskbase -nostdlib
	rm $(@:.o=_tmp.c) $(@:.o=_tmp.o)

$(WFONT_OBJ): wfont.bin
	@mkdir -p $(@D)
	$(KOS_BASE)/utils/bin2o/bin2o $< wfont $@

# Send the program to the Dreamcast and run it (KOS_LOADER: environ.sh's)
run: all
	$(KOS_LOADER) $(TARGET)

clean:
	rm -rf $(BIN_DIR) $(OBJ_DIR)

distclean:
	rm -rf bin obj

-include $(OBJECTS:.o=.d)
