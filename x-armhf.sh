#!/bin/bash
### One stop script to cross-compile a ARM binary version of Ardour
### and dependencies from scratch and bundle it.
##
## It is intended to run in a pristine chroot or VM of a minimal
## 64bit debian/stretch build-host.
##
### Quick Start ###############################################################
### one-time cowbuilder/pbuilder setup on the build-host:
##
## sudo apt-get install cowbuilder util-linux
## sudo mkdir -p /var/cache/pbuilder/stretch-amd64/aptcache
##
## sudo cowbuilder --create \
##     --basepath /var/cache/pbuilder/stretch-amd64/base.cow \
##     --distribution stretch \
##     --debootstrapopts --arch --debootstrapopts amd64
##
### 'interactive build'
##
## sudo cowbuilder --login --bindmounts "/var/tmp /home" \
##     --basepath /var/cache/pbuilder/stretch-amd64/base.cow
##
### now, inside cowbuilder (/var/tmp/ is shared with host, see bindmounts)
##
##  /var/tmp/x-armhf.sh  ## THIS script
##
###############################################################################

: ${XARCH=armhf} # or armel

: ${MAKEFLAGS=-j4}
: ${STACKCFLAGS="-O2 -g"}

: ${NOSTACK=}   # set to skip building the build-stack

: ${SRCDIR=/var/tmp/winsrc}  # source-code tgz cache
: ${TMPDIR=/var/tmp}         # package is built (and zipped) here.

: ${ROOT=/home/ardour} # everything happens below here:
                       # src, build and stack-install are
                       # in a subdir. e.g. $ROOT/linux-armhf/**

###############################################################################
### HERE BE DRAGONS ###########################################################
###############################################################################

if [ "$(id -u)" != "0" -a -z "$SUDO" ]; then
	echo "This script must be run as root in pbuilder" 1>&2
	echo "e.g sudo DIST=stretch cowbuilder --bindmounts /var/tmp --execute $0"
	exit 1
fi

###############################################################################
set -e

SUFFIX=
if test "$DIST" = "jessie"; then
	echo "Target: ARM Hard Float (armhf) gcc4/jessie"
	XPREFIX=arm-linux-gnueabihf
	WARCH=armhf
	SUFFIX=-jessie
	DEBIANPKGS="g++-arm-linux-gnueabihf"
	echo "deb http://emdebian.org/tools/debian/ jessie main" > /etc/apt/sources.list.d/crosstools.list
elif test "$XARCH" = "armhf"; then
	echo "Target: ARM Hard Float (armhf)"
	XPREFIX=arm-linux-gnueabihf
	WARCH=armhf
	DEBIANPKGS="g++-arm-linux-gnueabihf"
else
	echo "Target: ARM (armel)"
	XPREFIX=arm-linux-gnueabi
	WARCH=armel
	DEBIANPKGS="g++-arm-linux-gnueabi"
fi

if test "$DIST" = "jessie"; then
	apt-key add - << EOF
-----BEGIN PGP PUBLIC KEY BLOCK-----
Version: GnuPG v1.4.12 (GNU/Linux)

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
V2JyGQ==
=q84g
-----END PGP PUBLIC KEY BLOCK-----
EOF
fi

: ${BUILDROOT=${ROOT}/linux-$WARCH$SUFFIX}
: ${PREFIX=${BUILDROOT}/stack}
: ${BUILDD=${BUILDROOT}/build}

dpkg --add-architecture $WARCH
apt-get update
apt-get -y autoremove
apt-get -y install build-essential \
	crossbuild-essential-$WARCH \
	${DEBIANPKGS} \
	git autoconf automake libtool pkg-config \
	curl unzip ed yasm cmake ca-certificates \
	subversion ocaml-nox gperf coreutils

apt-get -y install libc6-dev:$WARCH \
	libx11-dev:$WARCH libxext-dev:$WARCH libxrender-dev:$WARCH libx11-xcb-dev:$WARCH \
	libxcb-xkb-dev:$WARCH libxcb-render0-dev:$WARCH libxcb-shm0-dev:$WARCH

#fixup ccache for now
if test -d /usr/lib/ccache -a -f /usr/bin/ccache; then
	export PATH="/usr/lib/ccache:${PATH}"
	cd /usr/lib/ccache
	test -L ${XPREFIX}-gcc || ln -s ../../bin/ccache ${XPREFIX}-gcc
	test -L ${XPREFIX}-g++ || ln -s ../../bin/ccache ${XPREFIX}-g++
fi

###############################################################################

mkdir -p ${SRCDIR}
mkdir -p ${PREFIX}
mkdir -p ${BUILDD}

unset PKG_CONFIG_PATH
export XPREFIX
export PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig:/usr/lib/${XPREFIX}/pkgconfig
export PREFIX
export SRCDIR


export PKG_CONFIG=/usr/bin/pkg-config
#if test -n "$(which ${XPREFIX}-pkg-config)"; then
#	export PKG_CONFIG=`which ${XPREFIX}-pkg-config`
#fi

function download {
echo "--- Downloading.. $2"
test -f "${SRCDIR}/${1}" || curl -k -L -o "${SRCDIR}/${1}" $2
}

function src {
download "${1}${4}.${2}" $3
cd ${BUILDD}
rm -rf $1
tar xf "${SRCDIR}/${1}${4}.${2}"
cd $1
}

