QT += quick quickcontrols2 network multimedia
CONFIG += c++17 link_pkgconfig
CONFIG -= app_bundle

TARGET = xaga-connect
TEMPLATE = app

PKGCONFIG += libavcodec libavutil libswscale

INCLUDEPATH += src

SOURCES += \
    src/main.cpp \
    src/core/adb.cpp \
    src/core/scrcpyserver.cpp \
    src/core/videostream.cpp \
    src/core/audiostream.cpp \
    src/core/controlchannel.cpp \
    src/core/connectionmanager.cpp \
    src/ui/videoitem.cpp

HEADERS += \
    src/core/adb.h \
    src/core/scrcpyserver.h \
    src/core/videostream.h \
    src/core/audiostream.h \
    src/core/controlchannel.h \
    src/core/connectionmanager.h \
    src/core/profiles.h \
    src/ui/videoitem.h

RESOURCES += resources.qrc

QMAKE_CXXFLAGS += -Wall -Wextra -Wno-unused-parameter

unix: LIBS += -lpthread
