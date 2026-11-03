################################################################################
#      This file is part of OpenELEC - http://www.openelec.tv
#      Copyright (C) 2009-2012 Stephan Raue (stephan@openelec.tv)
#
#  This Program is free software; you can redistribute it and/or modify
#  it under the terms of the GNU General Public License as published by
#  the Free Software Foundation; either version 2, or (at your option)
#  any later version.
#
#  This Program is distributed in the hope that it will be useful,
#  but WITHOUT ANY WARRANTY; without even the implied warranty of
#  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
#  GNU General Public License for more details.
#
#  You should have received a copy of the GNU General Public License
#  along with OpenELEC.tv; see the file COPYING.  If not, write to
#  the Free Software Foundation, 51 Franklin Street, Suite 500, Boston, MA 02110, USA.
#  http://www.gnu.org/copyleft/gpl.html
################################################################################

PKG_NAME="yabause"
PKG_VERSION="65f2a61239d177b62f72e22a1f2bae38f44fd328"
PKG_REV="1"
PKG_ARCH="any"
PKG_LICENSE="GPLv2"
PKG_SITE="https://github.com/zhangmq/yabause"
PKG_URL="${PKG_SITE}.git"
PKG_DEPENDS_TARGET="toolchain ${OPENGLES}"
PKG_PRIORITY="optional"
PKG_SECTION="libretro"
PKG_SHORTDESC="Port of Yabause to libretro."
PKG_LONGDESC="Port of Yabause to libretro."
PKG_TOOLCHAIN="make"
GET_HANDLER_SUPPORT="git"

make_target() {
  cd ${PKG_BUILD}/yabause/src/libretro
  
  # Strip out hardcoded 32-bit ARM flags incompatible with 64-bit aarch64
  sed -i 's/-marm//g' Makefile
  sed -i 's/-mfpu=neon//g' Makefile
  sed -i 's/-mfloat-abi=hard//g' Makefile
  
  # FORCE JAPAN REGION IN LIBRETRO.C BEFORE COMPILING (THE FIX)
  #sed -i 's/static int stv_favorite_region = STV_REGION_EU;/static int stv_favorite_region = STV_REGION_JP;/g' libretro.c
  
  # Fix the unused-function warning error in sh2core.h
  sed -i 's/static void SH2BreakNow/static void __attribute__((unused)) SH2BreakNow/g' ../sh2core.h

  # Fix the unused variable prepc warning error in DynarecSh2.cpp
  sed -i 's/u32 prepc = m_pDynaSh2->SysReg\[3\];/\/\/ u32 prepc = m_pDynaSh2->SysReg[3];/g' ../sh2_dynarec_devmiyax/DynarecSh2.cpp
  
  # Remove the missing desktop OpenGL (-lGL) link dependency from the Makefile
  sed -i 's/-lGL\b//g' Makefile
  
  # Build using platform=arm64 for S905X4 aarch64 (Async renderer is now default via core options)
  make HAVE_SSE=0 platform=arm64 DYNAREC_DEVMIYAX=0

  # Rename the compiled output from yabasanshiro to yabause
  if [ -f yabasanshiro_libretro.so ]; then
    mv yabasanshiro_libretro.so yabause_libretro.so
  fi
  if [ -f yabasanshiro_libretro.info ]; then
    mv yabasanshiro_libretro.info yabause_libretro.info
  fi
}

makeinstall_target() {
  mkdir -p ${INSTALL}/usr/lib/libretro
  cp ${PKG_BUILD}/yabause/src/libretro/yabause_libretro.so ${INSTALL}/usr/lib/libretro/
  if [ -f ${PKG_BUILD}/yabause/src/libretro/yabause_libretro.info ]; then
    cp ${PKG_BUILD}/yabause/src/libretro/yabause_libretro.info ${INSTALL}/usr/lib/libretro/
  fi
}