function svnco {
SVNURL=$1
SVNDIR=$2
shift
shift
cd ${BUILDD}
rm -rf $SVNDIR
svn co -q $@ $SVNURL $SVNDIR
cd $SVNDIR
}

function autoconfconf {
set -e
echo "======= $(pwd) ======="
#CPPFLAGS="-I${PREFIX}/include -DDEBUG$CPPFLAGS" \
	CPPFLAGS="-I${PREFIX}/include$CPPFLAGS" \
	CFLAGS="-I${PREFIX}/include ${STACKCFLAGS} $CFLAGS" \
	CXXFLAGS="-I${PREFIX}/include ${STACKCFLAGS} $CXXFLAGS" \
	LDFLAGS="-L${PREFIX}/lib $LDFLAGS" \
	./configure --host=${XPREFIX} --build=x86_64-linux \
	--prefix=$PREFIX $@
}

function autoconfbuild {
set -e
autoconfconf $@
make $MAKEFLAGS && make install
}

function wafbuild {
set -e
echo "======= $(pwd) ======="
	CC=${XPREFIX}-gcc \
	CXX=${XPREFIX}-g++ \
	CPP=${XPREFIX}-cpp \
	AR=${XPREFIX}-ar \
	LD=${XPREFIX}-ld \
	NM=${XPREFIX}-nm \
	AS=${XPREFIX}-as \
	STRIP=${XPREFIX}-strip \
	RANLIB=${XPREFIX}-ranlib \
	DLLTOOL=${XPREFIX}-dlltool \
	CPPFLAGS="-I${PREFIX}/include$CPPFLAGS" \
	CFLAGS="-I${PREFIX}/include ${STACKCFLAGS} $CFLAGS" \
	CXXFLAGS="-I${PREFIX}/include ${STACKCFLAGS} $CXXFLAGS" \
	LDFLAGS="-L${PREFIX}/lib $LDFLAGS" \
	./waf configure --prefix=$PREFIX $@ \
	&& ./waf && ./waf install
}

################################################################################
if test -z "$NOSTACK"; then
################################################################################

rm -rf ${PREFIX}
rm -rf ${BUILDD}

mkdir -p ${PREFIX}
mkdir -p ${BUILDD}

src xz-5.2.2 tar.bz2 http://tukaani.org/xz/xz-5.2.2.tar.bz2
autoconfbuild

src zlib-1.2.7 tar.gz ftp://ftp.simplesystems.org/pub/libpng/png/src/history/zlib/zlib-1.2.7.tar.gz
CHOST=${XPREFIX} ./configure --prefix=$PREFIX
make
make install

src termcap-1.3.1 tar.gz http://ftpmirror.gnu.org/termcap/termcap-1.3.1.tar.gz
MAKEFLAGS="CFLAGS=-fPIC CC=${XPREFIX}-gcc AR=${XPREFIX}-ar RANLIB=${XPREFIX}-ranlib" autoconfconf
make install CC=${XPREFIX}-gcc AR=${XPREFIX}-ar RANLIB=${XPREFIX}-ranlib

src readline-6.3 tar.gz http://ftpmirror.gnu.org/readline/readline-6.3.tar.gz
MAKEFLAGS="SHLIB_LIBS=-ltermcap" \
bash_cv_wcwidth_broken=yes \
autoconfbuild

src tiff-4.0.3 tar.gz http://download.osgeo.org/libtiff/old/tiff-4.0.3.tar.gz
autoconfbuild

download jpegsrc.v9a.tar.gz http://www.ijg.org/files/jpegsrc.v9a.tar.gz
cd ${BUILDD}
rm -rf jpeg-9a
tar xzf ${SRCDIR}/jpegsrc.v9a.tar.gz
cd jpeg-9a
autoconfbuild

src libogg-1.3.2 tar.gz http://downloads.xiph.org/releases/ogg/libogg-1.3.2.tar.gz
autoconfbuild

src libvorbis-1.3.4 tar.gz http://downloads.xiph.org/releases/vorbis/libvorbis-1.3.4.tar.gz
autoconfbuild --disable-examples --with-ogg=${PREFIX}

src flac-1.3.2 tar.xz http://downloads.xiph.org/releases/flac/flac-1.3.2.tar.xz
ed Makefile.in << EOF
%s/examples / /
wq
EOF
autoconfbuild

src libsndfile-1.0.27 tar.gz http://www.mega-nerd.com/libsndfile/files/libsndfile-1.0.27.tar.gz
sed -i 's/12292/24584/' src/common.h
ed Makefile.in << EOF
%s/ examples regtest tests programs//
wq
EOF
LDFLAGS="-lFLAC -lvorbis -logg" \
autoconfbuild
ed $PREFIX/lib/pkgconfig/sndfile.pc << EOF
%s/ -lsndfile/ -lsndfile -lvorbis -lvorbisenc -lFLAC -logg/
wq
EOF

src libsamplerate-0.1.8 tar.gz http://www.mega-nerd.com/SRC/libsamplerate-0.1.8.tar.gz
ed Makefile.in << EOF
%s/ examples tests//
wq
EOF
autoconfbuild

src expat-2.1.0 tar.gz http://prdownloads.sourceforge.net/expat/expat-2.1.0.tar.gz
autoconfbuild

