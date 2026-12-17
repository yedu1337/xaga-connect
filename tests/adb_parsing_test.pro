QT = core network
CONFIG += console c++17
CONFIG -= app_bundle
TEMPLATE = app

TARGET = adb_parsing_test

INCLUDEPATH += ../src

SOURCES += \
    adb_parsing_test.cpp \
    ../src/core/adb.cpp

HEADERS += \
    ../src/core/adb.h

LIBS += -lpthread
