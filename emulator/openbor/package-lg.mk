# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2019-present Shanti Gilbert (https://github.com/shantigilbert)

PKG_NAME="openbor"
#PKG_VERSION="18.1.2024 / 08d79c23dc29f6e788d41aa76d828ee553344337"
PKG_VERSION="ba1eb4f62cec7b4526bf2821e2681ad1c37df145"
#PKG_SHA256="5857160fa876556cd744bcd03eadc99e00acab64"
PKG_ARCH="any"
PKG_SITE="https://github.com/DCurrent/openbor"
PKG_URL="${PKG_SITE}/archive/${PKG_VERSION}.tar.gz"
PKG_DEPENDS_TARGET="toolchain SDL2 libogg libvorbisidec libvpx libpng openborff"
PKG_SHORTDESC="OpenBOR is the ultimate 2D side scrolling engine for beat em' ups, shooters, and more! "
PKG_LONGDESC="OpenBOR is the ultimate 2D side scrolling engine for beat em' ups, shooters, and more! "
PKG_TOOLCHAIN="make"

if [ "${DEVICE}" == "OdroidGoAdvance" ] || [ "${DEVICE}" == "GameForce" ]; then
PKG_PATCH_DIRS="OdroidGoAdvance"
fi


if [[ "${ARCH}" == "arm" ]]; then
	PKG_PATCH_DIRS="${ARCH}"
else
	PKG_PATCH_DIRS="emuelec-aarch64"
fi


pre_configure_target() {
  PKG_MAKE_OPTS_TARGET="BUILD_LINUX_${ARCH}=1 \
                        -C ${PKG_BUILD}/engine \
                        SDKPATH="${SYSROOT_PREFIX}"
                        PREFIX=${TARGET_NAME}"
}

pre_make_target() {
  cd ${PKG_BUILD}/engine
  # Generate version info
  chmod +x ./version.sh
  ./version.sh
}

make_target() {
  cd ${PKG_BUILD}/engine
  
  # 1. Neutralize x86 filter files
  echo "/* Stubbed */" > source/gfxlib/2xSaI.c
  echo "/* Stubbed */" > source/gfxlib/scale2x.c

  # 2. UPDATED COLOR MASK STUB
  # Added AlphaMask32 and explicit Blue/Red channel separation for BGRA
  cat <<EOF > source/gfxlib/fix_links.c
unsigned int GfxRedBlueMask = 0xFF00FF;
unsigned int GfxGreenMask = 0x00FF00;
unsigned int GfxColorMask = 0xFFFFFF;
unsigned int GfxQColorMask = 0xFEFEFE;
unsigned int GfxRedMask = 0x00FF0000;  
unsigned int GfxBlueMask = 0x000000FF; 
unsigned int GfxGreenMask32 = 0x0000FF00;
unsigned int GfxAlphaMask32 = 0xFF000000;
int GetMMX() { return 0; }
void Init_Gfx() {}
void Term_Gfx() {}
void _Hq2x16MMX() {}
void _2xSaImmx() {}
void _BilinearMMX() {}
void _2xSaI() {}
void Super2xSaI() {}
void SuperEagle() {}
void AdMame2x() {}
void _2xSaI32() {}
void Super2xSaI32() {}
void SuperEagle32() {}
void AdMame2x32() {}
void _2xSaI_Software() {}
void Super2xSaI_Software() {}
void SuperEagle_Software() {}
void AdMame2x_Software() {}
EOF
  ${CC} ${CFLAGS} -fcommon -c source/gfxlib/fix_links.c -o source/gfxlib/fix_links.o

  # 3. PATCH THE "SHIFTING RECTANGLE" (Critical Step)
  # This forces the engine to use standard C-based blitting instead of 
  # memory-aliased jumps that cause the shifting mask on 64-bit.
  sed -i 's/bpp == 16/bpp == 32/g' source/gfxlib/gfx.c
  sed -i 's/lineptr += (pitch >> 1)/lineptr += (pitch >> 2)/g' source/gfxlib/gfx.c

  # 4. Create placeholder objects for linker
  echo "void stub1() {}" | ${CC} -x c -c - -o source/gfxlib/2xSaImmx.o
  echo "void stub2() {}" | ${CC} -x c -c - -o source/gfxlib/bilinearmmx.o
  echo "void stub3() {}" | ${CC} -x c -c - -o source/gfxlib/hq2x16mmx.o

  # 5. Compatibility Sed Commands
  sed -i 's/-m32//g' Makefile
  sed -i 's/-Werror//g' Makefile
  sed -i 's/inline //g' source/gamelib/transform.h
  sed -i 's/inline //g' source/scriptlib/Interpreter.h
  sed -i 's/inline //g' source/scriptlib/ScriptVariant.h

  # 6. Force GLES and HW Path
  sed -i 's/BUILD_GLES=0/BUILD_GLES=1/g' Makefile
  sed -i 's/BUILD_GL=0/BUILD_GL=1/g' Makefile
  sed -i 's/video_set_mode(windowConfig)/video_set_mode(windowConfig); video_set_hw(1)/g' sdl/video.c

  # 7. Set custom PAK path
  sed -i 's|#define\t\tPAK_DIR\t\t"Paks"|#define\t\tPAK_DIR\t\t"/storage/roms/openbor"|g' source/gamelib/packfile.h

  # 8. Execute Build
  export CFLAGS="${CFLAGS} -fcommon -Wno-error -Wno-stringop-truncation -Wno-stringop-overflow -DUSE_GLES -DGL_GLEXT_PROTOTYPES"
  
  make ${PKG_MAKE_OPTS_TARGET} \
       CC="${CC}" \
       CXX="${CXX}" \
       STRIP="true" \
       YASM="echo" \
       BUILD_LINUX=1 \
       BUILD_GLES=1 \
       NO_MMX=1 \
       NO_X86_ASM=1 \
       LIBRARIES="-lSDL2 -lSDL2_gfx -lGLESv2 -lEGL -lvorbisidec -logg -lpng -lz -lvpx source/gfxlib/fix_links.o"
}

makeinstall_target() {
  # 1. Create the destination directory first
  mkdir -p ${INSTALL}/usr/bin

  # 2. Install the main binary
  # We check for both possible names to be safe
  if [ -f "${PKG_BUILD}/engine/OpenBOR.elf" ]; then
    install -m 0755 ${PKG_BUILD}/engine/OpenBOR.elf ${INSTALL}/usr/bin/openbor
  elif [ -f "${PKG_BUILD}/engine/OpenBOR" ]; then
    install -m 0755 ${PKG_BUILD}/engine/OpenBOR ${INSTALL}/usr/bin/openbor
  fi

  # 3. Handle the helper script
  if [ ! -f "${PKG_BUILD}/openbor.sh" ]; then
    echo "#!/bin/sh" > ${INSTALL}/usr/bin/openbor.sh
    echo "openbor \"\$@\"" >> ${INSTALL}/usr/bin/openbor.sh
    chmod +x ${INSTALL}/usr/bin/openbor.sh
  else
    install -m 0755 ${PKG_BUILD}/openbor.sh ${INSTALL}/usr/bin/openbor.sh
  fi
}