src libiconv-1.14 tar.gz ftp://ftp.gnu.org/gnu/libiconv/libiconv-1.14.tar.gz
patch -p1 << EOF
--- a/srclib/stdio.in.h 2011-08-07 16:42:06.000000000 +0300
+++ b/srclib/stdio.in.h 2013-01-10 15:53:03.000000000 +0200
@@ -695,7 +695,9 @@
 /* It is very rare that the developer ever has full control of stdin,
    so any use of gets warrants an unconditional warning.  Assume it is
    always declared, since it is required by C89.  */
-_GL_WARN_ON_USE (gets, "gets is a security hole - use fgets instead");
+#if defined(__GLIBC__) && !defined(__UCLIBC__) && !__GLIBC_PREREQ(2, 16)
+ _GL_WARN_ON_USE (gets, "gets is a security hole - use fgets instead");
+#endif
 #endif
EOF
gl_cv_cc_visibility=no \
autoconfbuild --with-included-gettext --with-libiconv-prefix=$PREFIX

src libxml2-2.9.2 tar.gz ftp://xmlsoft.org/libxslt/libxml2-2.9.2.tar.gz
CFLAGS=" -O0" CXXFLAGS=" -O0" \
autoconfbuild --with-threads=no --with-zlib=$PREFIX --without-python

src gettext-0.19.3 tar.gz http://ftp.gnu.org/pub/gnu/gettext/gettext-0.19.3.tar.gz
autoconfbuild

src libxslt-1.1.28 tar.gz ftp://xmlsoft.org/libxslt/libxslt-1.1.28.tar.gz
autoconfbuild --without-python --with-libxml-prefix=$PREFIX

src libpng-1.6.34 tar.xz https://downloads.sourceforge.net/project/libpng/libpng16/1.6.34/libpng-1.6.34.tar.xz
autoconfbuild

src freetype-2.9 tar.gz http://download.savannah.gnu.org/releases/freetype/freetype-2.9.tar.gz
autoconfbuild -with-harfbuzz=no

src util-linux-2.21 tar.xz http://www.kernel.org/pub/linux/utils/util-linux/v2.21/util-linux-2.21.tar.xz
scanf_cv_alloc_modifier=as autoconfconf --enable-shared --disable-most-builds --without-ncurses --enable-libuuid
cd libuuid && make && make install

src fontconfig-2.13.0 tar.bz2 http://www.freedesktop.org/software/fontconfig/release/fontconfig-2.13.0.tar.bz2
ed Makefile.in << EOF
%s/po-conf test /po-conf /
wq
EOF
autoconfbuild --enable-libxml2

src libarchive-3.2.1 tar.gz http://www.libarchive.org/downloads/libarchive-3.2.1.tar.gz
autoconfbuild --disable-bsdtar --disable-bsdcat --disable-bsdcpio --without-openssl

src pixman-0.34.0 tar.gz http://cgit.freedesktop.org/pixman/snapshot/pixman-0.34.0.tar.gz
./autogen.sh
autoconfbuild

src cairo-1.14.8 tar.xz http://cairographics.org/releases/cairo-1.14.8.tar.xz
ed Makefile.in << EOF
%s/ test perf//
wq
EOF
ax_cv_c_float_words_bigendian=no \
autoconfbuild --disable-gtk-doc-html --enable-gobject=no --disable-valgrind \
	--enable-interpreter=no --enable-script=no

src libffi-3.1 tar.gz ftp://sourceware.org/pub/libffi/libffi-3.1.tar.gz
autoconfbuild

src gettext-0.19.2 tar.gz http://ftpmirror.gnu.org/gettext/gettext-0.19.2.tar.gz
CFLAGS=" -O2" CXXFLAGS=" -O2" \
autoconfbuild

################################################################################
apt-get -y install python gettext libglib2.0-dev # /usr/bin/msgfmt , genmarshall
################################################################################

src glib-2.42.0 tar.xz  http://ftp.gnome.org/pub/gnome/sources/glib/2.42/glib-2.42.0.tar.xz
ed glib/valgrind.h << EOF
/#include <stdarg.h>
.i
#include <stdint.h>
.
wq
EOF

patch -p1 << EOF
--- a/glib/gdate.c
+++ b/glib/gdate.c
@@ -2439,6 +2439,8 @@
  *
  * Returns: number of characters written to the buffer, or 0 the buffer was too small
  */
+#pragma GCC diagnostic push
+#pragma GCC diagnostic ignored "-Wformat-nonliteral"
 gsize     
 g_date_strftime (gchar       *s, 
                  gsize        slen, 
@@ -2549,3 +2551,4 @@
   return retval;
 #endif
 }
+#pragma GCC diagnostic pop
EOF

ac_cv_func_posix_getpwuid_r=yes \
ac_cv_func_posix_getgrgid_r=yes \
glib_cv_uscore=no \
glib_cv_rtldglobal_broken=no \
glib_cv_stack_grows=no \
ac_cv_type_sig_atomic_t=no \
autoconfbuild --with-pcre=internal --disable-silent-rules --with-libiconv=yes

################################################################################
dpkg -P gettext || true
################################################################################

src harfbuzz-0.9.35 tar.bz2 http://www.freedesktop.org/software/harfbuzz/release/harfbuzz-0.9.35.tar.bz2
autoconfbuild

