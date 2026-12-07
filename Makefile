export THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:latest:15.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = ClockCraft
ClockCraft_FILES = Tweak.x
ClockCraft_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
