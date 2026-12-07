# ================================================================
# Makefile for libds5_native — DualSense GDNative Plugin
# ================================================================
# Targets:
#   make windows   — cross-compile 64-bit Windows DLL (via mingw-w64)
#   make macos     — compile macOS dylib (for local testing)
#   make linux     — compile Linux .so (Steam Deck / X11)
#   make clean
# ================================================================

# ---- Paths ----
GODOT_HEADERS = ../godot_headers
HIDAPI_DIR    = hidapi
SRC_DIR       = src
BUILD_DIR     = build

# ---- Sources ----
SRC_C   = $(SRC_DIR)/ds5_native.c
WIN_HAPTICS_CPP = $(SRC_DIR)/ds5_haptics_win.cpp
HID_C   = $(HIDAPI_DIR)/windows/hid.c
SRCS    = $(SRC_C) $(HID_C)
LINUX_SRCS = $(SRC_C) $(HIDAPI_DIR)/linux/hid.c

# ---- Windows (cross-compile via mingw-w64) ----
WIN_CC       = x86_64-w64-mingw32-gcc
WIN_CXX      = x86_64-w64-mingw32-g++
WIN_CFLAGS   = -O2 -Wall -std=c11 \
               -D_WIN32 -D_WIN32_WINNT=0x0601 \
               -DGDN_EXPORT="__declspec(dllexport)" \
               -I$(GODOT_HEADERS) -I$(HIDAPI_DIR)/hidapi
WIN_CXXFLAGS = -O2 -Wall -std=c++17 \
               -D_WIN32 -D_WIN32_WINNT=0x0601
WIN_LDFLAGS  = -shared -static-libgcc -static-libstdc++ \
		       -lhid -lsetupapi -lwinmm -ldinput8 -ldxguid -lole32 -luuid -lksuser -lcfgmgr32
WIN_TARGET   = $(BUILD_DIR)/libds5_native.dll
WIN_NATIVE_OBJ = $(BUILD_DIR)/ds5_native.win.o
WIN_HID_OBJ = $(BUILD_DIR)/hid.win.o
WIN_HAPTICS_OBJ = $(BUILD_DIR)/ds5_haptics_win.o

windows: $(BUILD_DIR)
	$(WIN_CC) $(WIN_CFLAGS) -c $(SRC_C) -o $(WIN_NATIVE_OBJ)
	$(WIN_CC) $(WIN_CFLAGS) -c $(HID_C) -o $(WIN_HID_OBJ)
	$(WIN_CXX) $(WIN_CXXFLAGS) -c $(WIN_HAPTICS_CPP) -o $(WIN_HAPTICS_OBJ)
	$(WIN_CXX) $(WIN_NATIVE_OBJ) $(WIN_HID_OBJ) $(WIN_HAPTICS_OBJ) -o $(WIN_TARGET) $(WIN_LDFLAGS)
	@echo "=== Windows DLL built: $(WIN_TARGET) ==="

# ---- macOS (Universal arm64 + x86_64, self-contained hidapi + CoreAudio 4ch) ----
MAC_CC       = clang
MAC_CXX      = clang++
MACOSX_DEPLOYMENT_TARGET ?= 11.0
MAC_ARCHS    = -arch arm64 -arch x86_64
MAC_CFLAGS   = -O2 -Wall -std=c11 -fPIC $(MAC_ARCHS) \
               -mmacosx-version-min=$(MACOSX_DEPLOYMENT_TARGET) \
               -DGDN_EXPORT="__attribute__((visibility(\"default\")))" \
               -I$(GODOT_HEADERS) -I$(HIDAPI_DIR)/hidapi -I$(HIDAPI_DIR)/mac
MAC_CXXFLAGS = -O2 -Wall -std=c++14 -ObjC++ -fobjc-arc -fPIC $(MAC_ARCHS) \
               -mmacosx-version-min=$(MACOSX_DEPLOYMENT_TARGET)
MAC_HAPTICS_MM  = $(SRC_DIR)/ds5_haptics_mac.mm
MAC_HID_C       = $(HIDAPI_DIR)/mac/hid.c
MAC_NATIVE_OBJ  = $(BUILD_DIR)/ds5_native.mac.o
MAC_HID_OBJ     = $(BUILD_DIR)/hid.mac.o
MAC_HAPTICS_OBJ = $(BUILD_DIR)/ds5_haptics_mac.o
MAC_LDFLAGS  = -shared $(MAC_ARCHS) -Wl,-install_name,@rpath/libds5_native.dylib \
               -mmacosx-version-min=$(MACOSX_DEPLOYMENT_TARGET) \
               -framework Foundation -framework IOKit -framework CoreFoundation \
               -framework CoreAudio -framework AudioToolbox -framework AudioUnit \
               -lc++ -lpthread
MAC_TARGET   = $(BUILD_DIR)/libds5_native.dylib

macos: $(BUILD_DIR)
	$(MAC_CC) $(MAC_CFLAGS) -c $(SRC_C) -o $(MAC_NATIVE_OBJ)
	$(MAC_CC) $(MAC_CFLAGS) -c $(MAC_HID_C) -o $(MAC_HID_OBJ)
	$(MAC_CXX) $(MAC_CXXFLAGS) -c $(MAC_HAPTICS_MM) -o $(MAC_HAPTICS_OBJ)
	$(MAC_CXX) $(MAC_NATIVE_OBJ) $(MAC_HID_OBJ) $(MAC_HAPTICS_OBJ) -o $(MAC_TARGET) $(MAC_LDFLAGS)
	@echo "=== macOS Universal dylib built: $(MAC_TARGET) ==="

# ---- Linux (native, for Steam Deck / desktop Linux) ----
LINUX_CC       = gcc
LINUX_CFLAGS   = -O2 -Wall -std=c11 -fPIC -D_GNU_SOURCE \
	               -DGDN_EXPORT="__attribute__((visibility(\"default\")))" \
	               -I$(GODOT_HEADERS) -I$(HIDAPI_DIR)/hidapi
LINUX_LDFLAGS  = -shared -lasound -ludev -lpthread
LINUX_TARGET   = $(BUILD_DIR)/libds5_native.so

linux: $(BUILD_DIR)
	$(LINUX_CC) $(LINUX_CFLAGS) $(LINUX_SRCS) -o $(LINUX_TARGET) $(LINUX_LDFLAGS)
	@echo "=== Linux .so built: $(LINUX_TARGET) ==="

# ---- Directories ----
$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# ---- Clean ----
clean:
	rm -rf $(BUILD_DIR)/*.dll $(BUILD_DIR)/*.dylib $(BUILD_DIR)/*.so $(BUILD_DIR)/*.o
	@echo "=== Cleaned ==="

audit:
	./audit_dependencies.sh

.PHONY: windows macos linux clean audit