src pango-1.40.4 tar.xz http://ftp.gnome.org/pub/GNOME/sources/pango/1.40/pango-1.40.4.tar.xz
autoconfbuild --with-included-modules=yes

src atk-2.14.0 tar.bz2 http://ftp.gnome.org/pub/GNOME/sources/atk/2.14/atk-2.14.0.tar.xz
autoconfbuild --disable-rebuilds

src gdk-pixbuf-2.31.1 tar.xz http://ftp.acc.umu.se/pub/GNOME/sources/gdk-pixbuf/2.31/gdk-pixbuf-2.31.1.tar.xz
autoconfbuild --disable-modules --without-gdiplus --with-included-loaders=yes --enable-gio-sniffing=no

################################################################################
# TODO: consider using Ardour's patched src (which includes the treeview patch)
# other patches in ardour's variant are not relevant for Linux
if false; then

src gtk+-2.24.23 tar.bz http://ardour.org/files/deps/gtk+-2.24.23-x11-ardour6.tar.bz2
# cross-compiling demos does not work
ed Makefile.in << EOF
%s/demos / /
wq
EOF

else

src gtk+-2.24.25 tar.xz http://ftp.gnome.org/pub/gnome/sources/gtk+/2.24/gtk+-2.24.25.tar.xz
# cross-compiling demos does not work
ed Makefile.in << EOF
%s/demos / /
wq
EOF

# current-gtk-patches/gtk-treeview.patch
patch -p1 << EOF
--- a/gtk/gtktreeview.c	2016-06-29 21:43:47.387836880 +0200
+++ b/gtk/gtktreeview.c	2016-06-29 21:44:32.674038251 +0200
@@ -2559,6 +2559,7 @@
   gint horizontal_separator;
   gboolean path_is_selectable;
   gboolean rtl;
+  gboolean edits_allowed;
 
   rtl = (gtk_widget_get_direction (widget) == GTK_TEXT_DIR_RTL);
   gtk_tree_view_stop_editing (tree_view, FALSE);
@@ -2698,9 +2699,17 @@
 
       tree_view->priv->focus_column = column;
 
+      /* ARDOUR HACK */
+
+      if (g_object_get_data (G_OBJECT(tree_view), "mouse-edits-require-mod1")) {
+             edits_allowed = (event->state & GDK_MOD1_MASK);
+      } else {
+             /* regular GTK design: do edits if none of the default modifiers are active */
+             edits_allowed = !(event->state & gtk_accelerator_get_default_mod_mask ());
+      }
+
       /* decide if we edit */
-      if (event->type == GDK_BUTTON_PRESS && event->button == 1 &&
-	  !(event->state & gtk_accelerator_get_default_mod_mask ()))
+      if (event->type == GDK_BUTTON_PRESS && event->button == 1 && edits_allowed)
 	{
 	  GtkTreePath *anchor;
 	  GtkTreeIter iter;
EOF
fi

# compile + install gtk+
LDFLAGS="-L/usr/lib/$XPREFIX $LDFLAGS" \
autoconfconf --disable-rebuilds # --disable-modules
make
make install
################################################################################

################################################################################
dpkg -P libglib2.0-dev || true
################################################################################

src lv2-1.14.0 tar.bz2 http://lv2plug.in/spec/lv2-1.14.0.tar.bz2
wafbuild --no-plugins --copy-headers --lv2dir=$PREFIX/lib/lv2

src serd-0.29.2 tar.bz2 http://ardour.org/files/deps/serd-0.29.2-gv0.28.0-87-g4fa7785.tar.bz2 -gv0.28.0-87-g4fa7785
wafbuild

src sord-0.16.1 tar.bz2 http://ardour.org/files/deps/sord-0.16.1-gv0.16.0-30-ga44e6cc.tar.bz2 -gv0.16.0-30-ga44e6cc
wafbuild --no-utils

src sratom-0.6.0 tar.bz2 http://ardour.org/files/deps/sratom-0.6.0-gv0.6.0-9-g86b3bad.tar.bz2 -gv0.6.0-9-g86b3bad
wafbuild

src lilv-0.24.3 tar.bz2 http://ardour.org/files/deps/lilv-0.24.3-gv0.24.2-35-gb481e05.tar.bz2 -gv0.24.2-35-gb481e05
wafbuild

src suil-0.8.7 tar.bz2 http://ardour.org/files/deps/suil-0.8.7-gv0.8.4-13-g2f1538b.tar.bz2 -gv0.8.4-13-g2f1538b
wafbuild

# NSS...
apt-get -y install libzip-dev
src nss-3.25 tar.gz https://ftp.mozilla.org/pub/security/nss/releases/NSS_3_25_RTM/src/nss-3.25-with-nspr-4.12.tar.gz -with-nspr-4.12
(
	cd nss
	sed -i.bak "s%DSO_LDOPTS\t\t= %DSO_LDOPTS\t\t= -L$PREFIX/lib/ %" coreconf/Linux.mk
	sed -i.bak "s/CC\t\t\t=.*$/CC=$XPREFIX-gcc/" coreconf/Linux.mk
	sed -i.bak "s/CCC\t\t\t=.*$/CCC=$XPREFIX-g++/" coreconf/Linux.mk
	sed -i.bak "s/RANLIB\t\t\t=.*$/RANLIB=$XPREFIX-ranlib/" coreconf/Linux.mk
	sed -i.bak 's/-m32$//;s/-Di386$//;s/x86$/arm/' coreconf/Linux.mk
	sed -i.bak 's/cmd external_tests//' manifest.mn
	CROSS_COMPILE=1 MAKEFLAGS=-j1 XCFLAGS="-I${PREFIX}/include/" \
		make nss_build_all BUILD_OPT=1 NSDISTMODE=copy NSPR_CONFIGURE_OPTS="--target=${XPREFIX} --build=x86_64-linux" NATIVE_CC=gcc
	cp -L ../dist/*.OBJ/lib/*.so $PREFIX/lib/
	cp -L ../dist/*.OBJ/lib/*.a $PREFIX/lib/
	cp -r ../dist/*.OBJ/include $PREFIX/include/nss3
	cp -r ../dist/public/nss $PREFIX/include/nss3api
	cp -r ../dist/private/nss $PREFIX/include/nss3private
	cat > $PREFIX/lib/pkgconfig/nss.pc << EOF
prefix=$PREFIX
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib
includedir=\${prefix}/include
Name: NSS
Version: 3.25
Description: Network Security S
Libs: -L\${libdir} -lssl3 -lsmime3 -lnss3 -lplds4 -lplc4 -lnspr4 -lnssutil3 -lpthread -ldl
Cflags: -I\${includedir}/nss3 -I\${includedir}/nss3api -I\${includedir}/nss3private
EOF
)

src nss-pem-1.0.2 tar.xz http://ardour.org/files/deps/nss-pem-1.0.2.tar.xz
(
	set -e
	mkdir build
	ed src/CMakeLists.txt << EOF
0i
set(CMAKE_C_COMPILER ${XPREFIX}-gcc)
set(CMAKE_CXX_COMPILER ${XPREFIX}-g++)
set(CMAKE_RC_COMPILER ${XPREFIX}-windres)
.
wq
EOF
	cd build
	cmake ../src
	make -j1
	cp libnsspem.so $PREFIX/lib
)

src curl-7.38.0 tar.bz2 http://curl.haxx.se/download/curl-7.38.0.tar.bz2
autoconfbuild --without-ssl --with-nss
echo "Requires: nss" >> $PREFIX/lib/pkgconfig/libcurl.pc

src libsigc++-2.4.1 tar.xz http://ftp.gnome.org/pub/GNOME/sources/libsigc++/2.4/libsigc++-2.4.1.tar.xz
autoconfbuild

src glibmm-2.42.0 tar.xz http://ftp.gnome.org/pub/GNOME/sources/glibmm/2.42/glibmm-2.42.0.tar.xz
autoconfbuild

src cairomm-1.11.2 tar.gz http://cairographics.org/releases/cairomm-1.11.2.tar.gz
autoconfbuild

src pangomm-2.34.0 tar.xz http://ftp.acc.umu.se/pub/gnome/sources/pangomm/2.34/pangomm-2.34.0.tar.xz
autoconfbuild

src atkmm-2.22.7 tar.xz http://ftp.gnome.org/pub/GNOME/sources/atkmm/2.22/atkmm-2.22.7.tar.xz
autoconfbuild

src gtkmm-2.24.4 tar.xz http://ftp.acc.umu.se/pub/GNOME/sources/gtkmm/2.24/gtkmm-2.24.4.tar.xz
autoconfbuild

src fftw-3.3.8 tar.gz http://fftw.org/fftw-3.3.8.tar.gz
autoconfbuild --enable-shared --enable-threads
make clean
autoconfbuild --enable-shared --enable-single --enable-float --enable-threads

src raptor2-2.0.14 tar.gz http://download.librdf.org/source/raptor2-2.0.14.tar.gz
ac_cv_header_libinn_h=no \
autoconfbuild --with-www=none \
	--with-curl-config=$PREFIX/bin/curl-config \
	--with-xml2-config=$PREFIX/bin/xml2-config \
	--with-xstl-config=$PREFIX/bin/xslt-config

src LRDF-0.5.1-rg tar.gz https://github.com/x42/LRDF/archive/0.5.1-rg.tar.gz
sh ./autogen.sh --host=${XPREFIX} --build=x86_64-linux
autoconfbuild

################################################################################
src taglib-1.9.1 tar.gz http://taglib.github.io/releases/taglib-1.9.1.tar.gz
#set(CMAKE_SYSTEM_NAME Windows)
ed CMakeLists.txt << EOF
0i
set(CMAKE_C_COMPILER ${XPREFIX}-gcc)
set(CMAKE_CXX_COMPILER ${XPREFIX}-g++)
set(CMAKE_RC_COMPILER ${XPREFIX}-windres)
.
wq
EOF
sed -i 's/\~ListPrivate/virtual ~ListPrivate/' taglib/toolkit/tlist.tcc
rm -rf build/
mkdir build && cd build
	cmake \
		-DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_BUILD_TYPE=Release -DZLIB_ROOT=$PREFIX \
		..
make $MAKEFLAGS
make install

################################################################################
#git://liblo.git.sourceforge.net/gitroot/liblo/liblo
src liblo-0.28 tar.gz http://downloads.sourceforge.net/liblo/liblo-0.28.tar.gz
autoconfconf --enable-shared
ed src/Makefile << EOF
/noinst_PROGRAMS
.,+3d
wq
EOF
ed Makefile << EOF
%s/examples//
wq
EOF
make $MAKEFLAGS CFLAGS="-Wno-error"
make install

################################################################################
src boost_1_68_0 tar.bz2 http://sourceforge.net/projects/boost/files/boost/1.68.0/boost_1_68_0.tar.bz2
./bootstrap.sh --prefix=$PREFIX --with-libraries=exception,atomic
sed -i 's/using gcc.*$/using gcc : arm : arm-linux-gnueabihf-g++ ;/' project-config.jam
./b2 --prefix=$PREFIX \
	toolset=gcc-arm \
	variant=release \
	threading=multi \
	link=shared \
	runtime-link=shared \
	$MAKEFLAGS install

################################################################################
#download ladspa.h http://www.ladspa.org/ladspa_sdk/ladspa.h.txt
download ladspa.h http://community.ardour.org/files/ladspa.h
cp ${SRCDIR}/ladspa.h $PREFIX/include/ladspa.h
################################################################################

src vamp-plugin-sdk-2.5 tar.gz http://code.soundsoftware.ac.uk/attachments/download/690/vamp-plugin-sdk-2.5.tar.gz
ed Makefile.in << EOF
%s/= ar/= ${XPREFIX}-ar/
%s/= ranlib/= ${XPREFIX}-ranlib/
wq
EOF
MAKEFLAGS="sdk -j4" autoconfbuild

src rubberband-1.8.1 tar.bz2 http://code.breakfastquay.com/attachments/download/34/rubberband-1.8.1.tar.bz2
ed Makefile.in << EOF
%s/= ar/= ${XPREFIX}-ar/
wq
EOF
autoconfbuild
ed $PREFIX/lib/pkgconfig/rubberband.pc << EOF
%s/ -lrubberband/ -lrubberband -lfftw3/
wq
EOF

src aubio-0.3.2 tar.gz http://aubio.org/pub/aubio-0.3.2 tar.gz
ed Makefile.in << EOF
%s/examples / /
wq
EOF
autoconfbuild
ed $PREFIX/lib/pkgconfig/aubio.pc << EOF
%s/ -laubio/ -laubio -lfftw3f/
wq
EOF

################################################################################

src libwebsockets-3.0.99 tar.gz http://ardour.org/files/deps/libwebsockets-3.0.99.tar.gz
rm -rf build/
mkdir build && cd build
cmake -DLWS_WITH_SSL=off -DCMAKE_C_COMPILER=`which ${XPREFIX}-gcc` \
	-DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_BUILD_TYPE=Release \
	..
make $MAKEFLAGS && make install

################################################################################
src libusb-1.0.20 tar.bz2 http://downloads.sourceforge.net/project/libusb/libusb-1.0/libusb-1.0.20/libusb-1.0.20.tar.bz2
MAKEFLAGS= \
autoconfbuild --disable-udev

################################################################################
echo "*** STACK COMPLETE"
fi  # $NOSTACK
################################################################################


################################################################################
# CHECK OUT ARDOUR & GMSYNTH

ARDOURSRC=${BUILDROOT}/ardour
GMSYNTHSRC=${BUILDROOT}/gmsynth.lv2
mkdir -p $ARDOURSRC

# create a git cache to speed up future clones
if test ! -d ${SRCDIR}/ardour.git.reference; then
	git clone --mirror git://git.ardour.org/ardour/ardour.git ${SRCDIR}/ardour.git.reference
fi
git clone --reference ${SRCDIR}/ardour.git.reference git://git.ardour.org/ardour/ardour.git $ARDOURSRC || true

if test ! -d ${SRCDIR}/gmsynth.lv2.git.reference; then
	git clone --mirror git://github.com/x42/gmsynth.lv2.git ${SRCDIR}/gmsynth.lv2.git.reference
fi
git clone --reference ${SRCDIR}/gmsynth.lv2.git.reference git://github.com/x42/gmsynth.lv2.git ${GMSYNTHSRC} || true

# update if not changed
cd ${GMSYNTHSRC}
if git diff-files --quiet --ignore-submodules -- && git diff-index --cached --quiet HEAD --ignore-submodules --; then
	git pull || true
fi

cd ${ARDOURSRC}
if false; then # XXX -- TODO allow dedicated revisions
	git reset --hard 5.12
	git cherry-pick --no-commit 7036b2825
else
	git reset --hard
	git pull || true
fi

################################################################################

if test -n "$NOCOMPILE"; then
	echo "Done. (NOCOMPILE)"
	echo "ardour source in ${ARDOURSRC}"
	exit
fi

# install optional dynamically linked libs on the target
apt-get -y install python # for waf
apt-get -y install libasound-dev:$WARCH libjack-jackd2-dev:$WARCH libudev-dev:$WARCH libdbus-1-dev:$WARCH
apt-get -y install libpulse-dev:$WARCH

################################################################################
################################################################################
# TODO: expose thses as parameters, options

APPNAME=Ardour
EXENAME=ardour
ARDOURCFG="--with-backends=jack,alsa,pulseaudio,dummy --ptformat --libjack=weak"
ARDOURCFG="$ARDOURCFG --optimize"

OPTNEON="-mfpu=neon-vfpv4 -mfloat-abi=hard -mvectorize-with-neon-quad"
OPTARM7="-mcpu=cortex-a7 -mtune=cortex-a7"
OPTARM=""

################################################################################
################################################################################

export CC=${XPREFIX}-gcc
export CXX=${XPREFIX}-g++
export CPP=${XPREFIX}-cpp
export AR=${XPREFIX}-ar
export LD=${XPREFIX}-ld
export NM=${XPREFIX}-nm
export AS=${XPREFIX}-as
export STRIP=${XPREFIX}-strip
export WINRC=${XPREFIX}-windres
export RANLIB=${XPREFIX}-ranlib
export DLLTOOL=${XPREFIX}-dlltool

cd ${GMSYNTHSRC}
make clean all OPTIMIZATIONS="-O3 $OPTARM -ffast-math -fomit-frame-pointer -fno-finite-math-only -DNDEBUG"

cd ${ARDOURSRC}
CFLAGS="$OPTARM" \
CXXFLAGS="$OPTARM" \
LDFLAGS="-L${PREFIX}/lib" \
DEPSTACK_ROOT="$PREFIX" \
./waf configure \
  --strict \
  --keepflags \
  --also-include=${PREFIX}/include \
  --dist-target=none \
	--prefix=/ --configdir=/etc \
  $ARDOURCFG

./waf ${CONCURRENCY}

echo " === build complete, creating translations"
apt-get -qq -y install gettext makeself chrpath
./waf i18n

################################################################################

echo " === bundling"
cd tools/linux_packaging/
. ../define_versions.sh
cd ../..

APPDIR=${APPNAME}_${WARCH}-${release_version}
if [ x$DEBUG = xT ]; then
	APPDIR="${APPDIR}-dbg"
fi
APPDIR="${APPDIR}${SUFFIX}"

BUNDLEDIR=$TMPDIR/$APPDIR
APPLIB=${BUNDLEDIR}/lib/ardour${major_version}

rm -rf ${BUNDLEDIR}
DESTDIR=${BUNDLEDIR}/ ./waf install


# copy dynamically loaded .so
if test -d $PREFIX/lib/suil-0/ ; then
	cp $PREFIX/lib/suil-0/lib* $APPLIB/
fi
cp -a ${GMSYNTHSRC}/build ${APPLIB}/LV2/gmsynth.lv2

cp -v $PREFIX/lib/libsoftokn3.so $APPLIB/
cp -v $PREFIX/lib/libfreeblpriv3.so $APPLIB/
cp -v $PREFIX/lib/libnsspem.so $APPLIB/
chrpath -r foo $APPLIB/libsoftokn3.so || true
chrpath -r foo $APPLIB/libfreeblpriv3.so || true
chrpath -r foo $APPLIB/libnsspem.so || true

echo " === copying libraries"
set +e
checkIdx=0
while [ true ] ; do
	missing=false
	filelist=`find $APPLIB/ -type f`
	for file in $filelist ; do
		if ! file $file | grep -qs ELF ; then
			continue
		fi
		for i in "${depCheckedList[@]}"; do
			if [ $i == $file ]; then
				continue 2
			fi
		done
		depCheckedList[$checkIdx]=$file
		checkIdx=$(($checkIdx + 1))

		if echo $file | grep -qs 'libsuil_.*qt[45]' ; then continue; fi

		DEPLIB=`arm-linux-gnueabihf-objdump -x $file | grep NEEDED | awk '//{print $2;}'`
		for lib in $DEPLIB; do
			echo -n "."
			dep=$(find ${PREFIX}/lib $APPLIB -name "$lib" -print0 | xargs -0 -r -L 1 realpath | grep -v libwine.so)

			if test -z "$dep" ; then continue; fi
			if echo $dep | grep -qs "^/lib/" ; then continue; fi
			if echo $dep | grep -qs libjack ; then continue; fi
			if echo $dep | grep -qs libasound ; then continue; fi
			if echo $dep | grep -qs libX\. ; then continue; fi
			if echo $dep | grep -qs libxcb ; then continue; fi
			if echo $dep | grep -qs libICE\. ; then continue; fi
			if echo $dep | grep -qs libSM\. ; then continue; fi
			if echo $dep | grep -qs 'libc\.' ; then continue; fi
			if echo $dep | grep -qs libstdc++ ; then continue; fi
			if echo $dep | grep -qs libdbus ; then continue; fi
			if echo $dep | grep -qs libudev ; then continue; fi

			base=`basename $dep`
			if ! test -f $APPLIB/$base; then
				cp $dep $APPLIB/
				chmod 755 $APPLIB/$base
				chrpath -r foo $APPLIB/$base &>/dev/null
				missing=true
			fi
		done
	done
	echo "~"
	if test x$missing = xfalse; then
		break
	fi
done
set -e

################################################################################
# strip libraries
echo " === Finishing up bundle"
find $APPLIB/ -name "*.so*" -print0 | xargs -0 chmod u+w
find $APPLIB/ -name "*.so*" -print0 | xargs -0 chmod a+rx
if [ x$DEBUG = xF ]; then
	echo " === Stripping all libraries"
	${XPREFIX}-strip -s ${APPLIB}/ardour-*
	find $APPLIB/ -name "*.so*" -print0 | xargs -0 ${XPREFIX}-strip -s
fi

################################################################################
# remove ABI suffix a-la ldconfig/ldd
for lib in $APPLIB/*.so.[0-9]*.[0-9.]*; do
	mv $lib `echo $lib | sed 's/\.so\.\([0-9]*\).*$/.so.\1/'`
done
mv $APPLIB/libz.so.* $APPLIB/libz.so

################################################################################
# remove "ardourN" subdirs
mv ${BUNDLEDIR}/lib/ ${BUNDLEDIR}/x-lib/
mv ${BUNDLEDIR}/etc/ ${BUNDLEDIR}/x-etc/
mv ${BUNDLEDIR}/share/ ${BUNDLEDIR}/x-share/
mv ${BUNDLEDIR}/x-lib/ardour${major_version} ${BUNDLEDIR}/lib
mv ${BUNDLEDIR}/x-etc/ardour${major_version} ${BUNDLEDIR}/etc
mv ${BUNDLEDIR}/x-share/ardour${major_version} ${BUNDLEDIR}/share/
rmdir ${BUNDLEDIR}/x-lib/
rmdir ${BUNDLEDIR}/x-etc/
rmdir ${BUNDLEDIR}/x-share/

################################################################################
# fixup..
mkdir ${BUNDLEDIR}/lib/gtkengines
mv ${BUNDLEDIR}/lib/engines ${BUNDLEDIR}/lib/gtkengines
mv ${BUNDLEDIR}/lib/vamp/* ${BUNDLEDIR}/lib/
rmdir ${BUNDLEDIR}/lib/vamp/
rm ${BUNDLEDIR}/lib/*.a

################################################################################
################################################################################
# replace/fix start scripts
echo " === Re-creating scripts"

rm -rf ${BUNDLEDIR}/bin
mkdir ${BUNDLEDIR}/bin

if test -f ${BUNDLEDIR}/lib/utils/ardour-util.sh; then
  cat > ${BUNDLEDIR}/lib/utils/ardour-util.sh << EOF
#!/bin/sh

UTIL_DIR=\$(dirname \$(readlink -f \$0))
LIB_DIR=\$(dirname \$UTIL_DIR)
INSTALL_DIR=\$(dirname \$LIB_DIR)

export LD_LIBRARY_PATH=\$LIB_DIR\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}

export ARDOUR_DATA_PATH=\$INSTALL_DIR/share
export ARDOUR_CONFIG_PATH=\$INSTALL_DIR/etc
export ARDOUR_DLL_PATH=\$INSTALL_DIR/lib
export VAMP_PATH=\$INSTALL_DIR/lib/\${VAMP_PATH:+:\$VAMP_PATH}

SELF=\$(basename \$0)
exec "\$UTIL_DIR/\$SELF" "\$@"
EOF
  chmod +x ${BUNDLEDIR}/lib/utils/ardour-util.sh
	for file in ${BUNDLEDIR}/lib/utils/*; do
		if ! file $file | grep -qs ELF ; then
			continue
		fi
		ln -s ../lib/utils/ardour-util.sh ${BUNDLEDIR}/bin/`basename $file`
	done

fi

if test -x ${BUNDLEDIR}/lib/luasession; then
cat >> ${BUNDLEDIR}/bin/ardour${major_version}-lua << EOF
#!/bin/sh

BIN_DIR=\$(dirname \$(readlink -f \$0))
INSTALL_DIR=\$(dirname \$BIN_DIR)
LIB_DIR=\$INSTALL_DIR/lib

export LD_LIBRARY_PATH=\$LIB_DIR\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}

export ARDOUR_DATA_PATH=\$INSTALL_DIR/share
export ARDOUR_CONFIG_PATH=\$INSTALL_DIR/etc
export ARDOUR_DLL_PATH=\$INSTALL_DIR/lib
export VAMP_PATH=\$INSTALL_DIR/lib/\${VAMP_PATH:+:\$VAMP_PATH}

exec "\$LIB_DIR/luasession" "$@"
EOF
  chmod +x ${BUNDLEDIR}/bin/ardour${major_version}-lua
fi

cat >> ${BUNDLEDIR}/bin/ardour${major_version} << EOF
#!/bin/sh

checkdebug(){
	for arg in "\$@"
	do
		case "\$arg" in
			--gdb )
				DEBUG="T"
		esac
	done
}

checkdebug "\$@"

BIN_DIR=\$(dirname \$(readlink -f \$0))
INSTALL_DIR=\$(dirname \$BIN_DIR)
LIB_DIR=\$INSTALL_DIR/lib
ETC_DIR=\$INSTALL_DIR/etc

export LD_LIBRARY_PATH=\$LD_LIBRARY_PATH
export PREBUNDLE_ENV="\$(env)"

export ARDOUR_BUNDLED=true
export ARDOUR_SELF=`basename "\$0"`

export GTK_MODULES=""
export LD_LIBRARY_PATH=\$LIB_DIR\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}

if [ "T" = "\$DEBUG" ]; then
	export ARDOUR_INSIDE_GDB=1
	exec gdb \$LIB_DIR/${EXENAME}-${release_version}
else
	exec \$LIB_DIR/${EXENAME}-${release_version} "\$@"
fi
EOF
chmod +x ${BUNDLEDIR}/bin/${EXENAME}${major_version}

################################################################################
################################################################################

echo " === Creating .tar"
cd $TMPDIR
rm -f $APPDIR.tar
tar -cf $APPDIR.tar $APPDIR
ls -l $TMPDIR/$APPDIR.tar
rm -rf ${BUNDLEDIR}
